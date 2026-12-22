import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/services.dart';
import '../app/theme.dart';
import '../art/enemy_painter.dart';
import '../battle/battle_screen.dart';
import 'navigator_card.dart';
import 'streak_store.dart';
import 'design.dart';

/// ホームの「冒険の手帳」：称号・連続日数・次の目標・デイリークエスト・教科レベル
class AdventureCard extends StatelessWidget {
  const AdventureCard({super.key, required this.progress});

  final RpgProgress progress;

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    final meta = services.meta;
    return ListenableBuilder(
      listenable: Listenable.merge([
        meta,
        services.homeFeatures,
        services.settings,
      ]),
      builder: (context, _) {
        final today = RpgServices.today();
        final record = meta.record;
        final journal = meta.journal;
        final quests = DailyQuests.forDay(
          today,
          services.questSubjects(progress),
        );
        final qs = journal.quest.day == today
            ? journal.quest
            : QuestState(day: today);
        // 学習ナビと同じ数え方（復習の日が来た問題の数）
        final due = record.stats.values.where((s) => s.isDue(today)).length;
        final open = HomeFeature.open(
          progress,
          all: services.settings.value.allFeatures,
        );
        services.homeFeatures.prepare(open);
        final next = services.settings.value.allFeatures
            ? null
            : HomeFeature.next(progress);
        return PaperCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_stories,
                    size: 18,
                    color: TsuzuriColors.accent,
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(child: Text('冒険の手帳', style: serif(15))),
                  if (journal.title.isNotEmpty)
                    _Tag('〈${journal.title}〉', TsuzuriColors.accent),
                  const SizedBox(width: Space.xs),
                  const StreakTag(),
                ],
              ),
              const SizedBox(height: Space.s),
              _NextGoal(progress: progress, due: due),
              const SizedBox(height: Space.s),
              NavigatorCard(record: record, today: today),
              const SizedBox(height: Space.s),
              _DailyChallengeCard(progress: progress, day: today),
              const SizedBox(height: Space.s),
              if (quests.isNotEmpty) ...[
                const Text(
                  '今日のクエスト',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                for (final q in quests)
                  _QuestRow(
                    quest: q,
                    value: qs.progress[q.id] ?? 0,
                    claimed: qs.claimed.contains(q.id),
                    onClaim: () => _claim(context, q, qs),
                  ),
              ],
              const SizedBox(height: Space.s),
              _SubjectLevels(record: record),
              if (next != null)
                Padding(
                  padding: const EdgeInsets.only(top: Space.s),
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 14,
                        color: TsuzuriColors.inkSoft,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'エリアをあと ${next.clears - progress.clearedStageIds.length} つクリアすると「${next.label}」が使えるようになります',
                          key: const ValueKey('home-next-feature'),
                          style: TextStyle(
                            fontSize: 12,
                            color: TsuzuriColors.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _claim(BuildContext context, QuestDef q, QuestState s) async {
    final services = RpgServices.of(context);
    final latest = await services.repository.load();
    final r = Progression.addExp(latest, q.rewardExp);
    await services.repository.save(r.progress);
    await services.meta.save(
      journal: services.meta.journal.copyWith(
        quest: QuestState(
          day: s.day,
          progress: s.progress,
          claimed: {...s.claimed, q.id},
        ),
      ),
    );
    final leveled = r.after.level > r.before.level;
    if (leveled) {
      services.music.jingle('levelup');
    } else {
      services.music.se('se_chest');
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          leveled
              ? '経験値 +${q.rewardExp}！ レベル ${r.after.level} になった！'
              : '経験値 +${q.rewardExp} を受け取った！',
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(Radii.chip),
      border: Border.all(color: color),
    ),
    child: Text(text, style: TextStyle(fontSize: 11, color: color)),
  );
}

/// 次にやること（迷わないように1つだけ示す）
class _NextGoal extends StatelessWidget {
  const _NextGoal({required this.progress, required this.due});
  final RpgProgress progress;
  final int due;

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    String text;
    if (due > 0) {
      text = '復習の塔で $due 問の復習が待っています';
    } else {
      text = '全エリア制覇！ 復習の塔で知識をみがこう';
      outer:
      for (final w in RpgCatalog.worlds) {
        if (services.unlock.availabilityOf(progress, w) !=
            WorldAvailability.playable) {
          continue;
        }
        for (final s in w.stages) {
          if (!progress.clearedStageIds.contains(s.id)) {
            text = '${w.subject}「${s.name}」をクリアしよう';
            break outer;
          }
        }
      }
    }
    return Row(
      children: [
        const Icon(Icons.flag, size: 16, color: TsuzuriColors.stamp),
        const SizedBox(width: Space.xs),
        Expanded(
          child: Text(
            '次の目標：$text',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _QuestRow extends StatelessWidget {
  const _QuestRow({
    required this.quest,
    required this.value,
    required this.claimed,
    required this.onClaim,
  });

  final QuestDef quest;
  final int value;
  final bool claimed;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final done = value >= quest.goal;
    return Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Row(
        children: [
          Icon(
            claimed
                ? Icons.check_circle
                : done
                ? Icons.card_giftcard
                : Icons.radio_button_unchecked,
            size: 16,
            color: done ? TsuzuriColors.correct : TsuzuriColors.inkSoft,
          ),
          const SizedBox(width: Space.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  quest.title,
                  style: TextStyle(
                    fontSize: 12,
                    decoration: claimed ? TextDecoration.lineThrough : null,
                  ),
                ),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: (value / quest.goal).clamp(0, 1),
                    minHeight: 4,
                    backgroundColor: TsuzuriColors.tint(0xFFEDE3D1),
                    color: TsuzuriColors.exp,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          if (done && !claimed)
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: onClaim,
              child: Text('+${quest.rewardExp}EXP'),
            )
          else
            Text(
              '${value.clamp(0, quest.goal)}/${quest.goal}',
              style: const TextStyle(fontSize: 11),
            ),
        ],
      ),
    );
  }
}

/// 教科レベル（習得した問題の数で上がる）
class _SubjectLevels extends StatelessWidget {
  const _SubjectLevels({required this.record});
  final LearningRecord record;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[];
    for (final w in RpgCatalog.allWorlds) {
      if (record.answeredCount(w.id) == 0) continue;
      final m = record.masteredCount(w.id);
      final lv = LearningRecord.levelFor(m);
      final next = LearningRecord.masteredForLevel(lv + 1) - m;
      final color = subjectColors[w.id] ?? TsuzuriColors.accent;
      chips.add(
        Tooltip(
          message: '習得 $m 問。あと $next 問でレベル ${lv + 1}',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(Radii.chip),
              border: Border.all(color: color),
            ),
            child: Text(
              '${w.subject} Lv$lv（あと$next）',
              style: TextStyle(fontSize: 11, color: color),
            ),
          ),
        ),
      );
    }
    if (chips.isEmpty) {
      return Text(
        '問題を解くと、教科ごとのレベルがここに出ます（3回続けて正解で「習得」）',
        style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
      );
    }
    return Wrap(spacing: Space.xs, runSpacing: Space.xs, children: chips);
  }
}

/// 今日の挑戦状：クリアしたエリアから、日替わりで強化された魔物が1体現れる
class _DailyChallengeCard extends StatelessWidget {
  const _DailyChallengeCard({required this.progress, required this.day});

  final RpgProgress progress;
  final int day;

  Future<void> _start(BuildContext context, StageDef stage) async {
    final services = RpgServices.of(context);
    final pool = await services.loadStagePool(stage);
    final latest = await services.repository.load();
    if (pool == null || !pool.origin.usableInRpg || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BattleScreen(
          world: RpgCatalog.world(stage.worldId),
          stage: stage,
          questions: pool.questions,
          progress: latest,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stage = DailyChallenge.of(progress, day);
    if (stage == null) return const SizedBox.shrink();
    final done = DailyChallenge.done(progress, day);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: TsuzuriColors.tint(0xFFFFF4E0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD9822B), width: 1.5),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 48,
            child: CustomPaint(painter: _LookPainter(stage.enemy)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_outlined,
                      size: 15,
                      color: Color(0xFFB0601A),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '今日の挑戦状',
                      style: serif(13, color: const Color(0xFFB0601A)),
                    ),
                  ],
                ),
                Text(
                  '${stage.enemy.name}（${RpgCatalog.world(stage.worldId).subject}・${stage.enemy.effectiveAbility == EnemyAbility.none ? '能力なし' : stage.enemy.effectiveAbility.label}）',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  done
                      ? '今日はたおした！ また明日、別の魔物が現れる'
                      : 'たおすと経験値 ${stage.expReward}（ふつうの3倍）',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: TsuzuriColors.inkSoft,
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD9822B),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: done ? null : () => _start(context, stage),
            child: Text(done ? '達成' : '挑む'),
          ),
        ],
      ),
    );
  }
}

class _LookPainter extends CustomPainter {
  _LookPainter(this.enemy);
  final EnemyDef enemy;
  @override
  void paint(Canvas canvas, Size size) => paintEnemy(
    canvas,
    size.shortestSide,
    enemy.look,
    0.5,
    color: enemy.color,
  );
  @override
  bool shouldRepaint(_LookPainter old) => false;
}

/// ワードシティ（英単語で街づくり）の入口。ホームのまとまりの上に大きく出す
