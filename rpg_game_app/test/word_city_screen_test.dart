import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/city/word_city_screens.dart';
import 'package:rpg_game_app/vocab/vocab_store.dart';

import 'harness.dart';

const _words = [
  ['firm', '[名] ①会社 [形] ②固い'],
  ['agree', '[自] ①賛成する ②意見が一致する'],
  ['oppose', '[他] ～に反対する'],
  ['advise', '[他] ～に忠告する'],
  ['union', '[名] ①労働組合 ②合併 ③連邦'],
  ['secretary', '[名] ①秘書 ②長官'],
  ['profit', '[名] 利益，利潤'],
  ['acute', '[形] ①深刻な ②鋭い ③急性の'],
  ['judge', '[他] ①～を判断する [名] ②裁判官'],
  ['futile', '[形] 無駄な'],
  ['account', '[名] ①説明 ②口座'],
  ['conscience', '[名] 良心'],
];

VocabBook _book(String id, String title) => VocabBook(
  id: id,
  title: title,
  kind: VocabBookKind.protectedImport,
  cards: [
    for (var r = 0; r < 2; r++)
      for (final (i, w) in _words.indexed)
        VocabCard(
          id: '${r * 100 + i + 1}',
          number: r * 100 + i + 1,
          term: r == 0 ? w[0] : '${w[0]}s',
          meaning: w[1],
          example: 'They ${r == 0 ? w[0] : '${w[0]}s'} it every day.',
          exampleJa: '例文',
        ),
  ],
);

Map<String, Object> _prefs({bool eevi = false}) => {
  'vocab_books': jsonEncode([
    _book('leap', 'LEAP').toJson(),
    if (eevi) _book('eevi', 'EEVI').toJson(),
  ]),
  'vocab_unlocked_books': ['leap', if (eevi) 'eevi'],
};

