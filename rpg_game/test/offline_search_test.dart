import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

const _wiki =
    '''光合成\t\tこうごうせい\t光合成（こうごうせい）は、植物などが光エネルギーを使って、二酸化炭素と水から有機物をつくる反応である。\t植物生理学\t理科\ten=Photosynthesis\x1ffr=Photosynthèse\x1fzh=光合作用\x1fko=광합성\thttps://example.org/a
日本\tにっぽん\x1fJapan\tにほん\t日本は、東アジアに位置する島国である。首都は東京。\t日本
東京都\t東京\tとうきょうと\t東京都は、日本の首都。関東地方にある。\t日本の都道府県
アンパサンド\t&\x1fAMPERSAND\tあんぱさんど\tアンパサンド（&）は、「…と…」を意味する記号である。\t約物
葉緑体\t\tようりょくたい\t葉緑体は、植物の細胞にあり、光合成を行う細胞小器官である。\t細胞小器官
メルカトル図法\t\tめるかとるずほう\tメルカトル図法は、地図投影法の一つ。\t地図
''';

const _dict = '''apple\t《名》『リンゴ』;リンゴの木
apply\t《動》…を適用する
application\t《名》応用;申し込み
color,colour\t《名》色
photosynthesis\t《名》光合成
''';

const _docs =
    '''日本国憲法\t第九条（第二章　戦争の放棄）\t憲法9条\x1f第9条\t日本国民は、正義と秩序を基調とする国際平和を誠実に希求し、\x1f前項の目的を達するため、\te-Gov 法令検索（デジタル庁）\thttps://laws.e-gov.go.jp/law/321CONSTITUTION\t社会
元素のデータ\t水素（H）\t水素\x1fH\x1fHydrogen\t原子番号 1\x1f原子量 1.0080\tPubChem（米国国立衛生研究所）\thttps://pubchem.ncbi.nlm.nih.gov/element/1\t理科
''';

const _wikt =
    '''勉強\tja\tべんきょう\t名詞\t学問や技術などを学ぶこと。\x1f値引きすること。\ten:study\x1fzh:学习\x1fko:공부\t
はしる\tja\t\t動詞\t人が足をすばやく動かして移動する。\ten:run\x1ffr:courir\x1fit:correre\t走る
走る\tja\t\t\t駆け足で移動すること。 はしる 参照\t\t
étudier\tfr\t\t動詞\t勉強する。\t\t
학교\tko\t\t名詞\t学校。\t\t
''';

/// すべての記事のデータ（見出しの形で並べたもの）
String _bucketText(int b) {
  final lines = [
    [
      SearchText.norm('葛飾北斎'),
      '葛飾北斎',
      'かつしかほくさい',
      '葛飾北斎は、江戸時代の浮世絵師。',
      '美術',
      'en=Hokusai'
    ],
    [SearchText.norm('かつしかほくさい'), '@葛飾北斎'],
    [SearchText.norm('北斎'), '@葛飾北斎'],
  ]
      .where((f) => OfflineIndex.bucketOf(f[0]) == b)
      .map((f) => f.join('\t'))
      .toList()
    ..sort();
  return lines.join('\n');
}

