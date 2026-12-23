import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

void main() {
  test('教科の町にはそれぞれ主がいて、地図の上で歩いて会いに行ける', () {
    for (final a in Overworld.areas.where((a) => a.kind.isTown)) {
      final m = Journey.masterOf(a.id);
      expect(m != null, a.worldId != null, reason: a.id);
      if (m != null) {
        expect(Overworld.mapOf(a.id).find('M'), isNotNull, reason: a.id);
      }
    }
  });

  test('バッジを集めると、強い場所に入れるようになる', () {
    var p = RpgProgress.initial;
    final easy = Overworld.area('south_road');
    final hard = Overworld.area('crystal_valley');
    expect(Journey.canEnter(p, easy), isTrue);
    expect(Journey.canEnter(p, hard), isFalse);
    for (final m in Journey.masters.take(3)) {
      p = Journey.awardBadge(p, m.townId);
    }
    expect(Journey.badgeCount(p), 3);
    expect(Journey.canEnter(p, hard), isTrue);
  });

  test('はじまりの町から、バッジなしで行ける場所に主が1人はいる', () {
    // バッジ0で入れる場所だけをたどる
    final seen = {Overworld.startId};
    final q = [Overworld.startId];
    while (q.isNotEmpty) {
      final id = q.removeLast();
      for (final n in Overworld.linksOf(id).values) {
        if (Journey.requiredBadges(Overworld.area(n)) == 0 && seen.add(n)) {
          q.add(n);
        }
      }
    }
    expect(seen.any((id) => Journey.masterOf(id) != null), isTrue);
  });

  test('ライバルは順番にあらわれ、倒すと次へ進む', () {
    var p = RpgProgress.initial;
    expect(Journey.rivalAt(p, 'lakeside'), isNull);
    final first = Journey.rivalAt(p, 'south_road');
    expect(first?.id, 'first');
    p = Journey.beatRival(p, first!);
    expect(Journey.rivalAt(p, 'south_road'), isNull);
    // バッジがないと2回目はあらわれない
    expect(Journey.rivalAt(p, 'lakeside'), isNull);
    p = Journey.awardBadge(p, 'english_town');
    expect(Journey.rivalAt(p, 'lakeside')?.id, 'second');
  });

  test('頼みごとの進みを数え、済んだら記録する', () {
    var p = RpgProgress.initial;
    final q = Journey.questOf('start_town')!;
    expect(Journey.questProgress(p, q, wins: {'south_road': 2}, items: 0), 2);
    p = Journey.finishQuest(p, q);
    expect(Journey.questDone(p, q), isTrue);
    final t = Journey.questOf('japanese_town')!;
    p = TsukumoBox.add(
      p,
      const EnemyDef(id: 'x', name: 'x', maxHp: 1, attack: 1, look: 'sticky'),
      level: 7,
    );
    expect(Journey.questProgress(p, t, wins: const {}, items: 0), 7);
    for (final quest in Journey.quests) {
      expect(Overworld.areaOrNull(quest.townId), isNotNull);
      if (quest.areaId != null) {
        expect(Overworld.areaOrNull(quest.areaId!), isNotNull);
      }
    }
  });

  test('2台の記録を合わせると、バッジはどちらのものも残る', () {
    final a = Journey.awardBadge(RpgProgress.initial, 'english_town');
    final b = Journey.awardBadge(
      RpgProgress.initial.copyWith(totalExp: 100),
      'music_town',
    );
    final m = RecordMerge.progress(a, b);
    expect(Journey.badgeCount(m), 2);
  });
}
