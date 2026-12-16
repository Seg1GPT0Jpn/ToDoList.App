import 'dart:convert';
import 'dart:math';

import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

VocabCard _card(int n, String term, String meaning,
        [List<VocabExample> xs = const []]) =>
    VocabCard(id: '$n', number: n, term: term, meaning: meaning, examples: xs);

final _cards = [
  _card(1, 'firm', '[名] ①会社 [形] ②固い ③引き締まった', const [
    VocabExample(
        sense: '会社',
        en: 'She works for a law firm in Tokyo.',
        ja: '彼女は東京の法律事務所で働いている。'),
    VocabExample(
        sense: '固い',
        en: 'He has a firm belief in hard work.',
        ja: '彼は努力に固い信念を持っている。'),
  ]),
  _card(2, 'agree', '[自] ①賛成する ②意見が一致する', const [
    VocabExample(
        sense: '賛成する', en: 'I agreed with her plan.', ja: '私は彼女の計画に賛成した。'),
  ]),
  _card(3, 'oppose', '[他] ～に反対する'),
  _card(4, 'advise', '[他] ～に忠告する'),
  _card(5, 'union', '[名] ①労働組合 ②合併 ③連邦'),
  _card(6, 'secretary', '[名] ①秘書 ②長官'),
  _card(7, 'psychiatry', '[名] 精神科，精神医学'),
];

