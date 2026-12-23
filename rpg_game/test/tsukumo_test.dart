import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

const _slime =
    EnemyDef(id: 'e1', name: 'フセンジャー', maxHp: 10, attack: 3, look: 'sticky');

BattleSummary _won({int correct = 5, int answered = 5, int combo = 5}) =>
    BattleSummary(
      won: true,
      correctCount: correct,
      answeredCount: answered,
      maxCombo: combo,
      remainingHp: 10,
      maxHp: 10,
      turns: const [],
    );

void main() {
  test('勝つと仲間になる確率があり、全問正解で上がる', () {
    expect(TsukumoBox.befriendChance(_won(correct: 3, answered: 5, combo: 1)),
        closeTo(0.35, 1e-9));
    expect(TsukumoBox.befriendChance(_won()), greaterThan(0.6));
    expect(
      TsukumoBox.befriendChance(const BattleSummary(
          won: false,
          correctCount: 0,
          answeredCount: 3,
          maxCombo: 0,
          remainingHp: 0,
          maxHp: 10,
          turns: [])),
      0,
    );
  });

  test('仲間を加えると、3体までは自動で連れていく', () {
    var p = RpgProgress.initial;
    for (var i = 0; i < 4; i++) {
      p = TsukumoBox.add(p, _slime);
    }
    expect(TsukumoBox.all(p), hasLength(4));
    expect(TsukumoBox.party(p), hasLength(3));
    final fourth =
        TsukumoBox.all(p).firstWhere((t) => !p.tsukumoParty.contains(t.id));
    // 3体いっぱいのときは連れていけない
    expect(TsukumoBox.toggleParty(p, fourth.id).tsukumoParty, hasLength(3));
    final first = p.tsukumoParty.first;
    p = TsukumoBox.toggleParty(p, first);
    p = TsukumoBox.toggleParty(p, fourth.id);
    expect(p.tsukumoParty, contains(fourth.id));
    p = TsukumoBox.release(p, fourth.id);
    expect(TsukumoBox.all(p), hasLength(3));
    expect(p.tsukumoParty, isNot(contains(fourth.id)));
  });

  test('箱がいっぱいなら加わらない', () {
    var p = RpgProgress.initial;
    for (var i = 0; i < TsukumoBox.capacity + 3; i++) {
      p = TsukumoBox.add(p, _slime);
    }
    expect(TsukumoBox.all(p), hasLength(TsukumoBox.capacity));
  });

  test('経験値でレベルが上がり、Lv10・Lv25で進化して名前が変わる', () {
    var p = TsukumoBox.add(RpgProgress.initial, _slime);
    var t = TsukumoBox.party(p).single;
    expect(t.form, 0);
    expect(t.displayName, 'フセンジャー');
    final (p2, growth) = TsukumoBox.gainExp(p, 2000);
    t = TsukumoBox.party(p2).single;
    expect(growth.single.leveledUp, isTrue);
    expect(growth.single.evolved, isTrue);
    expect(t.level, greaterThanOrEqualTo(10));
    expect(t.displayName, startsWith('真・'));
    final big = t.gainExp(1000000);
    expect(big.level, Tsukumo.maxLevel);
    expect(big.form, 2);
    expect(big.displayName, startsWith('極・'));
  });

  test('連れている仲間の効き目が、バトルの効き目に足される', () {
    var p = RpgProgress.initial;
    for (final look in [
      'sticky',
      'eraser',
      'pencil',
      'ruler',
      'crab',
      'bat',
      'owl'
    ]) {
      p = TsukumoBox.add(
          p, EnemyDef(id: look, name: look, maxHp: 1, attack: 1, look: look));
    }
    final b = TsukumoBox.bonus(p);
    final party = TsukumoBox.party(p);
    expect(party, hasLength(3));
    final changed = b.attackRate > 1 ||
        b.damageTakenRate < 1 ||
        b.extraSeconds > 0 ||
        b.chainBonus > 0 ||
        b.weaknessBonus > 0;
    expect(changed, isTrue);
    for (final t in party) {
      expect(t.effectText, isNotEmpty);
    }
  });

  test('保存して読みもどせる。2台の記録は、育っている方を残して合わせる', () {
    var p = TsukumoBox.add(RpgProgress.initial, _slime);
    final back = RpgProgress.fromMap(p.toMap());
    expect(back.tsukumo, p.tsukumo);
    expect(back.tsukumoParty, p.tsukumoParty);
    final (grown, _) = TsukumoBox.gainExp(p, 500);
    final merged = RecordMerge.progress(p, grown.copyWith(totalExp: 0));
    expect(TsukumoBox.all(merged).single.level,
        TsukumoBox.all(grown).single.level);
  });
}
