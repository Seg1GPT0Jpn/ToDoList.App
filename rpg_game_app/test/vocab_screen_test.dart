import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/app/services.dart';
import 'package:rpg_game_app/vocab/speech.dart';
import 'package:rpg_game_app/vocab/vocab_home.dart';
import 'package:rpg_game_app/vocab/vocab_book_screen.dart';
import 'package:rpg_game_app/vocab/vocab_session_screen.dart';
import 'package:rpg_game_app/vocab/vocab_store.dart';

import 'harness.dart';

const _words = '''1\tagree\t[自] ①賛成する
2\toppose\t[他] ～に反対する
3\tadvise\t[他] ～に忠告する
4\ttip\t[名] ①助言，ヒント
5\tdiscuss\t[他] ～について話し合う''';

Widget _home() => Builder(
  builder: (c) =>
      Scaffold(body: VocabHome(books: RpgServices.of(c).personalBooks)),
);

void main() {
  setUp(() => speaker = SilentSpeaker());

  testWidgets('名前とパスワードを入れると、取り込まずに単語帳が使える', (tester) async {
    final sealed = VocabVault.seal('TEST', VocabParser.parse(_words), 'pw-123');
    VocabStore.assetLoader = (file) async =>
        file == VocabVault.fileName('TEST') ? sealed : null;
    addTearDown(() => VocabStore.assetLoader = (_) async => null);
    await openScreen(tester, _home());
    expect(find.text('TEST'), findsNothing);

    Future<void> tryOpen(String name, String pw) async {
      await tester.enterText(
        find.byKey(const ValueKey('vocab-book-name')),
        name,
      );
      await tester.enterText(find.byKey(const ValueKey('vocab-password')), pw);
      await tester.tap(find.text('追加する'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump();
    }

    await tryOpen('TEST', 'wrong');
    expect(find.text('名前かパスワードがちがいます'), findsOneWidget);
    await tryOpen('NOPE', 'pw-123');
    expect(find.text('名前かパスワードがちがいます'), findsOneWidget);

    await tryOpen('test', 'pw-123');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('TEST'), findsOneWidget);
    expect(find.textContaining('5語　'), findsOneWidget);
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    expect(store.book('test')!.cards.first.term, 'agree');

    // 隠しても、もう一度開けば学習記録は残る
    await store.lock();
    expect(store.visibleBooks.any((b) => b.id == 'test'), isFalse);
  });

  testWidgets('練習：新しい単語をめくって評価、4択、スペル（間違えた理由を記録）', (tester) async {
    await openScreen(tester, const SizedBox());
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabSessionScreen(
          store: store,
          book: book,
          title: '練習',
          random: Random(1),
          tasks: const [
            VocabTask('1', VocabMode.flashcard, isNew: true),
            VocabTask('2', VocabMode.choiceMeaning),
            VocabTask('3', VocabMode.spelling),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. フラッシュカード
    expect(find.text('agree'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rate-good')));
    await tester.pumpAndSettle();
    final p = store.progress(book.id);
    expect(p.cards['1']!.skills[VocabSkill.meaning]!.reps, 1);
    expect(p.newToday(DateTime.now()), 1);

    // 2. 4択 英→日
    expect(find.text('oppose'), findsOneWidget);
    await tester.tap(find.text('～に反対する'));
    await tester.pump();
    expect(find.text('○ 正解'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('vocab-next')));
    await tester.pumpAndSettle();

    // 3. スペルをまちがえる → 理由を選ぶ
    await tester.enterText(find.byKey(const ValueKey('vocab-input')), 'advice');
    await tester.tap(find.text('答える'));
    await tester.pump();
    expect(find.text('× 正解は「advise」'), findsOneWidget);
    expect(find.text('なぜ間違えましたか？'), findsOneWidget);
    await tester.ensureVisible(find.text('似た単語と混同した'));
    await tester.tap(find.text('似た単語と混同した'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('vocab-next')));
    await tester.tap(find.byKey(const ValueKey('vocab-next')));
    await tester.pumpAndSettle();
    expect(p.cards['3']!.mistakes[MistakeReason.confused], 1);

    // 最後の単語は、すぐ出し直さず時間をおいてたしかめる
    expect(find.text('おつかれさま！'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('vocab-later')),
      200,
    );
    expect(find.textContaining('advise'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('途中で終わりにできる：答えた分は保存され、結果が出る', (tester) async {
    await openScreen(tester, const SizedBox());
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabSessionScreen(
          store: store,
          book: book,
          title: '練習',
          random: Random(1),
          tasks: [
            for (final id in ['1', '2', '3', '4', '5'])
              VocabTask(id, VocabMode.flashcard, isNew: true),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 1問だけ答える
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rate-good')));
    await tester.pumpAndSettle();
    // 「ここで終わる」→「つづける」なら、そのまま
    await tester.tap(find.byKey(const ValueKey('vocab-finish-early')));
    await tester.pumpAndSettle();
    expect(find.textContaining('答えた1問は保存されています'), findsOneWidget);
    await tester.tap(find.text('つづける'));
    await tester.pumpAndSettle();
    expect(find.text('2 / 5'), findsOneWidget);
    // 終わりにする
    await tester.tap(find.byKey(const ValueKey('vocab-finish-early')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-finish-ok')));
    await tester.pumpAndSettle();
    expect(find.text('おつかれさま！'), findsOneWidget);
    expect(find.textContaining('1問　正答率 100%'), findsOneWidget);
    expect(find.textContaining('残りの4問は、次の練習で出ます'), findsOneWidget);
    expect(find.byKey(const ValueKey('vocab-finish-early')), findsNothing);
    final p = store.progress(book.id);
    expect(p.cards.keys, ['1']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('前回の途中から再開できる（単語帳の画面に「前回の続き」が出る）', (tester) async {
    await openScreen(tester, const SizedBox(), size: const Size(420, 1400));
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabBookScreen(store: store, book: book),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vocab-resume')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('vocab-today')));
    await tester.pumpAndSettle();
    final total = int.parse(
      RegExp(r'1 / (\d+)')
          .firstMatch((tester.widget<Text>(find.textContaining('1 / ')).data)!)!
          .group(1)!,
    );
    // 1問答えて、ここで終わる
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rate-good')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-finish-early')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-finish-ok')));
    await tester.pumpAndSettle();
    expect(find.textContaining('「続きから」で再開できます'), findsOneWidget);
    expect(store.paused(book.id)!.tasks, hasLength(total - 1));
    // 単語帳の画面にもどると「前回の続き」
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('「今日の最適学習」の残り ${total - 1}問'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('vocab-resume-go-${book.id}')));
    await tester.pumpAndSettle();
    expect(find.text('1 / ${total - 1}'), findsOneWidget);
    // 途中で戻るボタンで閉じても、残りを覚えている
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rate-good')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.paused(book.id)!.tasks, hasLength(total - 2));
    // 「やめる」で消せる
    await tester.tap(find.byKey(ValueKey('vocab-resume-drop-${book.id}')));
    await tester.pumpAndSettle();
    expect(store.paused(book.id), isNull);
    expect(find.byKey(const ValueKey('vocab-resume')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('前回の練習でまちがえた単語を、あとから復習できる', (tester) async {
    await openScreen(tester, const SizedBox(), size: const Size(420, 1400));
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabBookScreen(store: store, book: book),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('vocab-missed-go-${book.id}')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('vocab-today')));
    await tester.pumpAndSettle();
    // 1問まちがえて、ここで終わる
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rate-again')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-finish-early')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-finish-ok')));
    await tester.pumpAndSettle();
    expect(store.lastMissed(book.id), hasLength(1));
    final missedId = store.lastMissed(book.id)!.single.cardId;
    await tester.pageBack();
    await tester.pumpAndSettle();
    // 単語帳の画面に「前回まちがえた単語」が出て、その単語だけを復習できる
    expect(find.text('前回まちがえた単語'), findsOneWidget);
    expect(find.textContaining(book.card(missedId)!.term), findsWidgets);
    await tester.tap(find.byKey(ValueKey('vocab-missed-go-${book.id}')));
    await tester.pumpAndSettle();
    expect(find.text('前回まちがえた単語'), findsOneWidget);
    expect(find.textContaining('1 / '), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // 1問も答えずに戻ったときは、そのまま残る。「消す」で消せる
    expect(store.lastMissed(book.id), hasLength(1));
    await tester.tap(find.byKey(ValueKey('vocab-missed-drop-${book.id}')));
    await tester.pumpAndSettle();
    expect(store.lastMissed(book.id), isNull);
    expect(find.byKey(ValueKey('vocab-missed-go-${book.id}')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('単語帳のはじめの画面からの練習も、途中から再開できる', (tester) async {
    await openScreen(tester, _home(), size: const Size(420, 1400));
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    await store.saveBooks();
    // 画面を作りなおす
    await tester.pumpWidget(const SizedBox());
    await openScreen(
      tester,
      _home(),
      size: const Size(420, 1400),
      keepPrefs: true,
    );
    expect(find.byKey(const ValueKey('vocab-resume')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('vocab-home-today')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('rate-good')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-finish-early')));
    await tester.pumpAndSettle();
    expect(find.textContaining('「続きから」で、ここから再開できます'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('vocab-finish-ok')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('vocab-resume')), findsOneWidget);
    final left = store.paused(book.id)!.tasks.length;
    expect(find.text('「自作 今日の最適学習」の残り $left問'), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('vocab-resume-go-${book.id}')));
    await tester.pumpAndSettle();
    expect(find.text('1 / $left'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('分析の下に学習履歴：昨日どの範囲をやったかがわかる', (tester) async {
    await openScreen(tester, const SizedBox(), size: const Size(420, 2400));
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final p = store.progress(book.id);
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 21, 5);
    for (final id in ['1', '2', '3']) {
      p.record(
        cardId: id,
        skill: VocabSkill.meaning,
        rating: Rating.good,
        now: yesterday,
        isNew: true,
      );
    }
    p.record(
      cardId: '1',
      skill: VocabSkill.meaning,
      rating: Rating.again,
      now: now,
    );
    p.record(
      cardId: '4',
      skill: VocabSkill.meaning,
      rating: Rating.good,
      now: now,
      isNew: true,
    );
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabBookScreen(store: store, book: book),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('vocab-history')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    // 前回（今日）やった範囲：復習した1と、新しく覚えた4
    expect(find.text('前回やった範囲：No.1・4'), findsOneWidget);
    expect(find.textContaining('昨日'), findsWidgets);
    expect(find.text('やった範囲 3語：No.1〜3'), findsOneWidget);
    expect(find.text('新しく 3語'), findsOneWidget);
    expect(find.text('最後に答えた時刻 21:05'), findsOneWidget);
    expect(find.text('やった範囲 2語：No.1・4'), findsOneWidget);
    expect(find.text('新しく 1語・復習 1語'), findsOneWidget);
    expect(find.text('まちがえた 1語：agree'), findsOneWidget);
    // タップすると単語の一覧
    final key = ValueKey('vocab-day-${BookProgress.dayKey(yesterday)}');
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
    expect(find.textContaining('No.2　oppose'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('フラッシュカード：わからない→少しあとに選択肢なしで出し直し、正解でも覚えた扱いにしない', (tester) async {
    await openScreen(tester, const SizedBox());
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabSessionScreen(
          store: store,
          book: book,
          title: '練習',
          random: Random(1),
          tasks: [
            for (final id in ['1', '2', '3', '4', '5'])
              VocabTask(id, VocabMode.flashcard, isNew: true),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    // めくる前に「わからない」と言える（はじめての単語ならまちがいに数えない）
    expect(find.text('agree'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('flash-guess')), '反対');
    await tester.tap(find.byKey(const ValueKey('flash-unknown')));
    await tester.pump();
    expect(find.byKey(const ValueKey('rate-good')), findsNothing);
    expect(find.text('あなたの答え: 反対'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('flash-learned')));
    await tester.tap(find.byKey(const ValueKey('flash-learned')));
    await tester.pumpAndSettle();
    final p = store.progress(book.id);
    expect(p.cards['1']!.mistakes, isEmpty);

    // すぐ次には出さない
    for (final w in ['oppose', 'advise', 'tip', 'discuss']) {
      expect(find.text(w), findsOneWidget);
      expect(find.byKey(const ValueKey('flash-relearn')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('flash-reveal')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('rate-good')));
      await tester.tap(find.byKey(const ValueKey('rate-good')));
      await tester.pumpAndSettle();
    }

    // 間をあけて、同じフラッシュカードで出し直す
    expect(find.text('agree'), findsOneWidget);
    expect(find.byKey(const ValueKey('flash-relearn')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('flash-reveal')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('rate-easy')));
    await tester.tap(find.byKey(const ValueKey('rate-easy')));
    await tester.pumpAndSettle();
    expect(find.text('おつかれさま！'), findsOneWidget);
    // 「迷わず言えた」でも、すぐ後の正解は「あいまい」として記録（早めにまた出る）
    final s = p.cards['1']!.skills[VocabSkill.meaning]!;
    expect(s.due.difference(DateTime.now()).inDays, lessThan(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('音が出せないときは、リスニングを記録せずにとばせる', (tester) async {
    await openScreen(tester, const SizedBox());
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabSessionScreen(
          store: store,
          book: book,
          title: '練習',
          random: Random(1),
          tasks: const [
            VocabTask('1', VocabMode.listening),
            VocabTask('2', VocabMode.listening),
            VocabTask('3', VocabMode.listening),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('vocab-skip-listening')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('vocab-skip-all-listening')));
    await tester.pumpAndSettle();
    expect(find.text('おつかれさま！'), findsOneWidget);
    expect(find.textContaining('リスニング 3 問をとばしました'), findsOneWidget);
    // とばした問題は記録しない
    expect(store.progress(book.id).cards, isEmpty);
  });

  testWidgets('単語帳の画面：学習・単語・分析のタブが開ける', (tester) async {
    await openScreen(tester, _home());
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('英検2級');
    book.merge(VocabParser.parse(_words));
    store
        .progress(book.id)
        .record(
          cardId: '1',
          skill: VocabSkill.meaning,
          rating: Rating.again,
          now: DateTime.now(),
          reason: MistakeReason.meaning,
        );
    await store.saveBooks();
    await store.saveProgress(book.id);
    await tester.pumpWidget(Container());
    await openScreen(tester, _home(), keepPrefs: true);
    await tester.tap(find.text('英検2級'));
    await tester.pumpAndSettle();
    expect(find.text('今日の最適学習'), findsOneWidget);
    // 問題数「全部」で、単語帳の全部を一気に
    await tester.tap(find.byKey(const ValueKey('drill-count-all')));
    await tester.pump();
    await tester.tap(find.text('番号順'));
    await tester.pump();
    await tester.tap(find.text('スペル入力').first);
    await tester.pumpAndSettle();
    expect(find.text('全体 スペル入力（5問）'), findsOneWidget);
    expect(find.textContaining('1 / 5'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('単語'));
    await tester.pumpAndSettle();
    expect(find.text('agree'), findsOneWidget);
    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();
    expect(find.text('今日のあなた'), findsOneWidget);
    expect(find.text('今週、最も間違えた単語'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('単語帳の画面：番号で範囲を決めて練習でき、範囲は次も残る', (tester) async {
    await openScreen(tester, _home());
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('範囲テスト');
    book.merge(VocabParser.parse(_words));
    await store.saveBooks();
    await tester.pumpWidget(Container());
    await openScreen(tester, _home(), keepPrefs: true);
    await tester.tap(find.text('範囲テスト'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('番号順'));
    await tester.pump();
    // 画面のまん中に出してからさわる（上の見出しに隠れないように）
    Future<void> center(Finder f) async {
      await tester.runAsync(
        () => Scrollable.ensureVisible(tester.element(f), alignment: 0.5),
      );
      await tester.pumpAndSettle();
    }

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('vocab-range')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('vocab-range-count'))).data,
      '5語（この単語帳は 1〜5）',
    );
    await tester.enterText(find.byKey(const ValueKey('vocab-range-from')), '2');
    await tester.enterText(find.byKey(const ValueKey('vocab-range-to')), '4');
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('vocab-range-count'))).data,
      startsWith('3語'),
    );
    expect(store.rangeOf(book.id), (2, 4));
    // 範囲の単語だけで、形式を選んで練習
    await center(find.byKey(const ValueKey('vocab-mode-range-spelling')));
    await tester.tap(find.byKey(const ValueKey('vocab-mode-range-spelling')));
    await tester.pumpAndSettle();
    expect(find.text('2〜4 スペル入力（3問）'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // この範囲の最適学習：新しい単語は範囲の中からだけ出る
    await center(find.byKey(const ValueKey('vocab-range-today')));
    await tester.tap(find.byKey(const ValueKey('vocab-range-today')));
    await tester.pumpAndSettle();
    expect(find.text('2〜4 の最適学習'), findsOneWidget);
    expect(find.textContaining('/ 3'), findsOneWidget);
    expect(find.text('agree'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('単語一覧を番号順・ABC順・Weekごとに見られる', (tester) async {
    await openScreen(tester, const SizedBox(), size: const Size(420, 1400));
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    // 150語：Week 1 が 1〜100、Week 2 が 101〜150
    book.merge(
      VocabParser.parse(
        [
          for (var i = 1; i <= 150; i++)
            '$i\t${String.fromCharCode(122 - i % 26)}word$i\t意味$i',
        ].join('\n'),
      ),
    );
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabBookScreen(store: store, book: book),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(book.noun).first);
    await tester.pumpAndSettle();
    List<String> terms() => [
      for (final w in tester.widgetList<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('word-detail-rows')),
          matching: find.byType(Text),
        ),
      ))
        if ((w.data ?? '').contains('word')) w.data!,
    ];
    // 番号順
    expect(terms().first, 'yword1');
    // ABC順：頭文字の見出しと、その文字だけを選ぶチップ
    await tester.tap(find.text('ABC順'));
    await tester.pumpAndSettle();
    expect(terms().first, startsWith('a'));
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('word-part-Y')),
      find.byKey(const ValueKey('word-parts')),
      const Offset(-200, 0),
    );
    await tester.tap(find.byKey(const ValueKey('word-part-Y')));
    await tester.pumpAndSettle();
    expect(terms(), isNotEmpty);
    expect(terms().every((t) => t.startsWith('y')), isTrue);
    // Weekごと：Week 2 だけ
    await tester.tap(find.text('Weekごと'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('word-part-Week 2（101〜150）')));
    await tester.pumpAndSettle();
    expect(terms().first, endsWith('word101'));
    expect(find.text('Week 2（101〜150）'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('単語に★をつけてお気に入りにし、お気に入りだけを見たり練習したりできる', (tester) async {
    await openScreen(tester, const SizedBox(), size: const Size(420, 1400));
    final store = VocabStore.of(RpgServicesHolder.last!.personalBooks);
    final book = await store.createBook('自作');
    book.merge(VocabParser.parse(_words));
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => VocabBookScreen(store: store, book: book),
      ),
    );
    await tester.pumpAndSettle();
    // はじめはお気に入りの練習はない
    expect(find.byKey(const ValueKey('vocab-fav-tile')), findsNothing);
    await tester.tap(find.text(book.noun).first);
    await tester.pumpAndSettle();
    final oppose = book.cards.firstWhere((c) => c.term == 'oppose');
    final tip = book.cards.firstWhere((c) => c.term == 'tip');
    await tester.tap(find.byKey(ValueKey('word-fav-${oppose.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('word-fav-${tip.id}')));
    await tester.pumpAndSettle();
    expect(store.progress(book.id).favoriteIds, [oppose.id, tip.id]);
    // お気に入りだけ
    await tester.tap(find.byKey(const ValueKey('word-fav-only')));
    await tester.pumpAndSettle();
    expect(find.text('oppose'), findsOneWidget);
    expect(find.text('agree'), findsNothing);
    // ★をもう一度押すと外れる
    await tester.tap(find.byKey(ValueKey('word-fav-${tip.id}')));
    await tester.pumpAndSettle();
    expect(find.text('tip'), findsNothing);
    expect(store.progress(book.id).favoriteIds, [oppose.id]);
    // 学習タブにお気に入りの練習が出る
    await tester.tap(find.text('学習'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('vocab-fav-tile')));
    await tester.pumpAndSettle();
    expect(find.text('お気に入り（1${book.unit}）'), findsOneWidget);
    // 保存されていて、読みなおしても残る
    expect(
      VocabStore.of(RpgServicesHolder.last!.personalBooks)
          .progress(book.id)
          .isFavorite(oppose.id),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
