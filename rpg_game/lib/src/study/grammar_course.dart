import 'grammar_course_data.dart';

/// 入試文法の授業プリントの1節
class GrammarNoteSection {
  const GrammarNoteSection({
    required this.heading,
    required this.points,
    this.examples = const [],
  });

  final String heading;

  /// 要点（箇条書き）
  final List<String> points;

  /// 例文（英文・訳）
  final List<(String, String)> examples;
}

/// 入試文法の単元（問題セット1つと授業プリント1枚）
class GrammarUnit {
  const GrammarUnit({
    required this.key,
    required this.title,
    required this.setId,
    required this.questionCount,
    required this.summary,
    required this.sections,
    required this.mistakes,
    required this.examTips,
  });

  final String key;
  final String title;
  final String setId;
  final int questionCount;

  /// この単元の本質（プリントの最初に出す）
  final String summary;
  final List<GrammarNoteSection> sections;

  /// よくある間違い
  final List<String> mistakes;

  /// 入試での問われ方
  final List<String> examTips;
}

/// 入試文法の授業（定期テスト・共通テスト・二次試験レベル）
abstract final class GrammarCourse {
  static const units = grammarCourseUnits;

  static int get totalQuestions =>
      units.fold(0, (sum, u) => sum + u.questionCount);

  static GrammarUnit? byKey(String key) =>
      units.where((u) => u.key == key).firstOrNull;
}
