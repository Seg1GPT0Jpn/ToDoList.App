import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'export_menu.dart';
import 'model.dart';
import 'office_list_page.dart' show askFileName;
import 'ooxml.dart';
import 'store.dart';

/// 文書（Word のような文書を、段落ごとに書く）
class DocEditorPage extends StatefulWidget {
  const DocEditorPage({super.key, required this.store, required this.file});

  final OfficeStore store;
  final OfficeFile file;

  @override
  State<DocEditorPage> createState() => _DocEditorPageState();
}

class _DocEditorPageState extends State<DocEditorPage> {
  late final DocData _doc = DocData.fromJson(widget.file.data);
  final List<TextEditingController> _ctrls = [];
  final List<FocusNode> _focus = [];
  int _cur = 0;
  late final _saver = Debouncer(_save);

  @override
  void initState() {
    super.initState();
    if (_doc.blocks.isEmpty) _doc.blocks.add(DocBlock(BlockType.p, ''));
    for (final b in _doc.blocks) {
      _addSlot(_ctrls.length, b.text);
    }
  }

  @override
  void dispose() {
    _saver.flush();
    for (final c in _ctrls) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    for (var i = 0; i < _doc.blocks.length; i++) {
      _doc.blocks[i].text = _ctrls[i].text;
    }
    widget.file.data = _doc.toJson();
    await widget.store.save(widget.file);
  }

  void _addSlot(int at, String text) {
    final c = TextEditingController(text: text);
    final f = FocusNode();
    f.addListener(() {
      if (f.hasFocus) {
        final i = _focus.indexOf(f);
        if (i >= 0 && i != _cur) setState(() => _cur = i);
      }
    });
    f.onKeyEvent = (node, e) => _onKey(_focus.indexOf(f), e);
    _ctrls.insert(at, c);
    _focus.insert(at, f);
  }

  /// 空の段落の先頭で ⌫ を押すと、前の段落とつなぐ
  KeyEventResult _onKey(int i, KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    final sel = _ctrls[i].selection;
    if (i <= 0 || !sel.isValid || sel.start != 0 || sel.end != 0) {
      return KeyEventResult.ignored;
    }
    final b = _doc.blocks[i];
    // 箇条書き・見出しなら、まず本文にもどす
    if (b.type != BlockType.p) {
      setState(() => b.type = BlockType.p);
      _saver();
      return KeyEventResult.handled;
    }
    final prev = _ctrls[i - 1];
    final at = prev.text.length;
    prev.text = prev.text + _ctrls[i].text;
    _removeAt(i);
    _focus[i - 1].requestFocus();
    prev.selection = TextSelection.collapsed(offset: at);
    return KeyEventResult.handled;
  }

