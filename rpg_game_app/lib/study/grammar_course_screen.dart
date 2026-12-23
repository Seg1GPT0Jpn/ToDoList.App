import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/services.dart';
import '../app/theme.dart';
import 'sea_battle_launcher.dart';

/// 入試文法の単元の問題を解く
Future<void> startGrammarUnit(BuildContext context, GrammarUnit u) async {
  final set = await RpgServices.of(context).questions.load(u.setId);
  if (set == null || !context.mounted) return;
  await startSeaBattle(
    context,
    title: '入試文法 ${u.title}',
    recordId: u.setId,
    questions: set.questions,
    worldId: RpgCatalog.englishWorldId,
    normalTimeLimitSeconds: 40,
  );
}

/// 「入試文法」タブ：単元ごとに、授業プリントと演習
class GrammarCourseTab extends StatelessWidget {
  const GrammarCourseTab({super.key});

  @override
  Widget build(BuildContext context) {
    const units = GrammarCourse.units;
    return ListView(
      padding: const EdgeInsets.fromLTRB(40, 12, 12, 24),
      children: [
        Text(
          '定期テスト・共通テスト・二次試験レベルの英文法。'
          '単元ごとに「授業プリント」で要点を確認してから、演習で解こう。'
          '（全${units.length}単元・${GrammarCourse.totalQuestions}問）',
          style: TextStyle(color: TsuzuriColors.inkSoft, height: 1.6),
        ),
        const SizedBox(height: 8),
        for (final (i, u) in units.indexed)
          Card(
            key: ValueKey('gx-unit-${u.key}'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i + 1}. ${u.title}（${u.questionCount}問）',
                    style: serif(17),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    u.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: TsuzuriColors.inkSoft,
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        key: ValueKey('gx-note-${u.key}'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GrammarNoteScreen(unit: u),
                          ),
                        ),
                        icon: const Icon(Icons.description_outlined, size: 18),
                        label: const Text('授業プリント'),
                      ),
                      const SizedBox(width: 4),
                      FilledButton.icon(
                        key: ValueKey('gx-play-${u.key}'),
                        onPressed: () => startGrammarUnit(context, u),
                        icon: const Icon(Icons.edit_note, size: 18),
                        label: const Text('演習'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 授業プリント（要点・例文・よくある間違い・入試での問われ方）
class GrammarNoteScreen extends StatelessWidget {
  const GrammarNoteScreen({super.key, required this.unit});

  final GrammarUnit unit;

  @override
  Widget build(BuildContext context) {
    final ink = TsuzuriColors.ink;
    Widget box(String label, Color color, List<Widget> children) => Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border(left: BorderSide(color: color, width: 4)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );
    Widget bullet(String s) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('・', style: TextStyle(color: ink, height: 1.6)),
          Expanded(
            child: Text(s, style: TextStyle(color: ink, height: 1.6)),
          ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text('授業プリント：${unit.title}')),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: [
            Text(unit.title, style: serif(24)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: TsuzuriColors.tint(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                unit.summary,
                style: TextStyle(color: ink, height: 1.7),
              ),
            ),
            for (final (i, s) in unit.sections.indexed) ...[
              const SizedBox(height: 18),
              Text('${i + 1}. ${s.heading}', style: serif(18)),
              const SizedBox(height: 6),
              for (final p in s.points) bullet(p),
              if (s.examples.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: TsuzuriColors.card,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: TsuzuriColors.gridLine),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (en, ja) in s.examples)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                en,
                                style: TextStyle(
                                  color: ink,
                                  fontWeight: FontWeight.w700,
                                  height: 1.5,
                                ),
                              ),
                              Text(
                                ja,
                                style: TextStyle(
                                  color: TsuzuriColors.inkSoft,
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
            box('よくある間違い', const Color(0xFFC0504D), [
              for (final m in unit.mistakes) bullet(m),
            ]),
            box('入試ではこう問われる', const Color(0xFF2E6FA8), [
              for (final m in unit.examTips) bullet(m),
            ]),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const ValueKey('gx-note-play'),
              onPressed: () => startGrammarUnit(context, unit),
              icon: const Icon(Icons.edit_note),
              label: Text('この単元を演習する（${unit.questionCount}問）'),
            ),
          ],
        ),
      ),
    );
  }
}