void main() {
  test('建てる・レベルを上げる・とりこわすと、お金・資材・人口が変わる', () {
    final c = WordCity.free();
    expect(c.build(0, CityBuildingType.house), isNull);
    expect(c.coins, 240);
    expect(c.population, 40);
    expect(c.build(0, CityBuildingType.house), 'もう建物があります');
    expect(c.build(1, CityBuildingType.tower), contains('お金が足りません'));
    expect(c.upgrade(0), isNull); // 120
    expect(c.coins, 120);
    expect(c.population, 80);
    c.build(2, CityBuildingType.park); // 人口 +15%
    expect(c.population, 92);
    c.demolish(0); // (60+120)/2 = 90 もどる
    expect(c.coins, 30 + 90);
    expect(c.population, 0);
  });

  test('1日が終わると収入と資材が入り、学校があると問題の報酬がふえる', () {
    final c = WordCity.free()
      ..coins = 2000
      ..materials = 100;
    c.build(0, CityBuildingType.shop);
    c.build(1, CityBuildingType.factory);
    c.build(2, CityBuildingType.school);
    final before = c.coins;
    final r = c.endDay();
    expect(r.income, 25 + c.population ~/ 20);
    expect(r.produced, 6);
    expect(c.coins, before + r.income);
    expect(c.day, 2);
    expect(c.bonus, 10);
    expect(c.earn(WordCity.spellingReward, 3), (35 * 110 ~/ 100) * 3);
    expect(c.solved, 3);
    expect(
      c.earn(WordCity.meaningReward, 1, partial: 0.5),
      22 + (22 * 0.5).round(),
    );
  });

  test('対戦に勝つと賞金と有利な貿易。決まった回数で市場の値段にもどる', () {
    final c = WordCity.free()..coins = 1000;
    expect(c.buyPrice, WordCity.marketBuy);
    final r = c.battle(RivalMayor.kasumi, 8, 6);
    expect(r.win, isTrue);
    expect(c.coins, 1000 + RivalMayor.kasumi.prize);
    expect(c.buyPrice, RivalMayor.kasumi.buy);
    expect(c.sellPrice, RivalMayor.kasumi.sell);
    for (var i = 0; i < RivalMayor.kasumi.trades; i++) {
      expect(c.buy(1), isNull);
    }
    expect(c.deal, isNull);
    expect(c.buyPrice, WordCity.marketBuy);
    // 負けたら有利な貿易はなく、正解の分だけ少しもらえる
    final lose = c.battle(RivalMayor.ryugu, 5, 5);
    expect(lose.win, isFalse);
    expect(lose.prize, 10);
    expect(c.deal, isNull);
  });

  test('シナリオ：条件を満たすとクリア、日数を使い切ると失敗', () {
    final s = CityScenario.byId('s1')!;
    final c = WordCity.scenario(s)..coins = 10000;
    for (var i = 0; i < 3; i++) {
      c.build(i, CityBuildingType.house);
      c.upgrade(i);
    }
    expect(c.population, 240);
    expect(c.cleared, isFalse);
    // 建てたとき・レベルを上げたときに判定される（4×80＝320人）
    c.build(3, CityBuildingType.house);
    c.upgrade(3);
    expect(c.population, 320);
    expect(c.cleared, isTrue);
    expect(c.clearedDay, 1);

    final slow = WordCity.scenario(s);
    for (var i = 0; i < s.days; i++) {
      slow.endDay();
    }
    expect(slow.failed, isTrue);
    expect(WordCity.free().failed, isFalse);
  });

  test('保存して読みなおしても同じ', () {
    final c = WordCity.scenario(CityScenario.all[1])..coins = 999;
    c.build(5, CityBuildingType.factory);
    c.battle(RivalMayor.minato, 9, 1);
    final back = WordCity.fromJson(c.toJson())!;
    expect(back.toJson(), c.toJson());
    expect(back.tiles[5]!.type, CityBuildingType.factory);
    expect(back.deal!.rival, RivalMayor.minato);
  });

  test('意味編：例文の語義（なければ①②）を正解にして、あてはまるものをすべて選ぶ', () {
    expect(CityQuiz.senses(_cards[0]), ['会社', '固い']);
    expect(CityQuiz.senses(_cards[4]), ['労働組合', '合併', '連邦']);
    expect(CityQuiz.senses(_cards[6]), ['精神科，精神医学']);
    final quiz = CityQuiz(_cards, random: Random(1));
    final q = quiz.meaning(_cards[4]);
    expect(q.options.length, 6);
    expect(q.correct.length, 3);
    expect({for (final i in q.correct) q.options[i]}, {'労働組合', '合併', '連邦'});
    expect(q.check(q.correct), isTrue);
    expect(q.check({...q.correct}..remove(q.correct.first)), isFalse);
    // 部分点：正解の一部だけなら割合、まちがいを1つでも選んだら 0
    expect(q.score(q.correct), 1);
    expect(q.score({q.correct.first}), closeTo(1 / 3, 1e-9));
    final wrong = {
      for (var i = 0; i < q.options.length; i++)
        if (!q.correct.contains(i)) i,
    }.first;
    expect(q.score({...q.correct, wrong}), 0);
    expect(q.score({}), 0);
    expect(q.options.toSet().length, q.options.length);
  });

  test('スペル編：例文の空欄に入れる。見出しの形でも活用した形でも正解', () {
    final quiz = CityQuiz(_cards, random: Random(2));
    final q = quiz.spelling(_cards[1]);
    expect(q.cloze, contains('＿＿＿＿'));
    expect(q.meaning, '賛成する');
    expect(q.check('agreed'), isTrue);
    expect(q.check(' Agree '), isTrue);
    expect(q.check('agre'), isFalse);
    expect(q.hint, startsWith('a'));
    final plain = quiz.spelling(_cards[2]);
    expect(plain.cloze, isNull);
    expect(plain.check('oppose'), isTrue);
  });

  test('対戦の4択は正解が1つで、ライバルの正解数は正確さに合う', () {
    final quiz = CityQuiz(_cards, random: Random(3));
    final d = quiz.duel(_cards[0]);
    expect(d.choices.length, 4);
    expect(d.choices[d.answer], _cards[0].shortMeaning);
    final n = RivalMayor.ryugu.play(1000, Random(4));
    expect(n, inInclusiveRange(830, 930));
  });

  test('出題：忘れかけの語・まちがえた語を先に、新しい語は1回に4語まで', () {
    final now = DateTime(2026, 12, 20, 12);
    final cards = [
      for (var i = 1; i <= 30; i++)
        VocabCard(id: '$i', number: i, term: 'w$i', meaning: '[名] 意味$i'),
    ];
    final p = BookProgress();
    // 1〜3：復習の時期が来た語（1日前が期日）
    for (final id in ['1', '2', '3']) {
      p.record(
          cardId: id,
          skill: VocabSkill.meaning,
          rating: Rating.good,
          now: now.subtract(const Duration(days: 30)));
    }
    // 4：さっきまちがえた語
    p.record(
        cardId: '4', skill: VocabSkill.meaning, rating: Rating.again, now: now);
    // 5〜20：覚えていて、まだ期日の来ない語
    for (var i = 5; i <= 20; i++) {
      p.record(
          cardId: '$i',
          skill: VocabSkill.meaning,
          rating: Rating.easy,
          now: now);
    }
    final picked = CityQuiz(cards, random: Random(1))
        .pick(10, progress: p, now: now)
        .map((c) => c.id)
        .toSet();
    expect(picked, containsAll(['1', '2', '3', '4']));
    final fresh = picked.where((id) => int.parse(id) > 20).length;
    expect(fresh, 4);
    expect(picked.length, 10);

    // スペル編：意味を練習した語を、まだ何もしていない語より先に
    final sp = CityQuiz(cards, random: Random(2))
        .pick(10, progress: p, now: now, skill: VocabSkill.spelling, maxNew: 0)
        .map((c) => int.parse(c.id));
    expect(sp.every((n) => n <= 20), isTrue);
  });

  test('まちがえた語は少しあとでもう一度出す（出し直しの出し直しはしない・最後の問題は出さない）', () {
    final r = CityRound([for (var i = 0; i < 10; i++) i]);
    r.missed(0);
    expect(r.items.length, 11);
    expect(r.items[6], (0, true));
    r.missed(6); // 出し直しをまちがえても、もう出さない
    expect(r.items.length, 11);
    r.missed(10); // 最後
    expect(r.items.length, 11);
    r.missed(8); // 残りが少ないときは最後に
    expect(r.items.last, (7, true));
    r.missed(1);
    r.missed(2);
    expect(r.items.where((e) => e.$2).length, CityRound.maxRetries);
  });

  test('まちがいの選択肢は、品詞が同じなど まぎらわしい語から選ぶ', () {
    final cards = [
      VocabCard(id: '1', number: 1, term: 'increase', meaning: '[動] 増える，～を増やす'),
      VocabCard(id: '2', number: 2, term: 'decrease', meaning: '[動] 減る，～を減らす'),
      VocabCard(id: '3', number: 3, term: 'reduce', meaning: '[動] ～を減少させる'),
      VocabCard(id: '4', number: 4, term: 'expand', meaning: '[動] 拡大する'),
      VocabCard(id: '5', number: 5, term: 'grow', meaning: '[動] 成長する'),
      for (var i = 6; i <= 40; i++)
        VocabCard(id: '$i', number: 500 + i, term: 'n$i', meaning: '[名] 名詞$i'),
    ];
    final q = CityQuiz(cards, random: Random(3)).duel(cards[0]);
    final verbs = q.choices.where((c) => !c.startsWith('名詞')).length;
    expect(verbs, 4); // 正解＋まちがい3つとも動詞
  });

  test('コンボで倍率アップ（5コンボで FEVER）、1回目で全問正解なら PERFECT ボーナス', () {
    expect(WordCity.comboRate(1), 1.0);
    expect(WordCity.comboRate(3), 1.2);
    expect(WordCity.comboRate(5), 1.5);
    expect(WordCity.comboRate(9), 2.0);
    expect(WordCity.fever(4), isFalse);
    expect(WordCity.fever(5), isTrue);
    expect(WordCity.comboReward(20, 5), 30);
    final c = WordCity.free();
    final got = c.earn(WordCity.meaningReward, 10, combo: 50, best: 10);
    expect(got, 20 * 10 + 50 + WordCity.perfectBonus);
    expect(c.perfects, 1);
    expect(c.bestCombo, 10);
    c.earn(WordCity.meaningReward, 9, best: 4);
    expect(c.perfects, 1);
    expect(c.bestCombo, 10);
  });

  test('ミッション：達成したら1回だけ受け取れる。街の規模が上がる', () {
    final c = WordCity.free();
    final build1 = CityMission.all.firstWhere((m) => m.id == 'build1');
    expect(c.claimable, isEmpty);
    expect(c.claim(build1), isNotNull);
    expect(c.rank, '村');
    expect(c.nextRank, (300, '町'));
    c.build(0, CityBuildingType.house);
    expect(c.claimable.map((m) => m.id), contains('build1'));
    final before = c.coins;
    expect(c.claim(build1), isNull);
    expect(c.coins, before + build1.coins);
    expect(c.claim(build1), isNotNull);
    expect(c.claimable.map((m) => m.id), isNot(contains('build1')));
    // 保存してもどしても同じ
    final back = WordCity.fromJson(jsonDecode(jsonEncode(c.toJson())))!;
    expect(back.claimed, {'build1'});
    c.earn(WordCity.meaningReward, 10, best: 7);
    final back2 = WordCity.fromJson(jsonDecode(jsonEncode(c.toJson())))!;
    expect((back2.bestCombo, back2.perfects), (7, 1));
    // 人口で規模が上がる
    for (var i = 1; i < 20; i++) {
      c.coins = 99999;
      c.materials = 999;
      c.build(i, CityBuildingType.apartment);
    }
    expect(c.rankLevel, greaterThanOrEqualTo(1));
    expect(c.rank, WordCity.ranks[c.rankLevel].$2);
  });

  test('土地を広げる（6→8→10→12）。区画の番号は行×12＋列', () {
    final c = WordCity.free()..coins = 99999;
    c.materials = 999;
    expect(c.inside(5), isTrue);
    expect(c.inside(6), isFalse);
    expect(c.inside(12), isTrue);
    expect(c.build(6, CityBuildingType.house), '区画がありません');
    expect(c.expand(), isNull);
    expect(c.size, 8);
    expect(c.build(7, CityBuildingType.house), isNull);
    c.expand();
    c.expand();
    expect(c.size, 12);
    expect(c.expand(), isNotNull);
    expect(c.inside(143), isTrue);
  });

  test('前の形（6×6）で保存した街も読める', () {
    final old = {
      'id': 'free',
      'c': 100,
      't': {
        '7': ['house', 2],
        '35': ['park', 1],
      },
    };
    final c = WordCity.fromJson(old)!;
    expect(c.tiles[1 * 12 + 1]!.level, 2);
    expect(c.tiles[5 * 12 + 5]!.type, CityBuildingType.park);
    expect(c.size, 6);
  });

  test('道路・川はとなりとつながる。飾りは建物の数に入らない。向きを変えられる', () {
    final c = WordCity.free()..coins = 9999;
    for (final cell in [0, 1, 13, 12 * 2 + 1]) {
      c.build(cell, CityBuildingType.road);
    }
    // 区画1（列1・行0）：左（列0）と下（行1）の道路につながる
    expect(c.connections(1), 8 | 4);
    expect(c.connections(13), 1 | 4);
    expect(c.buildings, 0);
    c.build(2, CityBuildingType.house);
    expect(c.buildings, 1);
    c.flip(2);
    final back = WordCity.fromJson(jsonDecode(jsonEncode(c.toJson())))!;
    expect(back.tiles[2]!.flip, isTrue);
    expect(back.size, 6);
  });

  test('ブロック建築：ブロックの代金をはらう・へらすともどる。数で人口がふえる', () {
    final c = WordCity.free()..coins = 1000;
    expect(c.build(0, CityBuildingType.custom), isNull);
    expect(c.coins, 950);
    final house = CityBlocks.house;
    final cost = CityBlocks.cost(house);
    expect(c.saveBlocks(0, house), isNull);
    expect(c.coins, 950 - cost);
    final t = c.tiles[0]!;
    expect(t.blockCount, CityBlocks.count(house));
    expect(t.pop, min(CityBuildingType.customMaxPop, t.blockCount ~/ 3));
    expect(c.population, greaterThan(0));
    // 全部消すと代金がもどる
    expect(c.saveBlocks(0, CityBlocks.empty), isNull);
    expect(c.coins, 950);
    // お金が足りないと保存できない
    c.coins = 0;
    expect(c.saveBlocks(0, house), contains('お金が足りません'));
    // 保存してもどしても同じ・回すと4回でもとにもどる
    c.coins = 9999;
    c.saveBlocks(0, house);
    final back = WordCity.fromJson(jsonDecode(jsonEncode(c.toJson())))!;
    expect(back.tiles[0]!.blocks, house);
    var r = house;
    for (var i = 0; i < 4; i++) {
      r = CityBlocks.rotate(r);
    }
    expect(r, house);
    expect(CityBlocks.rotate(house), isNot(house));
    // とりこわすと、ブロックの代金は全部もどる
    final before = c.coins;
    c.demolish(0);
    expect(c.coins, before + 25 + cost);
  });
}
