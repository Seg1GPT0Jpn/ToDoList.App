import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/practice.dart';
import '../app/services.dart';
import '../app/theme.dart';
import '../art/paper.dart';
import '../meta/design.dart';
import '../meta/growth_screen.dart';
import '../meta/review_tower_screen.dart';
import 'common_test_screens.dart';
import 'comprehensive_exam_screen.dart';

Color _scoreColor(int score) => score >= 80
    ? TsuzuriColors.correct
    : score >= 60
    ? TsuzuriColors.exp
    : TsuzuriColors.wrong;

Widget _badge(int score) => CircleAvatar(
  radius: 16,
  backgroundColor: _scoreColor(score),
  child: Text(
    '$score',
    style: const TextStyle(
      color: Colors.white,
      fontWeight: FontWeight.w800,
      fontSize: 12,
    ),
  ),
);

String _subjectName(String id) =>
    RpgCatalog.allWorlds.where((w) => w.id == id).firstOrNull?.subject ?? id;

/// 苦手の演習：実際の正答率が低い単元から順に、練習バトルをする
class WeakPracticeScreen extends StatefulWidget {
  const WeakPracticeScreen({super.key});

  @override
  State<WeakPracticeScreen> createState() => _WeakPracticeScreenState();
}

class _WeakPracticeScreenState extends State<WeakPracticeScreen> {
  String? _subject;

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    return ListenableBuilder(
      listenable: services.meta,
      builder: (context, _) {
        final record = services.meta.record;
        final all = Proficiency.weakestUnits(record, limit: 1000);
        final subjects = <String>{for (final (stage, _) in all) stage.worldId}
            .toList();
        final subject = subjects.contains(_subject) ? _subject : null;
        final list = [
          for (final e in all)
            if (subject == null || e.$1.worldId == subject) e,
        ].take(15).toList();
        return Scaffold(
          appBar: AppBar(title: Text('苦手の演習', style: serif(18))),
          body: NotebookPaper(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(44, 16, 16, 24),
              children: [
                Text(
                  '5問以上答えた単元を、実際の正答率が低い順に並べています。'
                  '練習しても冒険の進み方は変わりませんが、答えた結果は熟練度に入ります。',
                  style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
                ),
                const SizedBox(height: Space.s),
                if (subjects.length > 1)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      ChoiceChip(
                        key: const ValueKey('weak-subject-all'),
                        label: const Text('全教科'),
                        selected: subject == null,
                        onSelected: (_) => setState(() => _subject = null),
                      ),
                      for (final id in subjects)
                        ChoiceChip(
                          key: ValueKey('weak-subject-$id'),
                          label: Text(_subjectName(id)),
                          selected: subject == id,
                          onSelected: (_) => setState(() => _subject = id),
                        ),
                    ],
                  ),
                const SizedBox(height: Space.s),
                if (list.isEmpty)
                  PaperCard(
                    child: Text(
                      'まだ苦手を判定できるほど答えていません。冒険や定期テストの海で問題に答えると、ここに苦手な単元が出ます。',
                      key: const ValueKey('weak-empty'),
                      style: TextStyle(color: TsuzuriColors.inkSoft),
                    ),
                  )
                else ...[
                  FilledButton.icon(
                    key: const ValueKey('weak-start-first'),
                    onPressed: () => startPractice(context, list.first.$1),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(
                      'いちばん苦手な「${list.first.$1.grammarTheme.isEmpty ? list.first.$1.name : list.first.$1.grammarTheme}」から練習',
                    ),
                  ),
                  for (final (stage, score) in list)
                    Card(
                      margin: const EdgeInsets.only(top: 6),
                      child: ListTile(
                        key: ValueKey('weak-unit-${stage.id}'),
                        dense: true,
                        leading: _badge(score.score),
                        title: Text(
                          '${_subjectName(stage.worldId)}・${stage.grammarTheme.isEmpty ? stage.name : stage.grammarTheme}',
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
                const SizedBox(height: Space.m),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ReviewTowerScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.castle_outlined),
                  label: const Text('間違えた問題そのものを復習する（復習の塔）'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 志望校のタイプ（受験科目の目安）
class TargetPreset {
  const TargetPreset(this.id, this.label, this.subjects, this.note);
  final String id;
  final String label;
  final List<String> subjects;
  final String note;

  static const all = [
    TargetPreset('national_bun', '国公立大（文系）', [
      'english',
      'japanese',
      'math',
      'social',
      'science',
      'information',
    ], '共通テストは6教科8科目が基本。二次は英語・国語に、数学か地歴が多い'),
    TargetPreset('national_ri', '国公立大（理系）', [
      'english',
      'math',
      'science',
      'japanese',
      'social',
      'information',
    ], '共通テストは6教科8科目が基本。二次は英語・数学・理科が多い'),
    TargetPreset('medical', '医学部', [
      'english',
      'math',
      'science',
      'japanese',
      'social',
      'information',
    ], '共通テストで高得点が必要。二次は英語・数学・理科2科目が多い'),
    TargetPreset('private_bun', '私立大（文系）', [
      'english',
      'japanese',
      'social',
    ], '英語・国語・地歴公民（または数学）の3教科が多い'),
    TargetPreset('private_ri', '私立大（理系）', [
      'english',
      'math',
      'science',
    ], '英語・数学・理科の3教科が多い'),
    TargetPreset('kyotsu', '共通テスト利用', [
      'english',
      'japanese',
      'math',
    ], '大学ごとに使う科目が違う。下で科目を選んでください'),
  ];
}

/// 志望校ごとの演習：志望校の受験科目にしぼって、総合演習と苦手の練習をする
class TargetSchoolScreen extends StatefulWidget {
  const TargetSchoolScreen({super.key});

  @override
  State<TargetSchoolScreen> createState() => _TargetSchoolScreenState();
}

class _TargetSchoolScreenState extends State<TargetSchoolScreen> {
  static const _kName = 'target_school_name';
  static const _kPreset = 'target_school_preset';
  static const _kSubjects = 'target_school_subjects';

  final _name = TextEditingController();
  String? _preset;
  List<String> _subjects = [];
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final prefs = RpgServices.of(context).personalBooks.prefs;
    _name.text = prefs.getString(_kName) ?? '';
    _preset = prefs.getString(_kPreset);
    _subjects = [
      for (final s in prefs.getStringList(_kSubjects) ?? const <String>[])
        if (examSubjects.contains(s)) s,
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final prefs = RpgServices.of(context).personalBooks.prefs;
    prefs.setString(_kName, _name.text.trim());
    if (_preset == null) {
      prefs.remove(_kPreset);
    } else {
      prefs.setString(_kPreset, _preset!);
    }
    prefs.setStringList(_kSubjects, _subjects);
  }

  void _pick(TargetPreset p) {
    setState(() {
      _preset = p.id;
      _subjects = [...p.subjects];
    });
    _save();
  }

  void _toggle(String id) {
    setState(() {
      _subjects = _subjects.contains(id)
          ? (_subjects.toList()..remove(id))
          : [
              for (final s in examSubjects)
                if (s == id || _subjects.contains(s)) s,
            ];
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    final preset = TargetPreset.all.where((p) => p.id == _preset).firstOrNull;
    final usesCommon =
        preset != null &&
        preset.id != 'private_bun' &&
        preset.id != 'private_ri';
    return Scaffold(
      appBar: AppBar(title: Text('志望校ごとの演習', style: serif(18))),
      body: NotebookPaper(
        child: ListenableBuilder(
          listenable: services.meta,
          builder: (context, _) {
            final record = services.meta.record;
            final bySubject = Proficiency.bySubject(record);
            return ListView(
              padding: const EdgeInsets.fromLTRB(44, 16, 16, 24),
              children: [
                TextField(
                  key: const ValueKey('target-name'),
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: '志望校・学部（自由に書けます）',
                    hintText: '例：〇〇大学 経済学部',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => _save(),
                ),
                const SizedBox(height: Space.m),
                Text('志望校のタイプ', style: serif(15)),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final p in TargetPreset.all)
                      ChoiceChip(
                        key: ValueKey('target-preset-${p.id}'),
                        label: Text(p.label),
                        selected: p.id == _preset,
                        onSelected: (_) => _pick(p),
                      ),
                  ],
                ),
                if (preset != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${preset.note}（目安です。科目は大学・学部ごとに違うので、募集要項で確かめて下で調整してください）',
                      style: TextStyle(
                        fontSize: 12,
                        color: TsuzuriColors.inkSoft,
                      ),
                    ),
                  ),
                const SizedBox(height: Space.m),
                Text('受験科目', style: serif(15)),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final id in examSubjects)
                      FilterChip(
                        key: ValueKey('target-subject-$id'),
                        label: Text(_subjectName(id)),
                        selected: _subjects.contains(id),
                        onSelected: (_) => _toggle(id),
                      ),
                  ],
                ),
                const SizedBox(height: Space.m),
                if (_subjects.isEmpty)
                  PaperCard(
                    child: Text(
                      '志望校のタイプか受験科目を選ぶと、科目ごとの演習と苦手がここに出ます。',
                      style: TextStyle(color: TsuzuriColors.inkSoft),
                    ),
                  )
                else ...[
                  if (usesCommon)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.s),
                      child: OutlinedButton.icon(
                        key: const ValueKey('target-common'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const CommonTestRuinsScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.account_balance_outlined),
                        label: const Text('共通テスト遺跡で、共通テストの形式に慣れる'),
                      ),
                    ),
                  for (final id in _subjects)
                    _SubjectPlan(
                      subject: id,
                      fields: bySubject[id] ?? const [],
                      weak: Proficiency.weakestUnits(
                        record,
                        subject: id,
                        limit: 2,
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SubjectPlan extends StatelessWidget {
  const _SubjectPlan({
    required this.subject,
    required this.fields,
    required this.weak,
  });

  final String subject;
  final List<SkillScore> fields;
  final List<(StageDef, SkillScore)> weak;

  @override
  Widget build(BuildContext context) {
    final rated = fields.where((f) => f.rated).toList();
    final avg = rated.isEmpty
        ? null
        : (rated.map((f) => f.score).reduce((a, b) => a + b) / rated.length)
              .round();
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: PaperCard(
        key: ValueKey('target-plan-$subject'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(_subjectName(subject), style: serif(16))),
                if (avg != null)
                  _badge(avg)
                else
                  Text(
                    'まだ判定なし',
                    style: TextStyle(
                      fontSize: 11,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
              ],
            ),
            for (final (stage, score) in weak)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '苦手：${stage.grammarTheme.isEmpty ? stage.name : stage.grammarTheme}（正答率${score.score}%）',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: () => startPractice(context, stage),
                      child: const Text('練習'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            FilledButton.tonalIcon(
              key: ValueKey('target-exam-$subject'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ComprehensiveExamScreen(subject: subject),
                ),
              ),
              icon: const Icon(Icons.assignment_outlined, size: 18),
              label: Text('${_subjectName(subject)}の総合演習'),
            ),
          ],
        ),
      ),
    );
  }
}
