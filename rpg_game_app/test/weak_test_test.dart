import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/study/weak_test.dart';
import 'package:rpg_game_app/study/weak_test_pdf.dart';

QuestionSet _set(String path) => QuestionSet.fromJson(
      jsonDecode(File('../rpg_game/assets/questions/$path').readAsStringSync())
          as Map<String, dynamic>,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('苦手克服小テストの PDF を作れる（問題と解答）', () async {
    final qs = [
      ..._set('english/english_gd_passive.json').questions.take(6),
      ..._set('math/math_gd_factor.json').questions.take(2),
      ..._set('science/science_gd_ohm.json').questions.take(2),
      ..._set('science/science_gd_bio_cell.json').questions.take(3),
    ];
    expect(qs.every(WeakTest.printable), isTrue);
    for (final q in qs) {
      expect(WeakTest.paperLines(q), isNotEmpty);
      expect(WeakTest.paperAnswer(q), isNotEmpty);
    }
    final bytes = await weakTestPdf(
      title: '苦手克服小テスト',
      units: ['受動態', '因数分解'],
      questions: qs,
      date: DateTime(2026, 12, 30),
    );
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    final out = Platform.environment['WEAK_PDF_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