void main() {
  final index = OfflineIndex()
    ..addWiki(_wiki)
    ..addDict(_dict)
    ..addWikt(_wikt)
    ..addDocs(_docs);

  test('くらべる形：全角・大文字・カタカナをそろえる', () {
    expect(SearchText.norm('ＡＢＣ　ﾃｽﾄ'), isNot(contains(' ')));
    expect(SearchText.norm('アンパサンド'), 'あんぱさんど');
    expect(SearchText.norm('ＡｍｐｅｒＳａｎｄ'), 'ampersand');
    expect(SearchText.katakana('こうごうせい'), 'コウゴウセイ');
  });

  test('題名・別名・読みで探す。ぴったりのものがいちばん上', () {
    expect(index.searchWiki('光合成').first.entry.title, '光合成');
    expect(index.searchWiki('東京').first.entry.title, '東京都');
    expect(index.searchWiki('東京').first.where, SearchHitWhere.alias);
    expect(index.searchWiki('あんぱさんど').first.entry.title, 'アンパサンド');
    expect(index.searchWiki('AMPERSAND').first.entry.title, 'アンパサンド');
    expect(index.searchWiki('ﾒﾙｶﾄﾙ').first.entry.title, 'メルカトル図法');
  });

  test('本文からも探す（題名で見つからないもの）。空白で区切るとすべてをふくむもの', () {
    final hits = index.searchWiki('光合成');
    expect(hits.map((h) => h.entry.title), contains('葉緑体'));
    expect(
      hits.firstWhere((h) => h.entry.title == '葉緑体').where,
      SearchHitWhere.body,
    );
    final both = index.searchWiki('植物 細胞');
    expect(both.map((h) => h.entry.title), ['葉緑体']);
    expect(index.searchWiki('首都').map((h) => h.entry.title),
        containsAll(['日本', '東京都']));
    expect(index.byTitle('日本')!.reading, 'にほん');
  });

  test('英和辞典：英語は見出し語、日本語は意味から', () {
    expect(index.searchDict('apple').first.entry.word, 'apple');
    expect(index.searchDict('app').map((h) => h.entry.word),
        containsAll(['apple', 'apply', 'application']));
    expect(index.searchDict('colour').first.entry.word, 'color,colour');
    expect(index.searchDict('光合成').first.entry.word, 'photosynthesis');
  });

  test('教科がはっきりわかる。教科でしぼれる', () {
    final hit = index.searchWiki('光合成').first;
    expect(hit.entry.subjects, ['理科']);
    expect(hit.entry.refs, ['https://example.org/a']);
    expect(index.searchWiki('光合成', subject: '社会'), isEmpty);
    expect(index.searchWiki('光合成', subject: '理科').first.entry.title, '光合成');
  });

  test('外国語の題名でも探せる', () {
    final h = index.searchWiki('photosynthesis').first;
    expect(h.entry.title, '光合成');
    expect(h.where, SearchHitWhere.foreign);
  });

  test('辞書（ウィクショナリー）：見出し・漢字の書き方・読み', () {
    expect(index.searchWikt('勉強').first.entry.word, '勉強');
    final run = index.searchWikt('走る');
    expect(run.map((h) => h.entry.word), containsAll(['走る', 'はしる']));
    expect(index.wiktOf('走る').map((e) => e.seeAlso), contains('はしる'));
    expect(index.searchWikt('べんきょう').first.entry.word, '勉強');
  });

  test('すべての記事のデータ：見出し・別名・読みで、必要なファイルだけ読む', () async {
    final loaded = <int>[];
    index.more = (b) async {
      loaded.add(b);
      return _bucketText(b);
    };
    final hits = await index.searchMore('北斎');
    expect(hits.first.entry.title, '葛飾北斎');
    expect(hits.first.entry.subjects, ['美術']);
    expect(
        (await index.searchMore('かつしか')).first.where, SearchHitWhere.reading);
    expect(loaded.toSet().length, lessThanOrEqualTo(3));
    index.more = null;
  });

  test('翻訳：日本語・英語・フランス語・イタリア語・中国語・韓国語', () async {
    final t = await index.translate('光合成');
    String of(SearchLang l) => t.firstWhere((x) => x.lang == l).text;
    expect(of(SearchLang.en), 'Photosynthesis');
    expect(of(SearchLang.fr), 'Photosynthèse');
    expect(of(SearchLang.zh), '光合作用');
    expect(of(SearchLang.ko), '광합성');
    final run = await index.translate('はしる');
    expect(run.map((x) => x.text), containsAll(['run', 'courir', 'correre']));
    // 外国語 → 日本語
    final fr = await index.translate('étudier');
    expect(fr.any((x) => x.lang == SearchLang.ja && x.text == '勉強する'), isTrue);
    final en = await index.translate('Photosynthesis');
    expect(en.any((x) => x.lang == SearchLang.ja && x.text == '光合成'), isTrue);
    final apple = await index.translate('apple');
    expect(apple.any((x) => x.lang == SearchLang.ja && x.text.contains('リンゴ')),
        isTrue);
  });

  test('文をことばに分ける（単語ごとの訳のため）', () {
    expect(index.words('光合成を勉強する'), containsAllInOrder(['光合成', '勉強']));
    expect(index.words('I study photosynthesis.'),
        ['I', 'study', 'photosynthesis']);
  });

  test('一次資料：憲法の条文・元素のデータを、出典つきで探せる', () {
    final k = index.searchDocs('憲法9条').first.entry;
    expect(k.heading, startsWith('第九条'));
    expect(k.source, contains('e-Gov'));
    expect(k.lines, hasLength(2));
    expect(index.searchDocs('Hydrogen').first.entry.heading, '水素（H）');
    expect(index.searchDocs('国際平和').first.entry.doc, '日本国憲法');
    expect(index.searchDocs('水素', subject: '社会'), isEmpty);
  });
}
