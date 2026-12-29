import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/edition.dart';
import '../app/services.dart';
import '../app/theme.dart';
import '../art/paper.dart';
import '../app/practice.dart';
import '../study/comprehensive_exam_screen.dart';
import '../study/weak_test_screen.dart';
import 'curriculum_map_screen.dart';
import 'growth_screen.dart';
import 'question_library_screen.dart';
import 'design.dart';

/// 学習ステータス：実際の正答率から計算した、分野ごとの熟練度。
///
/// ゲームのレベル（冒険Lv）とは別に、教科ごとの学習Lvと総合力を出す。
/// 「冒険Lv.35 だけど数学の確率が苦手」がひと目で分かるようにする。
class LearningStatusScreen extends StatelessWidget {
  const LearningStatusScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    return StreamBuilder<RpgProgress>(
      stream: services.repository.watch(),
      builder: (context, snap) {
        final progress = snap.data ?? RpgProgress.initial;
        final record = services.meta.record;
        final subjects = Proficiency.bySubject(record);
        final total = Proficiency.totalPower(record);
        final weak = Proficiency.weakestUnits(record);
        return Scaffold(
          appBar: AppBar(title: Text('学習ステータス', style: serif(18))),
          body: NotebookPaper(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(44, 16, 16, 24),
              children: [
                Row(
                  children: [
                    // Light には冒険（RPG）がないので、冒険Lv・科目の習熟Lv（戦いの強さ）は出さない
                    if (!lightEdition) ...[
                      _BigStat(label: '冒険Lv', value: '${progress.level}'),
                      const SizedBox(width: 10),
                    ],
                    _BigStat(
                      label: '総合力',
                      value: '$total',
                      color: TsuzuriColors.stamp,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '熟練度は、${lightEdition ? '' : 'ゲームで勝手に上がる数字ではなく、'}実際に答えた正答率から計算しています。'
                  '5問以上答えた分野だけ判定します。総合力は、${juniorEdition ? 5 : 6}教科すべての熟練度の平均（答えていない教科は0）。',
                  style: TextStyle(
                    fontSize: 12,
                    color: TsuzuriColors.inkSoft,
                    height: 1.5,
                  ),
                ),
                if (!lightEdition) ...[
                  const SizedBox(height: 10),
                  _MasteryCard(progress: progress),
                ],
                const SizedBox(height: 10),
                Card(
                  child: ListTile(
                    key: const ValueKey('open-curriculum-map'),
                    leading: Icon(
                      Icons.map_outlined,
                      color: TsuzuriColors.accent,
                    ),
                    title: const Text('学びの地図'),
                    subtitle: const Text('教科→科目→分野→単元→小単元ごとの進みぐあいと、単元ごとの練習'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CurriculumMapScreen(),
                      ),
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    key: const ValueKey('open-question-library'),
                    leading: Icon(
                      Icons.library_books_outlined,
                      color: TsuzuriColors.accent,
                    ),
                    title: const Text('問題集・解説'),
                    subtitle: const Text('全教科の問題を、答えと解説つきで見る・探す'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const QuestionLibraryScreen(),
                      ),
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    key: const ValueKey('open-growth'),
                    leading: Icon(Icons.alt_route, color: TsuzuriColors.accent),
                    title: const Text('成長と学習ルート'),
                    subtitle: const Text('初見正答率・応用・定着、学習の段階、苦手からさかのぼるルート、複合弱点'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GrowthScreen(),
                      ),
                    ),
                  ),
                ),
                Card(
                  child: ListTile(
                    key: const ValueKey('open-exam-from-status'),
                    leading: Icon(
                      Icons.assignment_outlined,
                      color: TsuzuriColors.stamp,
                    ),
                    title: const Text('総合演習'),
                    subtitle: const Text(
                      '3部構成・配点・制限時間つきの教科ごとの演習。分野・思考の種類ごとに分析',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const ComprehensiveExamScreen(subject: 'math'),
                      ),
                    ),
                  ),
                ),
                Card(
                  margin: const EdgeInsets.only(top: 8),
                  child: ListTile(
                    leading: const Icon(
                      Icons.fact_check_outlined,
                      color: TsuzuriColors.stamp,
                    ),
                    title: const Text('苦手克服小テスト'),
                    subtitle: const Text('苦手な単元から出題。アプリで解く（敵なし）か、紙のテスト（PDF）で'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const WeakTestScreen(),
                      ),
                    ),
                  ),
                ),
                if (weak.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('苦手な単元', style: serif(16)),
                  for (final (stage, score) in weak)
                    Card(
                      margin: const EdgeInsets.only(top: 6),
                      child: ListTile(
                        dense: true,
                        leading: _ScoreBadge(score.score),
                        title: Text(
                          '${RpgCatalog.world(stage.worldId).subject}・${stage.grammarTheme}',
                        ),
                        subtitle: Text(
                          '${stage.name}・${score.attempts}回答えて正答率${score.score}%',
                        ),
                        trailing: TextButton(
                          onPressed: () => startPractice(context, stage),
                          child: const Text('練習'),
                        ),
                      ),
                    ),
                ],
                _MistakeCard(
                  log: services.mistakes.log,
                  sureMiss: record.stats.values.fold(
                    0,
                    (n, s) => n + s.sureMiss,
                  ),
                ),
                const SizedBox(height: 14),
                for (final w in RpgCatalog.allWorlds)
                  _SubjectCard(
                    world: w,
                    level: Proficiency.subjectLevel(record, w.id),
                    fields: subjects[w.id] ?? const [],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
            ),
            Text(value, style: serif(26, color: color ?? TsuzuriColors.accent)),
          ],
        ),
      ),
    ),
  );
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge(this.score);
  final int score;

  @override
  Widget build(BuildContext context) {
    final color = score >= 80
        ? TsuzuriColors.correct
        : score >= 60
        ? TsuzuriColors.exp
        : TsuzuriColors.wrong;
    return CircleAvatar(
      radius: 16,
      backgroundColor: color,
      child: Text(
        '$score',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.world,
    required this.level,
    required this.fields,
  });

  final WorldDef world;
  final int level;
  final List<SkillScore> fields;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(world.subject, style: serif(16)),
                const SizedBox(width: 8),
                Text(
                  '学習Lv $level',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: TsuzuriColors.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final f in fields)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(
                        f.field,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: f.rated ? f.score / 100 : 0,
                          minHeight: 8,
                          backgroundColor: TsuzuriColors.gridLine,
                          color: f.score >= 80
                              ? TsuzuriColors.correct
                              : f.score >= 60
                              ? TsuzuriColors.exp
                              : TsuzuriColors.wrong,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(
                        f.rated ? '${f.score}' : '—',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 科目ごとの習熟Lv（戦いの強さに効く）。冒険Lvとは別にふえる
class _MasteryCard extends StatelessWidget {
  const _MasteryCard({required this.progress});

  final RpgProgress progress;

  @override
  Widget build(BuildContext context) {
    final courses = [
      for (final e in progress.masteryExp.entries)
        if (e.value > 0 && Curriculum.tryNode(e.key) != null)
          (e.key, Mastery.levelFor(e.value)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return Card(
      key: const ValueKey('mastery-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('科目の習熟Lv', style: serif(15)),
            const SizedBox(height: 4),
            Text(
              '冒険Lvは体の強さ（HP・守り）、習熟Lvはその科目での攻撃の強さ。'
              'ほかの科目を進めても、まだ学んでいない科目の敵はかんたんには倒せない。',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.5,
                color: TsuzuriColors.inkSoft,
              ),
            ),
            const SizedBox(height: 8),
            if (courses.isEmpty)
              Text(
                'まだありません。エリアで戦うと、その科目の習熟がたまります。',
                style: TextStyle(fontSize: 12.5, color: TsuzuriColors.inkSoft),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final (course, level) in courses)
                    Chip(
                      avatar: Icon(
                        subjectIcons[course.split('.').first] ?? Icons.school,
                        size: 16,
                        color: subjectColors[course.split('.').first],
                      ),
                      label: Text('${Mastery.courseName(course)} Lv$level'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// まちがいの種類（この30日）と、自信があったのにまちがえた数
class _MistakeCard extends StatelessWidget {
  const _MistakeCard({required this.log, required this.sureMiss});

  final MistakeLog log;
  final int sureMiss;

  @override
  Widget build(BuildContext context) {
    final since = RpgServices.today() - 30;
    final counts = log.counts(since: since);
    final total = counts.values.fold(0, (a, b) => a + b);
    if (total == 0 && sureMiss == 0) return const SizedBox.shrink();
    final top = log.top(since: since);
    final small = TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft);
    return Card(
      key: const ValueKey('mistake-card'),
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('まちがいの種類（この30日）', style: serif(16)),
            const SizedBox(height: 6),
            if (total > 0)
              for (final k in MistakeKind.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(width: 92, child: Text(k.label)),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: counts[k]! / total,
                          minHeight: 6,
                          color: TsuzuriColors.wrong,
                          backgroundColor: TsuzuriColors.tint(0xFFE8E0D2),
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: Text(
                          '${counts[k]}回',
                          textAlign: TextAlign.right,
                          style: small,
                        ),
                      ),
                    ],
                  ),
                ),
            if (top != null) ...[
              const SizedBox(height: 4),
              Text('いちばん多いのは「${top.label}」：${top.advice}', style: small),
            ],
            if (sureMiss > 0) ...[
              const SizedBox(height: 4),
              Text(
                '「自信あり」でまちがえた：$sureMiss回（思いこみに注意。解説をよく読もう）',
                key: const ValueKey('sure-miss-count'),
                style: small,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
