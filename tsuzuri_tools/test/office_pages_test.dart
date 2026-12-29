import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tsuzuri_tools/src/office/model.dart';
import 'package:tsuzuri_tools/src/office/store.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart';

Future<void> _open(WidgetTester t, OfficeKind k, String template) async {
  await t.binding.setSurfaceSize(const Size(500, 1000));
  await t.pumpWidget(MaterialApp(home: OfficeListPage(kind: k)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const ValueKey('office-new')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(ValueKey('office-template-$template')));
  await t.pumpAndSettle();
}

Future<OfficeFile> _saved(OfficeKind k) async {
  final s = await OfficeStore.open();
  return s.list(k).single;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('文書：書いて改行すると段落が分かれ、見出し・箇条書きにでき、保存される', (t) async {
    await _open(t, OfficeKind.doc, '白紙');
    await t.enterText(find.byKey(const ValueKey('doc-block-1')), 'まえがき\nつぎの段落');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('doc-block-2')), findsOneWidget);
    // 1つめの段落を見出しに
    await t.tap(find.byKey(const ValueKey('doc-block-1')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('doc-type-h1')));
    await t.pump();
    // 2つめの段落を箇条書きに
    await t.tap(find.byKey(const ValueKey('doc-block-2')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('doc-type-bullet')));
    await t.pump();
    await t.dragUntilVisible(
      find.byKey(const ValueKey('doc-bold')),
      find.byKey(const ValueKey('doc-toolbar')),
      const Offset(-200, 0),
    );
    await t.ensureVisible(find.byKey(const ValueKey('doc-bold')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('doc-bold')));
    await t.pump();
    expect(
      t.widget<IconButton>(find.byKey(const ValueKey('doc-bold'))).isSelected,
      isTrue,
      reason: 'bold button',
    );
    await t.pageBack();
    await t.pumpAndSettle();
    final f = await _saved(OfficeKind.doc);
    final d = DocData.fromJson(f.data);
    expect(
      [for (final b in d.blocks) b.type],
      [BlockType.title, BlockType.h1, BlockType.bullet],
    );
    expect(d.blocks[1].text, 'まえがき');
    expect(d.blocks[2].text, 'つぎの段落');
    expect(d.blocks[2].bold, isTrue);
  });

  testWidgets('表計算：数を入れて「合計」で式を作り、計算した値を出す', (t) async {
    await _open(t, OfficeKind.sheet, '白紙');
    for (final (r, v) in [(0, '5'), (1, '7'), (2, '8')]) {
      await t.tap(find.byKey(ValueKey('cell-A${r + 1}')));
      await t.pump();
      await t.enterText(find.byKey(const ValueKey('sheet-bar')), v);
      await t.tap(find.byKey(const ValueKey('sheet-ok')));
      await t.pump();
    }
    // A4 が選ばれている
    expect(find.text('A4'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('sheet-sum')));
    await t.pump();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cell-A4')),
        matching: find.text('20'),
      ),
      findsOneWidget,
    );
    await t.tap(find.byKey(const ValueKey('cell-B1')));
    await t.pump();
    await t.enterText(find.byKey(const ValueKey('sheet-bar')), '=A4/0');
    await t.tap(find.byKey(const ValueKey('sheet-ok')));
    await t.pump();
    expect(find.text('#エラー'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    final s = SheetData.fromJson((await _saved(OfficeKind.sheet)).data);
    expect(s.raw(0, 3), '=SUM(A1:A3)');
  });

  testWidgets('プレゼン：ひな形から作り、スライドを足して書き、発表できる', (t) async {
    await _open(t, OfficeKind.slides, '発表');
    expect(find.byKey(const ValueKey('slides-strip')), findsOneWidget);
    expect(find.byKey(const ValueKey('slide-thumb-0')), findsOneWidget);
    await t.dragUntilVisible(
      find.byKey(const ValueKey('slide-thumb-4')),
      find.byKey(const ValueKey('slides-strip')),
      const Offset(-200, 0),
    );
    await t.drag(
      find.byKey(const ValueKey('slides-strip')),
      const Offset(1000, 0),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('slide-thumb-1')));
    await t.pump();
    await t.dragUntilVisible(
      find.byKey(const ValueKey('slides-add')),
      find.byKey(const ValueKey('slides-strip')),
      const Offset(-200, 0),
    );
    await t.ensureVisible(find.byKey(const ValueKey('slides-add')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('slides-add')));
    await t.pumpAndSettle();
    await t.tap(find.text('箇条書き').last);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('slide-title')), '実験の方法');
    await t.enterText(
      find.byKey(const ValueKey('slide-body')),
      '材料をそろえる\n  ビーカー\n記録する',
    );
    await t.pump();
    expect(find.text('実験の方法'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('slides-play')));
    await t.pumpAndSettle();
    expect(find.text('3 / 6'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('slideshow')));
    await t.pumpAndSettle();
    expect(find.text('4 / 6'), findsOneWidget);
    await t.tap(find.byTooltip('発表をおわる'));
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    final d = SlidesData.fromJson((await _saved(OfficeKind.slides)).data);
    expect(d.slides, hasLength(6));
    expect(d.slides[2].bullets, [(0, '材料をそろえる'), (1, 'ビーカー'), (0, '記録する')]);
  });
}