  void _removeAt(int i) {
    setState(() {
      _doc.blocks.removeAt(i);
      final c = _ctrls.removeAt(i);
      final f = _focus.removeAt(i);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        c.dispose();
        f.dispose();
      });
      if (_cur >= _doc.blocks.length) _cur = _doc.blocks.length - 1;
    });
    _saver();
  }

  /// 改行が入ったら、そこで段落を分ける
  void _changed(int i, String v) {
    final nl = v.indexOf('\n');
    if (nl < 0) {
      _saver();
      return;
    }
    final before = v.substring(0, nl);
    final after = v.substring(nl + 1);
    final b = _doc.blocks[i];
    // 空の箇条書きで改行したら、箇条書きをやめる
    if ((b.type == BlockType.bullet || b.type == BlockType.number) &&
        before.isEmpty &&
        after.isEmpty) {
      _ctrls[i].text = '';
      setState(() => b.type = BlockType.p);
      _saver();
      return;
    }
    _ctrls[i].text = before;
    final nextType = switch (b.type) {
      BlockType.bullet || BlockType.number => b.type,
      _ => BlockType.p,
    };
    setState(() {
      _doc.blocks.insert(
        i + 1,
        DocBlock(
          nextType,
          after,
          align: b.type == BlockType.p ? b.align : BlockAlign.left,
        ),
      );
      _addSlot(i + 1, after);
      _cur = i + 1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus[i + 1].requestFocus();
      _ctrls[i + 1].selection = const TextSelection.collapsed(offset: 0);
    });
    _saver();
  }

  void _setType(BlockType t) {
    setState(() => _doc.blocks[_cur].type = t);
    _saver();
  }

  void _move(int d) {
    final j = _cur + d;
    if (j < 0 || j >= _doc.blocks.length) return;
    setState(() {
      final b = _doc.blocks.removeAt(_cur);
      _doc.blocks.insert(j, b);
      final c = _ctrls.removeAt(_cur);
      _ctrls.insert(j, c);
      final f = _focus.removeAt(_cur);
      _focus.insert(j, f);
      _cur = j;
    });
    _focus[_cur].requestFocus();
    _saver();
  }

  void _addBelow() {
    final i = _cur + 1;
    setState(() {
      _doc.blocks.insert(i, DocBlock(BlockType.p, ''));
      _addSlot(i, '');
      _cur = i;
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focus[i].requestFocus(),
    );
    _saver();
  }

  TextStyle _style(DocBlock b, ColorScheme cs) {
    final base = switch (b.type) {
      BlockType.title => const TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        height: 1.4,
      ),
      BlockType.h1 => TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w800,
        color: cs.primary,
        height: 1.5,
      ),
      BlockType.h2 => TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: cs.primary,
        height: 1.5,
      ),
      BlockType.quote => TextStyle(
        fontSize: 15,
        fontStyle: FontStyle.italic,
        color: cs.onSurfaceVariant,
        height: 1.7,
      ),
      _ => const TextStyle(fontSize: 15, height: 1.75),
    };
    return b.bold ? base.copyWith(fontWeight: FontWeight.w800) : base;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    var n = 0;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _saver.flush(),
      child: Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: () async {
              final t = await askFileName(context, widget.file.title);
              if (t == null) return;
              setState(() => widget.file.title = t);
              _saver();
            },
            child: Text(widget.file.title, overflow: TextOverflow.ellipsis),
          ),
          actions: [
            IconButton(
              key: const ValueKey('doc-export'),
              tooltip: '書き出す',
              icon: const Icon(Icons.ios_share),
              onPressed: () async {
                await _save();
                if (!context.mounted) return;
                await showExportMenu(
                  context,
                  title: widget.file.title,
                  options: [
                    ExportOption(
                      'Word ファイル（.docx）',
                      'Word・Google ドキュメント・Pages で開けます',
                      Icons.description_outlined,
                      'docx',
                      () => buildDocx(widget.file.title, _doc),
                    ),
                    ExportOption.text(
                      'テキスト（.txt）',
                      '文字だけ',
                      'txt',
                      _doc.toPlainText,
                    ),
                  ],
                  copyText: _doc.toPlainText,
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Container(
                color: cs.surfaceContainerLow,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(12, 16, 12, 40),
                      children: [
                        Material(
                          elevation: 1,
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(28, 28, 28, 48),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var i = 0; i < _doc.blocks.length; i++)
                                  _block(
                                    i,
                                    _doc.blocks[i].type == BlockType.number
                                        ? ++n
                                        : (n = 0),
                                    cs,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _toolbar(cs),
          ],
        ),
      ),
    );
  }

  Widget _block(int i, int number, ColorScheme cs) {
    final b = _doc.blocks[i];
    final field = TextField(
      key: ValueKey('doc-block-$i'),
      controller: _ctrls[i],
      focusNode: _focus[i],
      maxLines: null,
      style: _style(b, cs),
      textAlign: switch (b.align) {
        BlockAlign.left => TextAlign.left,
        BlockAlign.center => TextAlign.center,
        BlockAlign.right => TextAlign.right,
      },
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(vertical: 4),
        hintText: i == _cur && _ctrls[i].text.isEmpty
            ? switch (b.type) {
                BlockType.title => 'タイトル',
                BlockType.h1 || BlockType.h2 => '見出し',
                BlockType.bullet || BlockType.number => '項目',
                _ => '文を書く（改行で次の段落）',
              }
            : null,
      ),
      onChanged: (v) => _changed(i, v),
    );
    final selected = i == _cur;
    Widget child = switch (b.type) {
      BlockType.bullet => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 4, right: 10),
            child: Text('•', style: _style(b, cs)),
          ),
          Expanded(child: field),
        ],
      ),
      BlockType.number => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 34,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$number.',
                textAlign: TextAlign.right,
                style: _style(b, cs),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: field),
        ],
      ),
      BlockType.quote => Container(
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: cs.outlineVariant, width: 4)),
        ),
        child: field,
      ),
      BlockType.h1 => Container(
        margin: const EdgeInsets.only(top: 14),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: cs.primary.withValues(alpha: 0.5)),
          ),
        ),
        child: field,
      ),
      BlockType.h2 => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: field,
      ),
      _ => field,
    };
    return Container(
      key: ObjectKey(_ctrls[i]),
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        color: selected ? cs.primary.withValues(alpha: 0.04) : null,
        borderRadius: BorderRadius.circular(4),
      ),
      child: child,
    );
  }

  Widget _toolbar(ColorScheme cs) {
    final b = _doc.blocks[_cur.clamp(0, _doc.blocks.length - 1)];
    Widget chip(BlockType t) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        key: ValueKey('doc-type-${t.name}'),
        label: Text(t.label),
        selected: b.type == t,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => _setType(t),
      ),
    );
    return Material(
      elevation: 8,
      color: cs.surface,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: ListView(
            key: const ValueKey('doc-toolbar'),
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            children: [
              for (final t in BlockType.values) chip(t),
              const VerticalDivider(),
              IconButton(
                key: const ValueKey('doc-bold'),
                tooltip: '太字',
                isSelected: b.bold,
                icon: const Icon(Icons.format_bold),
                onPressed: () {
                  setState(() => b.bold = !b.bold);
                  _saver();
                },
              ),
              IconButton(
                tooltip: 'そろえ方',
                icon: Icon(switch (b.align) {
                  BlockAlign.left => Icons.format_align_left,
                  BlockAlign.center => Icons.format_align_center,
                  BlockAlign.right => Icons.format_align_right,
                }),
                onPressed: () {
                  setState(
                    () => b.align = BlockAlign.values[(b.align.index + 1) % 3],
                  );
                  _saver();
                },
              ),
              IconButton(
                tooltip: '上へ',
                icon: const Icon(Icons.arrow_upward),
                onPressed: () => _move(-1),
              ),
              IconButton(
                tooltip: '下へ',
                icon: const Icon(Icons.arrow_downward),
                onPressed: () => _move(1),
              ),
              IconButton(
                tooltip: '下に段落を足す',
                icon: const Icon(Icons.add),
                onPressed: _addBelow,
              ),
              IconButton(
                tooltip: 'この段落を消す',
                icon: const Icon(Icons.delete_outline),
                onPressed: _doc.blocks.length <= 1
                    ? null
                    : () => _removeAt(_cur),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
