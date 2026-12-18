import 'dart:convert';
import 'dart:math';

import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

const _leap = '''No\t単語\t意味
1\tagree\t[自] ①賛成する ②（主語の中で）意見が一致する
2\toppose\t[他] ～に反対する
3\tadvise\t[他] ～に忠告する
4\ttip\t[名] ①助言，ヒント ②チップ
5\tdiscuss\t[他] ①～について話し合う，議論する
1399\tafterward(s)\t[副] ①（文頭で）その後
1400\ton behalf of ～\t[熟] ①～を代表して''';

const _step = '''大学受験STEP
単語一覧
1
rise
■動詞：上がる；起きる；生じる　■名詞：上昇
›

2
raise
■動詞：～を上げる；～を育てる；(お金を)集める
›

3
lie
■動詞：横たわる、(無生物が)ある；嘘をつく　■名詞：嘘
›
''';

void main() {
  group('単語帳の読み取り', () {
    test('LEAP の形（番号・単語・意味のタブ区切り、見出し行つき）', () {
      final cards = VocabParser.parse(_leap);
      expect(cards.length, 7);
      expect(cards.first.term, 'agree');
      expect(cards.first.number, 1);
      expect(cards.first.id, '1');
      expect(cards.first.shortMeaning, '賛成する');
      expect(
          cards[5].acceptedSpellings, containsAll(['afterward', 'afterwards']));
      expect(cards[6].spellingMatches('on behalf of'), isTrue);
    });

    test('STEP の形（番号・単語・■意味が縦に並ぶ）', () {
      final cards = VocabParser.parse(_step);
      expect([for (final c in cards) c.term], ['rise', 'raise', 'lie']);
      expect(cards.first.number, 1);
      expect(cards.first.meaning, '[動] 上がる；起きる；生じる [名] 上昇');
      expect(cards.first.partOfSpeech, '動');
      expect(cards.first.shortMeaning, '上がる；起きる；生じる');
    });

    test('CSV（見出しつき・例文と発音つき）', () {
      final cards = VocabParser.parse(
        'term,meaning,pron,example,translation\n'
        'abandon,～を捨てる,/əˈbændən/,"The soldiers abandoned the town.",兵士たちは町を捨てた。\n',
      );
      expect(cards.single.pron, '/əˈbændən/');
      expect(cards.single.hasExample, isTrue);
      expect(VocabCard.clozeOf(cards.single.example, 'abandon'),
          'The soldiers ＿＿＿＿ the town.');
    });

    test('取り込み直すと、同じ単語は空いている項目だけ埋まる', () {
      final book = VocabBook(
        id: 'b',
        title: 'b',
        kind: VocabBookKind.custom,
        cards: VocabParser.parse(_leap),
      );
      final r = book.merge([
        const VocabCard(
            id: 'x', term: 'agree', meaning: '別', example: 'I agree.'),
        const VocabCard(id: '1', term: 'brand', meaning: '新しい'),
      ]);
      expect(r.added, 1);
      expect(r.updated, 1);
      expect(book.card('1')!.meaning, startsWith('[自]'));
      expect(book.card('1')!.example, 'I agree.');
      expect(book.cards.last.id, '1_', reason: 'ID がかぶらない');
    });
  });

  group('FSRS', () {
    const f = Fsrs();
    final t0 = DateTime(2026, 4, 1, 9);

    test('評価が良いほど次の間隔は長く、「忘れた」は10分後にもう一度', () {
      final p = f.preview(null, t0);
      expect(p[Rating.again], Fsrs.relearnDelay);
      expect(p[Rating.hard]! < p[Rating.good]!, isTrue);
      expect(p[Rating.good]! < p[Rating.easy]!, isTrue);
    });

    test('思い出すたびに安定度が伸び、忘れると縮む', () {
      var s = f.first(Rating.good, t0);
      final intervals = <int>[];
      var t = t0;
      for (var i = 0; i < 3; i++) {
        t = s.due;
        s = f.review(s, Rating.good, t);
        intervals.add(s.due.difference(t).inDays);
      }
      for (var i = 1; i < intervals.length; i++) {
        expect(intervals[i], greaterThan(intervals[i - 1]));
      }
      final lapse = f.review(s, Rating.again, s.due);
      expect(lapse.stability, lessThan(s.stability));
      expect(lapse.lapses, 1);
      expect(lapse.streak, 0);
      // 保存して読み直しても同じ
      final back = MemoryState.fromJson(lapse.toJson());
      expect(back.due, lapse.due);
      expect(back.lapses, 1);
    });

    test('時間がたつほど思い出せる確率は下がる（安定度の日数で90%）', () {
      expect(Fsrs.retrievability(0, 10), closeTo(1, 1e-9));
      expect(Fsrs.retrievability(10, 10), closeTo(0.9, 1e-3));
      expect(Fsrs.retrievability(30, 10), lessThan(0.9));
    });
  });

  group('テスト範囲', () {
    test('LEAP の後期中間 特別強化は 1101〜2100 番だけ', () {
      final book = VocabBook(
        id: 'leap',
        title: 'LEAP',
        kind: VocabBookKind.protectedImport,
        cards: [
          for (final n in [1, 1100, 1101, 1500, 2100, 2101])
            VocabCard(id: '$n', number: n, term: 'w$n', meaning: '意味'),
        ],
      );
      final ranges = VocabCourse.testRangesFor(book);
      expect(ranges.single.$1, '後期中間 特別強化（1101〜2100）');
      expect(ranges.single.$2.map((c) => c.number), [1101, 1500, 2100]);
      expect(
          VocabCourse.testRangesFor(VocabBook(
              id: 'eevi',
              title: 'EEVI',
              kind: VocabBookKind.protectedImport,
              cards: book.cards)),
          isEmpty);
    });
  });

  group('短い意味', () {
    String short(String m) =>
        VocabCard(id: '1', term: 'x', meaning: m).shortMeaning;

    test('使い方の注記 [接続詞で] では切らず、訳のない「（as）」だけにならない', () {
      expect(short('（as）［接続詞で］もし～ならば'), '（as）［接続詞で］もし～ならば');
      expect(short('[前] （as）[接続詞で] もし～ならば'), '（as）[接続詞で] もし～ならば');
      expect(short('[名] [the ～] 大衆 [形] 公の'), '[the ～] 大衆');
    });

    test('これまでどおり、2つ目の品詞・語義の前で切る', () {
      expect(short('[動] ①～と主張する ②～を要求する [名] ③主張'), '～と主張する');
      expect(short('［形］静かな［名］静けさ'), '静かな');
      expect(short('[動] 上がる；起きる [名] 上昇'), '上がる；起きる');
    });
  });

  group('クラウドの記録とまぜる', () {
    test('単語ごと・日ごとに、たくさん答えたほうが残る', () {
      final now = DateTime(2026, 10, 12, 9);
      final phone = BookProgress()
        ..record(
            cardId: '1',
            skill: VocabSkill.meaning,
            rating: Rating.good,
            now: now)
        ..record(
            cardId: '1',
            skill: VocabSkill.meaning,
            rating: Rating.good,
            now: now)
        ..record(
            cardId: '2',
            skill: VocabSkill.meaning,
            rating: Rating.again,
            now: now);
      final cloud = BookProgress.fromJson(phone.toJson())
        ..record(
            cardId: '2',
            skill: VocabSkill.meaning,
            rating: Rating.good,
            now: now)
        ..record(
            cardId: '3',
            skill: VocabSkill.recall,
            rating: Rating.good,
            now: now);
      final reinstalled = BookProgress()
        ..record(
            cardId: '1',
            skill: VocabSkill.meaning,
            rating: Rating.good,
            now: now);

      reinstalled.merge(cloud);
      expect(reinstalled.cards.keys, containsAll(['1', '2', '3']));
      expect(reinstalled.cards['1']!.totalAnswers, 2);
      expect(reinstalled.cards['2']!.totalAnswers, 2);
      expect(reinstalled.days[BookProgress.dayKey(now)]!.answered, 5);
    });
  });

  group('熟練度と今日の学習', () {
    final t0 = DateTime(2026, 4, 1, 9);
    VocabBook book() => VocabBook(
          id: 'b',
          title: 'b',
          kind: VocabBookKind.custom,
          cards: [
            ...VocabParser.parse(_leap),
            const VocabCard(id: 'a1', term: 'acquire', meaning: '[他] 身につける'),
            const VocabCard(id: 'a2', term: 'require', meaning: '[他] 必要とする'),
            const VocabCard(id: 'e1', term: 'affect', meaning: '[他] 影響する'),
            const VocabCard(id: 'e2', term: 'effect', meaning: '[名] 効果'),
          ],
        );

    test('1回正解しただけでは習得にならない。力ごとに別々に測る', () {
      final p = BookProgress();
      for (var i = 0; i < 3; i++) {
        p.record(
            cardId: '1',
            skill: VocabSkill.meaning,
            rating: Rating.good,
            now: t0.add(Duration(days: i * 10)));
      }
      final c = p.cards['1']!;
      expect(c.mastered(VocabSkill.meaning), isTrue);
      expect(c.mastered(VocabSkill.spelling), isFalse);
      final now = t0.add(const Duration(days: 20));
      expect(c.mastery(VocabSkill.meaning, now), greaterThan(60));
      expect(c.mastery(VocabSkill.spelling, now), 0);
      expect(c.status(now), isNot(CardStatus.stable), reason: '日→英がまだ');
    });

    test('間違えた理由に合わせて、その力をすぐまた出す', () {
      final p = BookProgress();
      p.record(
          cardId: '1', skill: VocabSkill.meaning, rating: Rating.good, now: t0);
      p.record(
          cardId: '1',
          skill: VocabSkill.spelling,
          rating: Rating.good,
          now: t0);
      final later = t0.add(const Duration(days: 1));
      p.record(
        cardId: '1',
        skill: VocabSkill.meaning,
        rating: Rating.again,
        now: later,
        reason: MistakeReason.spelling,
      );
      final c = p.cards['1']!;
      expect(c.mistakes[MistakeReason.spelling], 1);
      expect(
          c.skills[VocabSkill.spelling]!.due
              .isAfter(later.add(const Duration(hours: 1))),
          isFalse);
      expect(c.status(later), CardStatus.weak);
    });

    test('今日の学習：忘れかけた順に復習、混同は比較問題、最後に新しい単語', () {
      final b = book();
      final p = BookProgress(newPerDay: 3);
      p.record(
          cardId: '1', skill: VocabSkill.meaning, rating: Rating.good, now: t0);
      p.record(
          cardId: 'a1',
          skill: VocabSkill.meaning,
          rating: Rating.good,
          now: t0);
      p.record(
        cardId: 'a1',
        skill: VocabSkill.meaning,
        rating: Rating.again,
        now: t0,
        reason: MistakeReason.confused,
        confusedWith: 'require',
      );
      final now = t0.add(const Duration(days: 30));
      final tasks = VocabPlanner.today(b, p, now, listening: false);
      expect(tasks.first.mode, VocabMode.choiceMeaning);
      expect(tasks.any((t) => t.cardId == 'a1' && t.mode == VocabMode.compare),
          isTrue);
      final news = tasks.where((t) => t.isNew).toList();
      expect(news.length, 3);
      expect(tasks.last.isNew, isTrue);
      // 意味を覚えた単語は、日→英も練習に入る
      expect(
          tasks.any((t) => t.cardId == '1' && t.mode == VocabMode.choiceTerm),
          isTrue);
    });

    test('似た単語を見つける', () {
      final b = book();
      expect(Confusables.similar('affect', 'effect'), isTrue);
      expect(Confusables.similar('acquire', 'require'), isTrue);
      expect(Confusables.similar('agree', 'oppose'), isFalse);
      expect(Confusables.of(b, b.card('a1')!).map((c) => c.term),
          contains('require'));
      final choices = VocabChoices.build(b, b.card('e1')!, VocabMode.compare);
      expect(choices, containsAll(['affect', 'effect']));
      expect(choices.length, 4);
    });

    test('学習記録は保存して読み直せる。連続日数も数える', () {
      final p = BookProgress(newPerDay: 7);
      for (var d = 0; d < 3; d++) {
        p.record(
          cardId: '1',
          skill: VocabSkill.meaning,
          rating: Rating.good,
          now: t0.add(Duration(days: d)),
          spent: const Duration(seconds: 5),
        );
      }
      final back = BookProgress.fromJson(p.toJson());
      expect(back.newPerDay, 7);
      expect(back.cards['1']!.answers[VocabSkill.meaning], (3, 3));
      expect(back.streak(t0.add(const Duration(days: 2))), 3);
      expect(back.today(t0).seconds, 5);
    });

    test('形式を選んだ練習は、問題数を選べて全部一気にもできる', () {
      final cards = [
        for (var i = 1; i <= 120; i++)
          VocabCard(id: '$i', number: i, term: 'w$i', meaning: 'm$i'),
      ];
      expect(VocabPlanner.drill(cards, VocabMode.spelling).length, 20);
      expect(
          VocabPlanner.drill(cards, VocabMode.spelling, count: 50).length, 50);
      final all = VocabPlanner.drill(
        cards,
        VocabMode.flashcard,
        count: null,
        shuffle: false,
      );
      expect(all.length, 120);
      expect(all.first.cardId, '1');
      expect(all.last.cardId, '120');
    });

    test('週ごとのコース', () {
      final b = VocabBook(
        id: 'b',
        title: 'b',
        kind: VocabBookKind.custom,
        cards: [
          for (var i = 1; i <= 250; i++)
            VocabCard(id: '$i', number: i, term: 'w$i', meaning: 'm$i')
        ],
      );
      final w = VocabCourse.weeks(b);
      expect(w.length, 3);
      expect(w.first.$1, 'Week 1（1〜100）');
      expect(w.last.$2.length, 50);
    });

    test('名前とパスワードで開く暗号化した単語帳', () {
      final cards = VocabParser.parse(_leap);
      final data = VocabVault.seal('TEST', cards, 'pass-1', random: Random(1));
      expect(String.fromCharCodes(data).contains('agree'), isFalse,
          reason: '中身は平文で入っていない');
      final opened = VocabVault.open(data, 'pass-1')!;
      expect(opened.title, 'TEST');
      expect(opened.cards.length, cards.length);
      expect(opened.cards.first.term, 'agree');
      expect(VocabVault.open(data, 'pass-2'), isNull);
      expect(VocabVault.fileName(' test '), VocabVault.fileName('TEST'));
      expect(VocabVault.fileName('TEST'), isNot(VocabVault.fileName('LEAP')));
    });
  });

  test('語義ごとの例文を保存・復元できる（古い形の単語帳も読める）', () {
    const c = VocabCard(
      id: '1',
      term: 'agree',
      meaning: '[自] ①賛成する ②意見が一致する',
      example: 'I agree with you.',
      exampleJa: 'あなたに賛成です。',
      examples: [
        VocabExample(sense: '賛成する', en: 'I agree with you.', ja: 'あなたに賛成です。'),
        VocabExample(sense: '意見が一致する', en: 'They agreed on the plan.'),
      ],
    );
    final back = VocabCard.fromJson(c.toJson());
    expect(back.examples.map((x) => x.sense), ['賛成する', '意見が一致する']);
    expect(back.otherExamples.single.en, 'They agreed on the plan.');
    expect(back.copyWith(note: 'メモ').examples, hasLength(2));
    expect(
        VocabCard.fromJson({'id': '2', 't': 'x', 'm': 'y'}).examples, isEmpty);
  });

  test('番号で範囲を選ぶ（逆に入れてもよい・番号がなければ上から数える）', () {
    final b = VocabBook(
      id: 'b',
      title: 'b',
      kind: VocabBookKind.custom,
      cards: [
        for (var i = 10; i <= 15; i++)
          VocabCard(id: '$i', number: i, term: 'w$i', meaning: 'm'),
      ],
    );
    expect(b.numberSpan, (10, 15));
    expect(b.inRange(12, 13).map((c) => c.id), ['12', '13']);
    expect(b.inRange(13, 12).map((c) => c.id), ['12', '13']);
    expect(b.view(b.inRange(14, 99)).cards, hasLength(2));
    final plain = VocabBook(
      id: 'p',
      title: 'p',
      kind: VocabBookKind.custom,
      cards: [
        for (final w in ['a', 'b', 'c'])
          VocabCard(id: w, term: w, meaning: 'm'),
      ],
    );
    expect(plain.numberSpan, (1, 3));
    expect(plain.inRange(2, 3).map((c) => c.id), ['b', 'c']);
  });

  test('まちがえた単語の出し直しは間をあけ、残りが少ないときは出さない', () {
    expect(VocabTask.retrySlot(10, 0), 6);
    expect(VocabTask.retrySlot(5, 0), 5);
    expect(VocabTask.retrySlot(5, 2), null);
    expect(VocabTask.retrySlot(1, 0), null);
  });

  test('はじめての単語の「わからない」は、まちがいに数えない', () {
    final p = BookProgress();
    final now = DateTime(2026, 10, 26, 9);
    p.record(
      cardId: 'a',
      skill: VocabSkill.meaning,
      rating: Rating.again,
      now: now,
      isNew: true,
      countMistake: false,
    );
    expect(p.cards['a']!.mistakes, isEmpty);
    expect(p.cards['a']!.skills[VocabSkill.meaning], isNotNull);
  });

  test('学習履歴：日ごとに、はじめて覚えた・復習した・まちがえた単語がわかる', () {
    final book = VocabBook(
      id: 'b',
      title: 'b',
      kind: VocabBookKind.custom,
      cards: [
        for (var i = 1; i <= 20; i++)
          VocabCard(id: '$i', number: 100 + i, term: 'w$i', meaning: 'm$i'),
      ],
    );
    final p = BookProgress();
    final d1 = DateTime(2026, 12, 15, 20);
    final d2 = DateTime(2026, 12, 16, 21, 30);
    for (var i = 1; i <= 10; i++) {
      p.record(
        cardId: '$i',
        skill: VocabSkill.meaning,
        rating: Rating.good,
        now: d1,
        isNew: true,
      );
    }
    for (var i = 11; i <= 13; i++) {
      p.record(
        cardId: '$i',
        skill: VocabSkill.meaning,
        rating: Rating.good,
        now: d2,
        isNew: true,
      );
    }
    p.record(
      cardId: '2',
      skill: VocabSkill.meaning,
      rating: Rating.again,
      now: d2,
    );
    p.record(
        cardId: '3', skill: VocabSkill.meaning, rating: Rating.good, now: d2);
    final h = p.history(book);
    expect(
        h.map((d) => d.date), [DateTime(2026, 12, 16), DateTime(2026, 12, 15)]);
    expect(VocabHistoryDay.ranges(h[0].learned), '111〜113');
    expect(VocabHistoryDay.ranges(h[1].learned), '101〜110');
    expect(h[0].reviewed.map((c) => c.id), ['2', '3']);
    expect(h[0].missed.map((c) => c.id), ['2']);
    expect(VocabHistoryDay.ranges(h[0].done), '102〜103・111〜113');
    expect(h[0].stat!.last, d2);
    expect(p.learnedUpTo(book), 113);
    // 保存してもどしても同じ
    final back = BookProgress.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>,
    );
    expect(back.history(book)[0].missed.map((c) => c.id), ['2']);
    // 前の記録（日ごとの単語がない）でも、はじめて覚えた単語はわかる
    back.days.values.first.words.clear();
    expect(VocabHistoryDay.ranges(back.history(book)[1].learned), '101〜110');
    expect(
      VocabHistoryDay.ranges(
          [book.cards[0], book.cards[2], book.cards[3], book.cards[9]]),
      '101・103〜104・110',
    );
    expect(
      VocabHistoryDay.ranges([
        for (var i = 0; i < 20; i += 2) book.cards[i],
      ]),
      '101〜119 の中から',
    );
  });
}
