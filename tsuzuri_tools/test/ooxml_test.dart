import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tsuzuri_tools/src/office/model.dart';
import 'package:tsuzuri_tools/src/office/ooxml.dart';

/// OFFICE_OUT を指定すると、作ったファイルをそこに書き出す（LibreOffice で開けるか確かめる用）
void _out(String name, List<int> bytes) {
  final dir = Platform.environment['OFFICE_OUT'];
  if (dir != null) File('$dir/$name').writeAsBytesSync(bytes);
}

String _part(List<int> zip, String name) {
  final a = ZipDecoder().decodeBytes(zip);
  return utf8.decode(a.findFile(name)!.content as List<int>);
}

void main() {
  final now = DateTime.utc(2026, 12, 29, 9);

  test('文書を .docx にする（見出し・箇条書き・番号・引用・太字・中央・特殊文字）', () {
    final doc = DocData([
      DocBlock(BlockType.title, '夏休みの自由研究 <レポート> & まとめ'),
      DocBlock(BlockType.h1, '1. はじめに'),
      DocBlock(BlockType.p, 'この研究では、身近な川の水質を調べました。\n2行目です。'),
      DocBlock(BlockType.bullet, '調べた場所：多摩川'),
      DocBlock(BlockType.bullet, '調べた日："8月1日"'),
      DocBlock(BlockType.h2, '方法'),
      DocBlock(BlockType.number, 'パックテストで COD を測る'),
      DocBlock(BlockType.number, '結果を表にまとめる'),
      DocBlock(BlockType.quote, '水は高きより低きに流る'),
      DocBlock(BlockType.p, '以上', bold: true, align: BlockAlign.right),
    ]);
    final bytes = buildDocx('自由研究', doc, now: now);
    _out('sample.docx', bytes);
    final xml = _part(bytes, 'word/document.xml');
    expect(xml, contains('&lt;レポート&gt; &amp; まとめ'));
    expect(xml, contains('<w:numId w:val="1"/>'));
    expect(xml, contains('<w:numId w:val="2"/>'));
    expect(xml, contains('<w:jc w:val="right"/>'));
    expect(xml, contains('<w:br/>'));
    expect(doc.toPlainText(), contains('1. パックテストで COD を測る'));
  });

  test('表を .xlsx にする（数・文字・式・太字・列の幅）', () {
    final s = SheetData.empty();
    s.setRaw(0, 0, '教科');
    s.setRaw(1, 0, '点数');
    s.bold.addAll(['A1', 'B1']);
    final subjects = ['国語', '数学', '英語', '理科', '社会'];
    final scores = [78, 92, 85, 64, 70];
    for (var i = 0; i < 5; i++) {
      s.setRaw(0, i + 1, subjects[i]);
      s.setRaw(1, i + 1, '${scores[i]}');
    }
    s.setRaw(0, 6, '合計');
    s.setRaw(1, 6, '=sum(B2:B6)');
    s.setRaw(0, 7, '平均');
    s.setRaw(1, 7, '=round(average(B2:B6),1)');
    s.setRaw(0, 8, '判定');
    s.setRaw(1, 8, '=IF(B8>=75,"よい","もう少し")');
    s.widths[0] = 140;
    expect(s.display(1, 6), '389');
    expect(s.display(1, 7), '77.8');
    expect(s.display(1, 8), 'よい');
    final bytes = buildXlsx('テストの点数', s, now: now);
    _out('sample.xlsx', bytes);
    final xml = _part(bytes, 'xl/worksheets/sheet1.xml');
    expect(xml, contains('<f>SUM(B2:B6)</f><v>389</v>'));
    expect(xml, contains('<f>ROUND(AVERAGE(B2:B6),1)</f>'));
    expect(
      xml,
      contains(
        't="str"><f>IF(B8&gt;=75,&quot;よい&quot;,&quot;もう少し&quot;)</f><v>よい</v>',
      ),
    );
    expect(xml, contains('s="1"'));
    expect(s.toCsv().split('\n').first, '教科,点数');
  });

  test('循環する式はエラーになり、止まらない', () {
    final s = SheetData.empty();
    s.setRaw(0, 0, '=B1+1');
    s.setRaw(1, 0, '=A1+1');
    expect(s.display(0, 0), '#循環');
    s.setRaw(2, 0, '=1/0');
    expect(s.display(2, 0), '#エラー');
  });

  test('プレゼンを .pptx にする（3つのレイアウト・色の組み合わせ）', () {
    for (final (i, th) in SlideTheme.all.indexed) {
      final deck = SlidesData([
        Slide(
          layout: SlideLayout.title,
          title: '文化祭の出し物',
          body: '2年3組\n2026年12月',
        ),
        Slide(
          title: 'やりたいこと',
          body: '謎解き脱出ゲーム\n  教室を3つ使う\n  所要時間 15分\n来場者アンケート',
        ),
        Slide(layout: SlideLayout.section, title: '役割分担', body: '準備と当日'),
        Slide(title: '', body: ''),
      ], theme: i);
      final bytes = buildPptx('文化祭', deck, now: now);
      if (i == 0 || i == 1) _out('sample_${th.name}.pptx', bytes);
      final xml = _part(bytes, 'ppt/slides/slide2.xml');
      expect(xml, contains('謎解き脱出ゲーム'));
      expect(xml, contains('marL="800100"'));
      expect(_part(bytes, 'ppt/presentation.xml'), contains('r:id="rId6"'));
    }
  });
}
