import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/search/pack_storage.dart';
import 'package:rpg_game_app/vocab/word_detail_screen.dart';
import 'package:rpg_game_app/vocab/word_dict_loader.dart';

const _dict = '''run\t《自》【rʌ́n】『走る』,駆ける / 《自》(…に)立候補する《+『for』+『名』》 / 《他》〈組織〉を動かす,運営する / 《C》『走ること』,駆け足
run-down\t《形》荒れ果てた
ran\t《自》runの過去
''';

Widget _app(VocabCard c, {List<VocabCard> related = const []}) => MaterialApp(
  home: WordDetailScreen(card: c, related: related),
);

void main() {
  tearDown(() {
    WordDictLoader.debugSet(null);
    WordDictLoader.storageFactory = PackStorage.new;
  });

  testWidgets('単語帳の意味・例文と、辞書の語義を品詞ごとに見せる', (t) async {
    WordDictLoader.debugSet(WordDictionary.fromText(_dict));
    const c = VocabCard(
      id: '1',
      term: 'run',
      meaning: '[自] 走る',
      example: 'He runs every morning.',
      exampleJa: '彼は毎朝走る。',
    );
    const other = VocabCard(id: '2', term: 'run out of', meaning: '使い果たす');
    await t.pumpWidget(_app(c, related: [other]));
    await t.pumpAndSettle();
    expect(find.text('/rʌ́n/'), findsOneWidget);
    expect(find.text('He runs every morning.'), findsOneWidget);
    expect(find.byKey(const ValueKey('word-pos-run-自動詞')), findsOneWidget);
    expect(find.byKey(const ValueKey('word-pos-run-他動詞')), findsOneWidget);
    expect(find.byKey(const ValueKey('word-pos-run-名詞')), findsOneWidget);
    expect(find.textContaining('語法：for + 名詞'), findsOneWidget);
    await t.scrollUntilVisible(find.text('run out of'), 200);
    expect(find.text('run out of'), findsOneWidget);
  });

  testWidgets('変化した形は、元の形の意味も見せる', (t) async {
    WordDictLoader.debugSet(WordDictionary.fromText(_dict));
    await t.pumpWidget(
      _app(const VocabCard(id: '1', term: 'ran', meaning: 'run の過去形')),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('word-dict-base')), findsOneWidget);
    expect(find.byKey(const ValueKey('word-pos-run-自動詞')), findsOneWidget);
  });

  testWidgets('辞書がなければ1回だけダウンロードして端末に置く', (t) async {
    final storage = MemoryPackStorage(
      remote: {WordDictLoader.file: Uint8List.fromList(utf8.encode(_dict))},
    );
    WordDictLoader.storageFactory = () => storage;
    WordDictLoader.bases = ['https://example.test/'];
    await t.pumpWidget(
      _app(const VocabCard(id: '1', term: 'run', meaning: '走る')),
    );
    await t.pumpAndSettle();
    expect(storage.downloaded, [WordDictLoader.file]);
    expect(storage.files.containsKey(WordDictLoader.file), isTrue);
    expect(find.byKey(const ValueKey('word-pos-run-自動詞')), findsOneWidget);
  });

  testWidgets('辞書にない語はそう伝える', (t) async {
    WordDictLoader.debugSet(WordDictionary.fromText(_dict));
    await t.pumpWidget(
      _app(const VocabCard(id: '1', term: 'zzzq', meaning: 'なし')),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('word-dict-none')), findsOneWidget);
  });

  test('同じ単語帳から、その語を含む熟語（と同じ語で始まる熟語）を拾い、mistake などはまぜない', () {
    const cards = [
      VocabCard(id: '1', term: 'take', meaning: '取る'),
      VocabCard(id: '2', term: 'take after', meaning: '似ている'),
      VocabCard(id: '3', term: 'mistake', meaning: '誤り'),
      VocabCard(id: '4', term: 'take off', meaning: '離陸する'),
    ];
    expect(WordDetailScreen.relatedIn(cards, cards[0]).map((c) => c.term), [
      'take after',
      'take off',
    ]);
    expect(WordDetailScreen.relatedIn(cards, cards[1]).map((c) => c.term), [
      'take',
      'take off',
    ]);
  });
}
