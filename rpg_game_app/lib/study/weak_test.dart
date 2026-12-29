import 'dart:math';

import 'package:rpg_game/rpg_game.dart';

/// 苦手克服小テスト：正答率の低い単元から、まちがえた問題・まだ解いていない問題を中心に集める。
class WeakTest {
  const WeakTest._();

  /// 苦手な単元（5問以上解いて、正答率が [threshold]% 未満。低い順）
  static List<NodeProgress> weakUnits(
    LearningRecord record, {
    String? subject,
    int limit = 5,
    int threshold = 80,
  }) =>
      CurriculumProgress.of(record)
          .weakest(under: subject, limit: limit)
          .where((p) => (p.accuracy ?? 100) < threshold)
          .toList();

  /// 紙に印刷できる問題か（長文・図のある問題・小問つきは画面だけ）
  static bool printable(QuizQuestion q) =>
      q.passage == null &&
      q.figure == null &&
      q.format != QuestionFormat.multiStep;

  /// 問題を集める。[n] 問を単元ごとに均等に分け、
  /// まちがえたことがある問題 → まだ解いていない問題 → 解けた問題 の順に入れる
  static Future<List<QuizQuestion>> pick({
    required QuestionSource source,
    required LearningRecord record,
    required List<String> units,
    required int n,
    Random? random,
    bool paper = false,
  }) async {
    final rnd = random ?? Random();
    if (units.isEmpty || n <= 0) return [];
    final per = (n / units.length).ceil();
    final out = <QuizQuestion>[];
    final seen = <String>{};
    for (final unit in units) {
      final pool = <QuizQuestion>[];
      for (final id in CurriculumProgress.setsFor(unit).take(12)) {
        final set = await source.load(id);
        if (set == null) continue;
        for (final q in set.questions) {
          final u = q.unit ?? '';
          if (u != unit && !u.startsWith('$unit.')) continue;
          if (q.passage != null || (paper && !printable(q))) continue;
          if (seen.add(q.id)) pool.add(q);
        }
      }
      pool.shuffle(rnd);
      int rank(QuizQuestion q) {
        final s = record.stats[q.id];
        if (s == null || s.attempts == 0) return 1;
        return s.wrong > 0 && s.streak < 2 ? 0 : 2;
      }

      pool.sort((a, b) => rank(a).compareTo(rank(b)));
      out.addAll(pool.take(per));
    }
    out.shuffle(rnd);
    return out.take(n).toList();
  }

  /// 紙のテストに書く、問題の本文（選択肢・並べ替えの語などをふくむ）
  static List<String> paperLines(QuizQuestion q) {
    final lines = <String>[q.prompt];
    final s = q.sentence;
    if (s != null && s.isNotEmpty && q.format != QuestionFormat.cloze) {
      lines.add(s);
    }
    const marks = ['ア', 'イ', 'ウ', 'エ', 'オ', 'カ', 'キ', 'ク', 'ケ', 'コ'];
    switch (q.format) {
      case QuestionFormat.choice:
        lines.add(
          [
            for (var i = 0; i < q.choices.length; i++)
              '${marks[i % marks.length]}．${q.choices[i]}',
          ].join('　'),
        );
      case QuestionFormat.trueFalse:
        lines.add('正しければ○、誤りなら×を書きなさい。');
      case QuestionFormat.multiSelect:
        final o = q.multiSelect!.options;
        lines.add('（あてはまるものをすべて選びなさい）');
        lines.add(
          [
            for (var i = 0; i < o.length; i++)
              '${marks[i % marks.length]}．${o[i]}',
          ].join('　'),
        );
      case QuestionFormat.order:
        final items = [...q.order!.items]..sort();
        lines.add('（${items.join(' / ')}）');
      case QuestionFormat.cloze:
        lines.add(
          q.cloze!.text.replaceAllMapped(
            RegExp(r'\[(\d+)\]'),
            (m) => '（ ${m[1]} ）',
          ),
        );
      case QuestionFormat.numeric:
        final u = q.numeric!.unit;
        if (u.isNotEmpty) lines.add('（単位：$u）');
      case QuestionFormat.multiStep:
      case QuestionFormat.written:
        break;
    }
    return lines;
  }

  /// 解答のときの答え（選択肢は記号もつける）
  static String paperAnswer(QuizQuestion q) {
    if (q.format == QuestionFormat.choice) {
      const marks = ['ア', 'イ', 'ウ', 'エ', 'オ', 'カ', 'キ', 'ク', 'ケ', 'コ'];
      return '${marks[q.answerIndex % marks.length]}（${q.answer}）';
    }
    if (q.format == QuestionFormat.trueFalse) return q.truth! ? '○' : '×';
    return q.answer;
  }
}
