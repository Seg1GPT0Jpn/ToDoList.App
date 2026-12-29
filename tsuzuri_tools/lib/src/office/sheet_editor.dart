import 'package:flutter/material.dart';

import '../expr.dart';
import 'export_menu.dart';
import 'model.dart';
import 'office_list_page.dart' show askFileName;
import 'ooxml.dart';
import 'store.dart';

/// 表計算（セルに数や文字、= で始まる式を入れる。SUM・AVERAGE などが使える）
class SheetEditorPage extends StatefulWidget {
  const SheetEditorPage({super.key, required this.store, required this.file});

  final OfficeStore store;
  final OfficeFile file;

  @override
  State<SheetEditorPage> createState() => _SheetEditorPageState();
}

class _SheetEditorPageState extends State<SheetEditorPage> {
  late final SheetData _s = SheetData.fromJson(widget.file.data);
  final _bar = TextEditingController();
  final _barFocus = FocusNode();
  final _h = ScrollController();
  int _col = 0, _row = 0;
  late final _saver = Debouncer(_save);

  static const _rowH = 34.0;
  static const _headW = 44.0;

  @override
  void initState() {
    super.initState();
    _bar.text = _s.raw(0, 0);
  }

  @override
  void dispose() {
    _saver.flush();
    _bar.dispose();
    _barFocus.dispose();
    _h.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    widget.file.data = _s.toJson();
    await widget.store.save(widget.file);
  }

  String get _ref => SheetData.ref(_col, _row);

  void _select(int c, int r, {bool edit = false}) {
    _commit();
    setState(() {
      _col = c.clamp(0, _s.cols - 1);
      _row = r.clamp(0, _s.rows - 1);
      _bar.text = _s.raw(_col, _row);
    });
    if (edit) {
      _barFocus.requestFocus();
      _bar.selection = TextSelection.collapsed(offset: _bar.text.length);
    }
  }

  /// 数式バーの中身をセルに入れる
  void _commit() {
    final v = _bar.text;
    if (v == _s.raw(_col, _row)) return;
    setState(() => _s.setRaw(_col, _row, v.trim().isEmpty ? '' : v));
    _saver();
  }

  void _enter() {
    _commit();
    if (_row + 1 >= _s.rows) setState(() => _s.rows += 10);
    _select(_col, _row + 1, edit: true);
  }

  /// 上（なければ左）に続く数の範囲で、合計・平均などの式を入れる
  void _autoFn(String fn) {
    var r = _row - 1;
    while (r >= 0 && _isNum(_col, r)) {
      r--;
    }
    String range;
    if (r < _row - 1) {
      range = '${SheetData.ref(_col, r + 1)}:${SheetData.ref(_col, _row - 1)}';
    } else {
      var c = _col - 1;
      while (c >= 0 && _isNum(c, _row)) {
        c--;
      }
      if (c == _col - 1) {
        _barFocus.requestFocus();
        _bar.text = '=$fn()';
        _bar.selection = TextSelection.collapsed(offset: _bar.text.length - 1);
        return;
      }
      range = '${SheetData.ref(c + 1, _row)}:${SheetData.ref(_col - 1, _row)}';
    }
    _bar.text = '=$fn($range)';
    _commit();
  }

  bool _isNum(int c, int r) => _s.value(c, r) is num;

  void _toggleBold() {
    setState(() {
      if (!_s.bold.remove(_ref)) _s.bold.add(_ref);
    });
    _saver();
  }

  void _width(double d) {
    setState(() => _s.widths[_col] = (_s.widthOf(_col) + d).clamp(48.0, 400.0));
    _saver();
  }

