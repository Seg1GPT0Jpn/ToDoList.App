import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:rpg_game/rpg_game.dart';

import 'weak_test.dart';

/// フォントにない下付き数字（H₂O など）をふつうの数字にする
String _t(String s) => s.replaceAllMapped(
  RegExp('[₀-₉]'),
  (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x2080 + 0x30),
);

/// 苦手克服小テストを、紙に印刷できる PDF にする（A4。問題 → 解答と解説）。
/// PDF の部品は大きいので、この画面を使うときだけ読みこむ（deferred）。
Future<Uint8List> weakTestPdf({
  required String title,
  required List<String> units,
  required List<QuizQuestion> questions,
  required DateTime date,
}) async {
  final font = pw.Font.ttf(
    await rootBundle.load('assets/fonts/NotoSansJP-Regular.ttf'),
  );
  final theme = pw.ThemeData.withFont(base: font, bold: font);
  final doc = pw.Document(title: title, theme: theme);
  const ink = PdfColor.fromInt(0xFF2B2B2B);
  const line = PdfColor.fromInt(0xFF999999);
  final d = '${date.year}年${date.month}月${date.day}日';

  pw.Widget header(String sub) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(title, style: const pw.TextStyle(fontSize: 18)),
          ),
          pw.Text(sub, style: const pw.TextStyle(fontSize: 10)),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Text(
        '$d　範囲：${units.join('、')}',
        style: const pw.TextStyle(fontSize: 9, color: ink),
      ),
      pw.Divider(color: line),
    ],
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      header: (c) => c.pageNumber == 1
          ? pw.Column(
              children: [
                header('問題'),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Text('名前 ＿＿＿＿＿＿＿＿＿＿　　得点 ＿＿＿ / ${questions.length}'),
                  ],
                ),
                pw.SizedBox(height: 8),
              ],
            )
          : pw.SizedBox(),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.center,
        child: pw.Text(
          '${c.pageNumber} / ${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 9),
        ),
      ),
      build: (c) => [
        for (var i = 0; i < questions.length; i++)
          pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                for (final (j, l) in WeakTest.paperLines(questions[i]).indexed)
                  pw.Padding(
                    padding: pw.EdgeInsets.only(left: j == 0 ? 0 : 22, top: 2),
                    child: pw.Text(
                      _t(j == 0 ? '問${i + 1}　$l' : l),
                      style: pw.TextStyle(fontSize: j == 0 ? 11 : 10.5),
                    ),
                  ),
                pw.Container(
                  margin: const pw.EdgeInsets.only(left: 22, top: 6),
                  height:
                      questions[i].format == QuestionFormat.written ||
                          questions[i].format == QuestionFormat.order
                      ? 34
                      : 20,
                  decoration: const pw.BoxDecoration(
                    border: pw.Border(bottom: pw.BorderSide(color: line)),
                  ),
                  alignment: pw.Alignment.bottomLeft,
                  child: pw.Text(
                    '答え',
                    style: const pw.TextStyle(fontSize: 8, color: line),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      build: (c) => [
        header('解答・解説'),
        for (var i = 0; i < questions.length; i++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 8),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  _t('問${i + 1}　${WeakTest.paperAnswer(questions[i])}'),
                  style: const pw.TextStyle(fontSize: 11),
                ),
                if ((questions[i].explanation ?? '').isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 22, top: 2),
                    child: pw.Text(
                      _t(questions[i].explanation!),
                      style: const pw.TextStyle(fontSize: 9.5, color: ink),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
  return doc.save();
}
