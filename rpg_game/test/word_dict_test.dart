import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

const _sample = '''abandon\t《他》【əbǽndən】…を捨てる,断念する / 《U》(詩的・文学的)奔放さ,自由奔放
run\t《自》【rʌ́n】『走る』,駆ける / 《自》(…に)立候補する《+『for』+『名』》 / 《他》〈組織〉を動かす,運営する / 《C》『走ること』,駆け足 / 《C》《単数形で》急ぎの旅行
run after\t…'を'追いかける
run into\t…に偶然出会う / …に衝突する
run out of\t…を使い果たす
runner\t《C》走る人
study\t《他》『…を勉強する』
child\t《C》『子供』
colour,color\t《U》『色』
went\t《自》goの過去
go\t《自》『行く』
''';

void main() {
  final dict = WordDictionary.fromText(_sample);

  test('品詞ごとに語義をまとめ、発音記号と大事な訳を取り出す', () {
    final r = dict.lookup('run');
    final e = r.entry!;
    expect(e.pron, 'rʌ́n');
    final groups = e.groups;
    expect(groups.map((g) => g.pos), ['自動詞', '他動詞', '名詞']);
    expect(groups.first.senses.first.important, isTrue);
    expect(groups.first.senses.first.text, '走る,駆ける');
    expect(groups.first.senses[1].patterns, ['+for+名']);
    expect(groups.last.senses.first.labels, ['数えられる']);
    expect(groups.last.senses[1].labels, ['数えられる', '単数形で']);
  });

  test('見出し語で始まる熟語を出す（ほかの語はまざらない）', () {
    final p = dict.lookup('run').phrases.map((x) => x.phrase);
    expect(p, ['run after', 'run into', 'run out of']);
    expect(dict.lookup('run').phrases[1].short, '…に偶然出会う / …に衝突する');
  });

  test('変化した形は元の形で引く', () {
    expect(dict.lookup('studied').baseForm, 'study');
    expect(dict.lookup('ran').baseForm, 'run');
    expect(dict.lookup('running').baseForm, 'run');
    expect(dict.lookup('children').baseForm, 'child');
    expect(dict.lookup('abandoned').baseEntry!.word, 'abandon');
    expect(dict.lookup('abandoned').entry, isNull);
    // 「goの過去」のような項目は、元の形もいっしょに引く
    final went = dict.lookup('went');
    expect(went.entry, isNotNull);
    expect(went.baseForm, 'go');
    expect(went.baseEntry!.senses.first.text, '行く');
    expect(dict.lookup('runner').baseForm, isNull);
  });

  test('つづりが2つある見出し語と、熟語そのものも引ける', () {
    expect(dict.lookup('color').entry, isNotNull);
    expect(dict.lookup('Colour').entry, isNotNull);
    expect(dict.lookup('run into').entry!.senses.length, 2);
    expect(dict.lookup('run out of ～').entry, isNotNull);
  });

  test('ない語は見つからない', () {
    expect(dict.lookup('zzzz').found, isFalse);
    expect(dict.lookup('').found, isFalse);
  });
}