  void _clearCell() {
    _bar.clear();
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final v = _s.value(_col, _row);
    final totalW =
        _headW +
        [for (var c = 0; c < _s.cols; c++) _s.widthOf(c)]
            .fold(0.0, (a, b) => a + b);
    return PopScope(
      onPopInvokedWithResult: (_, _) {
        _commit();
        _saver.flush();
      },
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
              tooltip: '関数の説明',
              icon: const Icon(Icons.functions),
              onPressed: _help,
            ),
            IconButton(
              key: const ValueKey('sheet-export'),
              tooltip: '書き出す',
              icon: const Icon(Icons.ios_share),
              onPressed: () async {
                _commit();
                await _save();
                if (!context.mounted) return;
                await showExportMenu(
                  context,
                  title: widget.file.title,
                  options: [
                    ExportOption(
                      'Excel ファイル（.xlsx）',
                      'Excel・Google スプレッドシート・Numbers で開けます',
                      Icons.grid_on,
                      'xlsx',
                      () => buildXlsx(widget.file.title, _s),
                    ),
                    ExportOption.text(
                      'CSV（.csv）',
                      '計算した結果の値だけ',
                      'csv',
                      _s.toCsv,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            // 数式バー
            Material(
              color: cs.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _ref,
                        key: const ValueKey('sheet-ref'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        key: const ValueKey('sheet-bar'),
                        controller: _bar,
                        focusNode: _barFocus,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          isDense: true,
                          border: const OutlineInputBorder(),
                          hintText: '数・文字・式（例：=SUM(B2:B6)）',
                          prefixIcon: const Icon(Icons.edit, size: 18),
                          helperText: v is SheetError && v.message.isNotEmpty
                              ? v.message
                              : null,
                        ),
                        onSubmitted: (_) => _enter(),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('sheet-ok'),
                      tooltip: '決める',
                      icon: const Icon(Icons.check),
                      onPressed: _enter,
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Scrollbar(
                controller: _h,
                child: SingleChildScrollView(
                  controller: _h,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: totalW,
                    child: Column(
                      children: [
                        _headerRow(cs),
                        Expanded(
                          child: ListView.builder(
                            key: const ValueKey('sheet-rows'),
                            itemExtent: _rowH,
                            itemCount: _s.rows + 1,
                            itemBuilder: (_, r) => r == _s.rows
                                ? Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      onPressed: () =>
                                          setState(() => _s.rows += 20),
                                      icon: const Icon(Icons.add),
                                      label: const Text('行を20ふやす'),
                                    ),
                                  )
                                : _rowWidget(r, cs),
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

  Widget _headerRow(ColorScheme cs) => SizedBox(
    height: 28,
    child: Row(
      children: [
        Container(width: _headW, color: cs.surfaceContainerHighest),
        for (var c = 0; c < _s.cols; c++)
          GestureDetector(
            onTap: () => _select(c, _row),
            child: Container(
              width: _s.widthOf(c),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c == _col
                    ? cs.primaryContainer
                    : cs.surfaceContainerHighest,
                border: Border(right: BorderSide(color: cs.outlineVariant)),
              ),
              child: Text(
                Expr.colName(c),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _rowWidget(int r, ColorScheme cs) => Row(
    children: [
      Container(
        width: _headW,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: r == _row ? cs.primaryContainer : cs.surfaceContainerHighest,
          border: Border(bottom: BorderSide(color: cs.outlineVariant)),
        ),
        child: Text('${r + 1}', style: const TextStyle(fontSize: 12)),
      ),
      for (var c = 0; c < _s.cols; c++) _cell(c, r, cs),
    ],
  );

  Widget _cell(int c, int r, ColorScheme cs) {
    final sel = c == _col && r == _row;
    final v = _s.value(c, r);
    final text = _s.display(c, r);
    final bold = _s.bold.contains(SheetData.ref(c, r));
    return GestureDetector(
      key: ValueKey('cell-${SheetData.ref(c, r)}'),
      onTap: () => _select(c, r, edit: sel),
      child: Container(
        width: _s.widthOf(c),
        height: _rowH,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: v is num ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: sel ? cs.primary.withValues(alpha: 0.08) : cs.surface,
          border: sel
              ? Border.all(color: cs.primary, width: 2)
              : Border(
                  right: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.6),
                  ),
                  bottom: BorderSide(
                    color: cs.outlineVariant.withValues(alpha: 0.6),
                  ),
                ),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: TextStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
            color: v is SheetError ? cs.error : null,
          ),
        ),
      ),
    );
  }

  Widget _toolbar(ColorScheme cs) => Material(
    elevation: 8,
    color: cs.surface,
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          children: [
            _tool('sheet-sum', Icons.functions, '合計', () => _autoFn('SUM')),
            _tool(
              'sheet-avg',
              Icons.show_chart,
              '平均',
              () => _autoFn('AVERAGE'),
            ),
            _tool(
              'sheet-bold',
              Icons.format_bold,
              '太字',
              _toggleBold,
              on: _s.bold.contains(_ref),
            ),
            _tool('sheet-clear', Icons.backspace_outlined, '消す', _clearCell),
            _tool(
              'sheet-wider',
              Icons.unfold_more,
              '列を広く',
              () => _width(24),
              rotate: true,
            ),
            _tool(
              'sheet-narrower',
              Icons.unfold_less,
              '列をせまく',
              () => _width(-24),
              rotate: true,
            ),
            _tool('sheet-addcol', Icons.view_column_outlined, '列をふやす', () {
              setState(() => _s.cols++);
              _saver();
            }),
          ],
        ),
      ),
    ),
  );

  Widget _tool(
    String key,
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool on = false,
    bool rotate = false,
  }) {
    Widget ic = Icon(icon, size: 20);
    if (rotate) ic = RotatedBox(quarterTurns: 1, child: ic);
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: on
          ? FilledButton.tonalIcon(
              key: ValueKey(key),
              onPressed: onTap,
              icon: ic,
              label: Text(label),
            )
          : OutlinedButton.icon(
              key: ValueKey(key),
              onPressed: onTap,
              icon: ic,
              label: Text(label),
            ),
    );
  }

  void _help() {
    const rows = [
      ('=A1+B1', 'たし算（- * / ^ も使えます）'),
      ('=SUM(B2:B6)', '合計'),
      ('=AVERAGE(B2:B6)', '平均'),
      ('=MAX(B2:B6) ／ =MIN(B2:B6)', 'いちばん大きい・小さい数'),
      ('=COUNT(B2:B6)', '数が入っているセルの数'),
      ('=ROUND(B2,1)', '四捨五入（小数第1位まで）'),
      ('=ROUNDUP(B2,0) ／ =ROUNDDOWN(B2,0)', '切り上げ・切り捨て'),
      ('=IF(B2>=60,"合格","不合格")', '条件で分ける（= <> < > <= >=）'),
      ('=SQRT(B2) ／ =ABS(B2)', '平方根・絶対値'),
      ('=MOD(B2,3)', '割ったあまり'),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text(
                '使える式',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('セルに = から入れます。「合計」「平均」ボタンを押すと、上に続く数の範囲で式を作ります。'),
            ),
            for (final (f, d) in rows)
              ListTile(
                dense: true,
                title: Text(f, style: const TextStyle(fontFamily: 'monospace')),
                subtitle: Text(d),
              ),
          ],
        ),
      ),
    );
  }
}
