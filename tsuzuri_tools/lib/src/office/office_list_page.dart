import 'package:flutter/material.dart';

import 'doc_editor.dart';
import 'model.dart';
import 'sheet_editor.dart';
import 'slides_editor.dart';
import 'store.dart';

/// 文書・表計算・プレゼンの一覧（新しく作る・開く・名前を変える・複製・削除）
class OfficeListPage extends StatefulWidget {
  const OfficeListPage({super.key, required this.kind});

  final OfficeKind kind;

  @override
  State<OfficeListPage> createState() => _OfficeListPageState();
}

class _OfficeListPageState extends State<OfficeListPage> {
  OfficeStore? _store;

  @override
  void initState() {
    super.initState();
    OfficeStore.open().then((s) {
      if (mounted) setState(() => _store = s);
    });
  }

  IconData get _icon => switch (widget.kind) {
    OfficeKind.doc => Icons.description_outlined,
    OfficeKind.sheet => Icons.grid_on,
    OfficeKind.slides => Icons.slideshow_outlined,
  };

  Color get _color => switch (widget.kind) {
    OfficeKind.doc => const Color(0xFF2B579A),
    OfficeKind.sheet => const Color(0xFF217346),
    OfficeKind.slides => const Color(0xFFD24726),
  };

  Future<void> _open(OfficeFile f) async {
    final store = _store!;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => switch (f.kind) {
          OfficeKind.doc => DocEditorPage(store: store, file: f),
          OfficeKind.sheet => SheetEditorPage(store: store, file: f),
          OfficeKind.slides => SlidesEditorPage(store: store, file: f),
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _create() async {
    final t = await showModalBottomSheet<OfficeTemplate>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                '新しい${widget.kind.label}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text('ひな形を選ぶと、すぐに書きはじめられます'),
            ),
            for (final t in OfficeTemplate.of(widget.kind))
              ListTile(
                key: ValueKey('office-template-${t.name}'),
                leading: Icon(t.icon, color: _color),
                title: Text(t.name),
                subtitle: Text(t.hint),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    if (t == null || _store == null) return;
    final f = await _store!.create(widget.kind, t.title, data: t.build());
    if (mounted) await _open(f);
  }

  Future<void> _rename(OfficeFile f) async {
    final name = await askFileName(context, f.title);
    if (name == null) return;
    f.title = name;
    await _store!.save(f);
    setState(() {});
  }

  Future<void> _delete(OfficeFile f) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('「${f.title}」を消しますか？'),
        content: const Text('消すと元にもどせません。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('消す'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _store!.delete(f.id);
    setState(() {});
  }

  String _when(DateTime t) {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    if (t.year == now.year && t.month == now.month && t.day == now.day) {
      return '今日 ${t.hour}:${two(t.minute)}';
    }
    return '${t.year}/${t.month}/${t.day}';
  }

  @override
  Widget build(BuildContext context) {
    final files = _store?.list(widget.kind) ?? const <OfficeFile>[];
    return Scaffold(
      appBar: AppBar(title: Text(widget.kind.longLabel)),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('office-new'),
        onPressed: _store == null ? null : _create,
        icon: const Icon(Icons.add),
        label: Text('新しい${widget.kind.label}'),
      ),
      body: _store == null
          ? const Center(child: CircularProgressIndicator())
          : files.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_icon, size: 64, color: _color),
                    const SizedBox(height: 12),
                    Text(
                      'まだ${widget.kind.label}はありません',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '右下の「新しい${widget.kind.label}」から作れます。'
                      '作ったものはこの端末に保存され、.${widget.kind.ext} ファイルとして書き出すと '
                      'Microsoft Office や Google ドキュメントでも開けます。',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  children: [
                    for (final f in files)
                      Card(
                        child: ListTile(
                          key: ValueKey('office-file-${f.id}'),
                          leading: Icon(_icon, color: _color, size: 32),
                          title: Text(
                            f.title.isEmpty ? '無題' : f.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text('更新：${_when(f.updated)}'),
                          onTap: () => _open(f),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              switch (v) {
                                case 'rename':
                                  await _rename(f);
                                case 'copy':
                                  await _store!.duplicate(f);
                                  setState(() {});
                                case 'delete':
                                  await _delete(f);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'rename',
                                child: Text('名前を変える'),
                              ),
                              PopupMenuItem(value: 'copy', child: Text('複製する')),
                              PopupMenuItem(value: 'delete', child: Text('消す')),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

/// 名前を入れてもらう（やめたら null）
Future<String?> askFileName(BuildContext context, String current) async {
  final ctrl = TextEditingController(text: current);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('名前'),
      content: TextField(
        key: const ValueKey('office-name'),
        controller: ctrl,
        autofocus: true,
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('やめる'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text),
          child: const Text('決める'),
        ),
      ],
    ),
  );
  final t = v?.trim();
  return t == null || t.isEmpty ? null : t;
}

/// 新しく作るときのひな形
class OfficeTemplate {
  const OfficeTemplate(this.name, this.hint, this.icon, this.title, this.build);
  final String name;
  final String hint;
  final IconData icon;
  final String title;
  final Map<String, dynamic> Function() build;

  static List<OfficeTemplate> of(OfficeKind k) => switch (k) {
    OfficeKind.doc => [
      OfficeTemplate(
        '白紙',
        'タイトルだけの文書',
        Icons.note_add_outlined,
        '無題の文書',
        () => DocData.empty('無題の文書').toJson(),
      ),
      OfficeTemplate(
        'レポート',
        '目的・方法・結果・考察の見出しつき',
        Icons.science_outlined,
        'レポート',
        () => DocData([
          DocBlock(BlockType.title, 'レポートの題名'),
          DocBlock(BlockType.p, '年　組　番　名前', align: BlockAlign.right),
          DocBlock(BlockType.h1, '1. 目的'),
          DocBlock(BlockType.p, ''),
          DocBlock(BlockType.h1, '2. 方法'),
          DocBlock(BlockType.number, ''),
          DocBlock(BlockType.h1, '3. 結果'),
          DocBlock(BlockType.p, ''),
          DocBlock(BlockType.h1, '4. 考察'),
          DocBlock(BlockType.p, ''),
          DocBlock(BlockType.h1, '5. 参考にしたもの'),
          DocBlock(BlockType.bullet, ''),
        ]).toJson(),
      ),
      OfficeTemplate(
        '作文・感想文',
        '題名・名前・本文',
        Icons.edit_note,
        '作文',
        () => DocData([
          DocBlock(BlockType.title, '題名'),
          DocBlock(BlockType.p, '名前', align: BlockAlign.right),
          DocBlock(BlockType.p, ''),
        ]).toJson(),
      ),
    ],
    OfficeKind.sheet => [
      OfficeTemplate(
        '白紙',
        '何も入っていない表',
        Icons.grid_on,
        '無題の表',
        () => SheetData.empty().toJson(),
      ),
      OfficeTemplate(
        'テストの点数',
        '教科ごとの点数と合計・平均',
        Icons.school_outlined,
        'テストの点数',
        () {
          final s = SheetData.empty();
          const rows = ['国語', '数学', '英語', '理科', '社会'];
          s.setRaw(0, 0, '教科');
          s.setRaw(1, 0, '1学期');
          s.setRaw(2, 0, '2学期');
          s.setRaw(3, 0, 'のび');
          s.bold.addAll(['A1', 'B1', 'C1', 'D1']);
          for (var i = 0; i < rows.length; i++) {
            s.setRaw(0, i + 1, rows[i]);
            s.setRaw(3, i + 1, '=C${i + 2}-B${i + 2}');
          }
          s.setRaw(0, 6, '合計');
          s.setRaw(1, 6, '=SUM(B2:B6)');
          s.setRaw(2, 6, '=SUM(C2:C6)');
          s.setRaw(3, 6, '=C7-B7');
          s.setRaw(0, 7, '平均');
          s.setRaw(1, 7, '=ROUND(AVERAGE(B2:B6),1)');
          s.setRaw(2, 7, '=ROUND(AVERAGE(C2:C6),1)');
          s.bold.addAll(['A7', 'A8']);
          return s.toJson();
        },
      ),
      OfficeTemplate(
        'こづかい帳',
        '日付・内容・入ったお金・出たお金・残り',
        Icons.savings_outlined,
        'こづかい帳',
        () {
          final s = SheetData.empty();
          const head = ['日付', '内容', '入ったお金', '出たお金', '残り'];
          for (var i = 0; i < head.length; i++) {
            s.setRaw(i, 0, head[i]);
            s.bold.add(SheetData.ref(i, 0));
          }
          s.setRaw(1, 1, '前の月から');
          s.setRaw(4, 1, '=C2-D2');
          for (var r = 2; r < 31; r++) {
            s.setRaw(4, r, '=IF(B${r + 1}="","",E$r+C${r + 1}-D${r + 1})');
          }
          s.widths[1] = 160;
          return s.toJson();
        },
      ),
    ],
    OfficeKind.slides => [
      OfficeTemplate(
        '白紙',
        'タイトルのスライドだけ',
        Icons.slideshow_outlined,
        '無題のプレゼン',
        () =>
            SlidesData([Slide(layout: SlideLayout.title, title: '無題のプレゼン')])
                .toJson(),
      ),
      OfficeTemplate(
        '発表',
        'はじめに・内容・まとめの5枚',
        Icons.co_present_outlined,
        '発表',
        () => SlidesData([
          Slide(layout: SlideLayout.title, title: '発表のタイトル', body: '年　組　名前'),
          Slide(title: 'はじめに', body: 'このテーマを選んだ理由\n今日話すこと'),
          Slide(title: '調べたこと', body: 'ポイント1\n  くわしい説明\nポイント2\nポイント3'),
          Slide(title: 'わかったこと', body: '結果1\n結果2'),
          Slide(
            layout: SlideLayout.section,
            title: 'まとめ',
            body: 'ご清聴ありがとうございました',
          ),
        ], theme: 1).toJson(),
      ),
    ],
  };
}
