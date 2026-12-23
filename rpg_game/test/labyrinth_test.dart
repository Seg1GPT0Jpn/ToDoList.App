import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

void main() {
  const player = PlayerStats(level: 10, maxHp: 122, attack: 28, defense: 11);
  const base =
      EnemyDef(id: 'e', name: '消しゴム', maxHp: 50, attack: 10, look: 'eraser');

  test('地図：同じ種なら同じ地図。どの部屋からも次の階へ進め、最後はボス', () {
    final a = LabyrinthMap.generate(42), b = LabyrinthMap.generate(42);
    expect(a.floors.length, LabyrinthMap.normalFloors + 1);
    expect(a.floors.last.values.single.room, LabyrinthRoom.boss);
    for (var f = 0; f < a.floors.length; f++) {
      expect(
        [
          for (final n in a.floors[f].values) '${n.lane}${n.room.name}${n.next}'
        ],
        [
          for (final n in b.floors[f].values) '${n.lane}${n.room.name}${n.next}'
        ],
      );
      if (f == a.bossFloor) continue;
      for (final n in a.floors[f].values) {
        expect(n.next, isNotEmpty);
        for (final l in n.next) {
          expect(a.node(f + 1, l), isNotNull, reason: '${n.key}→$l');
        }
      }
    }
    expect(a.floors[0].length, greaterThanOrEqualTo(2));
  });

  test('戦って勝つと報酬、受け取ると次へ。負けるとおしまい', () {
    final run = LabyrinthRun.start(
      seed: 7,
      depth: 1,
      subjects: ['english'],
      playerMaxHp: player.maxHp,
    );
    final first = run.reachable.first;
    expect(run.enter(first), isTrue);
    expect(first.room, LabyrinthRoom.battle);
    // 勝つまで次へは進めない
    expect(run.reachable, isEmpty);
    final enemy = run.enemyFor(first, base, player);
    expect(enemy.maxHp, greaterThan(player.attack * 3));
    run.finishBattle(
      victory: true,
      remainingHp: 100,
      correctCount: 5,
      answeredCount: 6,
    );
    expect(run.hp, 100);
    expect(run.reward!.cards, hasLength(3));
    final card = run.reward!.cards.first;
    final deckBefore = run.deck.length;
    run.claimReward(card: card);
    expect(run.deck.length, deckBefore + 1);
    expect(run.ink, greaterThan(40));
    expect(run.reachable, isNotEmpty);
    // 保存して読みなおしても同じ
    final again = LabyrinthRun.fromJson(run.toJson())!;
    expect(again.toJson(), run.toJson());
    expect(
      [for (final n in again.reachable) n.key],
      [for (final n in run.reachable) n.key],
    );
    // 次の戦いで負ける
    final next = run.reachable.first;
    run.enter(next);
    if (next.room.isFight) {
      run.finishBattle(
        victory: false,
        remainingHp: 0,
        correctCount: 1,
        answeredCount: 4,
      );
      expect(run.status, RunStatus.lost);
      expect(run.reachable, isEmpty);
      expect(run.expReward, greaterThan(0));
    }
  });

  test('お守り：戦いの補正・最大HP・お店の値引き', () {
    final run = LabyrinthRun.start(
      seed: 3,
      depth: 2,
      subjects: ['math'],
      playerMaxHp: 100,
    );
    run.charms = ['whetstone', 'thick_cover', 'royal_seal'];
    final b = run.bonusFor(LabyrinthRoom.boss);
    expect(b.attackRate, closeTo(1.15, 1e-9));
    expect(b.damageTakenRate, closeTo(0.85 * 0.7, 1e-9));
    expect(run.bonusFor(LabyrinthRoom.battle).damageTakenRate,
        closeTo(0.85, 1e-9));
    // りんごで最大HP +12
    run.enter(run.reachable.first);
    run.finishBattle(
        victory: true, remainingHp: 50, correctCount: 3, answeredCount: 3);
    run.reward = const LabyrinthReward(charms: ['apple']);
    run.claimReward(charm: 'apple');
    expect(run.maxHp, 112);
    expect(run.hp, 62);
    // 深いほど敵が強い
    final shallow = LabyrinthRun.start(
        seed: 3, depth: 1, subjects: ['math'], playerMaxHp: 100);
    final n = shallow.map.floors[0].values.first;
    expect(
      run.enemyFor(n, base, player).maxHp,
      greaterThan(shallow.enemyFor(n, base, player).maxHp),
    );
  });

  test('出来事・休憩・お店', () {
    final run = LabyrinthRun.start(
        seed: 11, depth: 1, subjects: ['english'], playerMaxHp: 100);
    run.enter(run.reachable.first);
    run.finishBattle(
        victory: true, remainingHp: 40, correctCount: 3, answeredCount: 3);
    run.claimReward();
    run.ink = 500;
    // 先へ進みながら、出た部屋を試す
    var sawEvent = false, sawShop = false, sawRest = false;
    for (var i = 0; i < 30 && run.status == RunStatus.active; i++) {
      final opts = run.reachable;
      if (opts.isEmpty) break;
      final n = opts.first;
      run.enter(n);
      switch (n.room) {
        case LabyrinthRoom.event:
          sawEvent = true;
          if (run.chooseEvent(1)) {
            run.finishEventFight(
                victory: true,
                remainingHp: run.hp,
                correctCount: 3,
                answeredCount: 3);
          }
          if (run.reward != null) run.claimReward();
        case LabyrinthRoom.shop:
          sawShop = true;
          final heal = run.shop!.firstWhere((s) => s.kind == 'heal');
          final ink = run.ink;
          expect(run.buy(heal), isTrue);
          expect(run.ink, ink - heal.price);
        case LabyrinthRoom.rest:
          sawRest = true;
          final hp = run.hp;
          run.rest();
          expect(run.hp, greaterThanOrEqualTo(hp));
        case LabyrinthRoom.treasure:
          run.claimReward(charm: run.reward!.charms.firstOrNull);
        case LabyrinthRoom.boss:
          run.finishBattle(
              victory: true,
              remainingHp: 10,
              correctCount: 9,
              answeredCount: 10);
        default:
          run.finishBattle(
              victory: true,
              remainingHp: run.hp,
              correctCount: 3,
              answeredCount: 3);
          if (run.reward != null) run.claimReward();
      }
    }
    expect(sawRest, isTrue);
    expect(sawEvent || sawShop, isTrue);
    expect(run.status, RunStatus.won);
    expect(run.expReward, greaterThan(120));
  });
}