Future<void> _frames(WidgetTester t, [int n = 8]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapKey(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _frames(t);
}

void main() {
  testWidgets('LEAP を開いていないときは、単語帳を開くよう案内する', (t) async {
    await openScreen(
      t,
      const WordCityHomeScreen(),
      size: const Size(420, 1200),
    );
    expect(find.byKey(const ValueKey('city-need-leap')), findsOneWidget);
    expect(find.byKey(const ValueKey('city-free')), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('自由モード：建てる → 意味編で稼いで1日進む → 対戦 → 貿易', (t) async {
    final services = await openScreen(
      t,
      const WordCityHomeScreen(),
      prefs: _prefs(),
      size: const Size(420, 1400),
    );
    expect(find.byKey(const ValueKey('city-range')), findsOneWidget);
    expect(find.textContaining('LEAP 1〜112'), findsOneWidget);
    await _tapKey(t, 'city-free');
    expect(find.textContaining('自由モード'), findsOneWidget);
    // 住宅を建てる
    await _tapKey(t, 'city-cell-0');
    await _tapKey(t, 'city-build-house');
    await _frames(t, 10);
    expect(find.text('240'), findsOneWidget);
    final store = WordCityStore(services.personalBooks.prefs);
    expect(store.load('free')!.tiles[0]!.type, CityBuildingType.house);

    // 意味編：10問（最初の選択肢を選んで答える）。まちがえた語はもう一度出る
    await _tapKey(t, 'city-meaning');
    var asked = 0;
    while (find.byKey(const ValueKey('city-q-term')).evaluate().isNotEmpty) {
      asked++;
      expect(find.byKey(const ValueKey('city-q-term')), findsOneWidget);
      await _tapKey(t, 'city-opt-0');
      await _tapKey(t, 'city-q-go');
      expect(find.byKey(const ValueKey('city-q-result')), findsOneWidget);
      await _tapKey(t, 'city-q-go');
    }
    expect(asked, inInclusiveRange(WordCity.roundSize, WordCity.roundSize + 3));
    await _frames(t, 10);
    expect(find.byKey(const ValueKey('city-day-report')), findsOneWidget);
    await _tapKey(t, 'city-day-ok');
    var city = store.load('free')!;
    expect(city.day, 2);
    expect(city.coins, greaterThanOrEqualTo(240));
    // 答えは単語帳の学習記録にも残る（1回目の答えだけ）
    final memory = VocabStore.of(services.personalBooks).progress('leap');
    expect(
      memory.cards.values.where((c) => c.skills[VocabSkill.meaning] != null),
      hasLength(WordCity.roundSize),
    );

    // スペル編：例文の空欄に入力
    await _tapKey(t, 'city-spelling');
    expect(find.byKey(const ValueKey('city-sp-cloze')), findsOneWidget);
    // ぜんぶまちがえると、3語がもう一度出る
    var again = 0;
    for (var i = 0; i < WordCity.roundSize + 3; i++) {
      again += find.text('もう一度').evaluate().length;
      await t.enterText(find.byKey(const ValueKey('city-sp-input')), 'xx');
      await _tapKey(t, 'city-sp-go');
      expect(find.byKey(const ValueKey('city-sp-result')), findsOneWidget);
      await _tapKey(t, 'city-sp-go');
    }
    expect(again, 3);
    await _frames(t, 10);
    await _tapKey(t, 'city-day-ok');
    expect(store.load('free')!.day, 3);

    // 対戦
    await _tapKey(t, 'city-battle');
    await _tapKey(t, 'city-rival-minato');
    for (var i = 0; i < WordCity.roundSize; i++) {
      expect(find.byKey(const ValueKey('city-duel-term')), findsOneWidget);
      await _tapKey(t, 'city-duel-0');
    }
    await _frames(t, 10);
    expect(find.byKey(const ValueKey('city-day-report')), findsOneWidget);
    await _tapKey(t, 'city-day-ok');
    city = store.load('free')!;
    expect(city.day, 4);

    // 貿易：資材を1つ買う
    final before = city.materials;
    await _tapKey(t, 'city-trade');
    expect(find.byKey(const ValueKey('city-trade-deal')), findsOneWidget);
    await _tapKey(t, 'city-buy-1');
    expect(store.load('free')!.materials, before + 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('EEVI に切りかえると、街は単語帳ごとに別になる。シナリオはクリア条件が見える', (t) async {
    final services = await openScreen(
      t,
      const WordCityHomeScreen(),
      prefs: _prefs(eevi: true),
      size: const Size(420, 1400),
    );
    await _tapKey(t, 'city-book-eevi');
    expect(find.textContaining('EEVI 1〜112'), findsOneWidget);
    await _tapKey(t, 'city-scenario-s1');
    expect(find.byKey(const ValueKey('city-goal')), findsOneWidget);
    expect(find.textContaining('人口 300人'), findsOneWidget);
    final store = WordCityStore(services.personalBooks.prefs);
    expect(store.book, CityBook.eevi);
    expect(store.load('s1'), isNotNull);
    await store.setBook(CityBook.leap);
    expect(store.load('s1'), isNull);
    expect(t.takeException(), isNull);
  });

  testWidgets('意味編：正解の一部だけ選ぶと部分点、まちがいを選ぶと0点', (t) async {
    final cards = _book('leap', 'LEAP').cards;
    final union = cards[4];
    final ratings = <Rating>[];
    await openScreen(
      t,
      CityMeaningRound(
        quiz: CityQuiz(cards, random: Random(3)),
        words: [union, cards[0]],
        onAnswer: (_, r) => ratings.add(r),
      ),
      size: const Size(420, 1400),
    );
    // union（労働組合・合併・連邦）の1つだけ選ぶ
    await t.tap(find.text('労働組合'));
    await _frames(t, 3);
    await _tapKey(t, 'city-q-go');
    expect(find.textContaining('部分点 +7コイン'), findsOneWidget);
    expect(find.textContaining('あと2つ'), findsOneWidget);
    expect(ratings, [Rating.hard]);
    expect(find.text('+7'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('意味編：5問つづけて正解すると FEVER（コイン×1.5）、コインが飛ぶ', (t) async {
    final cards = _book('leap', 'LEAP').cards;
    // 意味が1つの語
    final one = [cards[2], cards[3], cards[6], cards[9], cards[11]];
    await openScreen(
      t,
      CityMeaningRound(
        quiz: CityQuiz(cards, random: Random(5)),
        words: one,
      ),
      size: const Size(420, 1400),
    );
    var feverShown = false;
    for (final c in one) {
      await t.tap(find.text(CityQuiz.senses(c).single).first);
      await _frames(t, 2);
      await _tapKey(t, 'city-q-go');
      expect(find.textContaining('正解！'), findsOneWidget);
      if (find.textContaining('FEVER!!').evaluate().isNotEmpty) {
        feverShown = true;
      }
      if (c != one.last) await _tapKey(t, 'city-q-go');
    }
    expect(feverShown, isTrue);
    expect(find.textContaining('FEVER コイン×1.5'), findsOneWidget);
    // 20 + 20 + 24 + 24 + 30
    expect(find.text('+118'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('ミッション：建物を建てると達成、ごほうびを受け取れる', (t) async {
    final services = await openScreen(
      t,
      const CityScreen(cityId: 'free'),
      prefs: _prefs(),
      size: const Size(420, 1600),
    );
    expect(find.byKey(const ValueKey('city-rank')), findsOneWidget);
    expect(find.byKey(const ValueKey('city-missions-badge')), findsNothing);
    await _tapKey(t, 'city-cell-0');
    await _tapKey(t, 'city-build-house');
    await _frames(t, 10);
    expect(find.textContaining('完成！'), findsOneWidget);
    expect(find.textContaining('ミッション達成！'), findsOneWidget);
    await _frames(t, 25);
    expect(find.byKey(const ValueKey('city-missions-badge')), findsOneWidget);
    final store = WordCityStore(services.personalBooks.prefs);
    final before = store.load('free')!.coins;
    await _tapKey(t, 'city-missions');
    await _tapKey(t, 'city-claim-build1');
    await _frames(t, 15);
    expect(find.text('MISSION CLEAR!'), findsOneWidget);
    await _tapKey(t, 'city-day-ok');
    final city = store.load('free')!;
    expect(city.coins, before + 50);
    expect(city.claimed, {'build1'});
    expect(t.takeException(), isNull);
  });

  testWidgets('すぐ置く：道路をつづけて置くとつながる。消す・向きを変える・土地を広げる', (t) async {
    final services = await openScreen(
      t,
      const CityScreen(cityId: 'free'),
      prefs: {
        ..._prefs(),
        'word_city_v1': jsonEncode({
          'free': (WordCity.free()..coins = 2000).toJson(),
        }),
      },
      size: const Size(420, 1800),
    );
    final store = WordCityStore(services.personalBooks.prefs);
    await _tapKey(t, 'city-brush-road');
    for (final cell in [0, 1, 2]) {
      await _tapKey(t, 'city-cell-$cell');
    }
    var city = store.load('free')!;
    expect(city.connections(1), 8 | 2);
    // 消す
    await _tapKey(t, 'city-brush-erase');
    await _tapKey(t, 'city-cell-2');
    expect(store.load('free')!.tiles.containsKey(2), isFalse);
    // 建物の向きを変える
    await _tapKey(t, 'city-brush-house');
    await _tapKey(t, 'city-cell-14');
    await _tapKey(t, 'city-brush-off');
    await _tapKey(t, 'city-cell-14');
    await _tapKey(t, 'city-flip');
    await _frames(t, 10);
    expect(store.load('free')!.tiles[14]!.flip, isTrue);
    // 土地を広げる
    await _tapKey(t, 'city-expand');
    await _frames(t, 10);
    expect(find.text('土地が広がった！'), findsOneWidget);
    await _tapKey(t, 'city-day-ok');
    city = store.load('free')!;
    expect(city.size, 8);
    expect(find.byKey(const ValueKey('city-cell-7')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('ブロック建築：置く・高さを変える・ひな形・保存で代金をはらう', (t) async {
    final services = await openScreen(
      t,
      const CityScreen(cityId: 'free'),
      prefs: _prefs(),
      size: const Size(420, 1800),
    );
    final store = WordCityStore(services.personalBooks.prefs);
    await _tapKey(t, 'city-cell-0');
    await _tapKey(t, 'city-build-custom');
    await _frames(t, 10);
    // ブロック建築の画面が開く
    expect(find.byKey(const ValueKey('block-layer')), findsOneWidget);
    await _tapKey(t, 'block-pick-brick');
    await _tapKey(t, 'block-cell-0-0');
    await _tapKey(t, 'block-cell-1-0');
    await _tapKey(t, 'block-up');
    expect(find.text('高さ 2 / 12'), findsOneWidget);
    await _tapKey(t, 'block-pick-gold');
    await _tapKey(t, 'block-cell-0-0');
    expect(find.text('ブロック 3 こ・人口+1'), findsOneWidget);
    await _tapKey(t, 'block-undo');
    expect(find.text('ブロック 2 こ・人口+0'), findsOneWidget);
    await _tapKey(t, 'block-template-house');
    expect(
      find.textContaining('ブロック ${CityBlocks.count(CityBlocks.house)} こ'),
      findsOneWidget,
    );
    await _tapKey(t, 'block-undo');
    await _tapKey(t, 'block-rotate');
    await _tapKey(t, 'block-save');
    await _frames(t, 10);
    final city = store.load('free')!;
    final tile = city.tiles[0]!;
    expect(tile.type, CityBuildingType.custom);
    expect(tile.blockCount, 2);
    // レンガ2つ（2コインずつ）
    expect(city.coins, 300 - 50 - 4);
    expect(find.textContaining('ブロック建築を保存！'), findsOneWidget);
    // もう一度開いて編集できる
    await _frames(t, 30);
    await _tapKey(t, 'city-cell-0');
    await _tapKey(t, 'city-edit-blocks');
    await _frames(t, 10);
    expect(find.byKey(const ValueKey('block-layer')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('シナリオで日数を使い切ると失敗（やりなおせる）', () {
    final c = WordCity.scenario(CityScenario.all.first);
    final rng = Random(1);
    for (var i = 0; i < 10; i++) {
      c.battle(RivalMayor.ryugu, 0, RivalMayor.ryugu.play(10, rng));
      c.endDay();
    }
    expect(c.failed, isTrue);
  });
}
