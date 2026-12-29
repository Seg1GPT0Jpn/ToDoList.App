import 'dart:math';

/// オフライン検索：ネットにつながらなくても使える、百科事典・国語辞典・英和辞典の検索と翻訳。
///
/// データは、つながる場所で一度だけダウンロードして端末に置く。ここは、そのデータを読んで
/// 探す計算だけ（画面とは切りはなす）。データの出どころ：
/// - 百科事典：ウィキペディア日本語版（CC BY-SA 4.0）の記事の冒頭・別名・読み・外国語の題名・出典
/// - 辞書：ウィクショナリー日本語版（CC BY-SA 4.0）の見出し・意味・訳語
/// - 英和辞典：EJDict-hand（パブリックドメイン）
///
/// データの形（UTF-8 のテキスト。1行に1項目。区切りは \t、その中の並びは \x1f）
/// - 百科事典（基本）：題名・別名・読み・冒頭・分類・教科・外国語（en=…）・出典（人気の高い順）
/// - 百科事典（すべての記事）：見出しの形で並べ、64 のファイルに分けたもの（[OfflineIndex.searchMore]）
/// - 辞書：見出し・言語・読み・品詞・意味・訳語（en:…）・漢字の書き方
/// - 英和辞典：見出し語・意味
abstract final class SearchText {
  /// くらべるための形：全角英数→半角、大文字→小文字、カタカナ→ひらがな、空白・記号を取る
  static String norm(String s) {
    final b = StringBuffer();
    for (final r in _fullKana(s).runes) {
      var c = r;
      // 全角英数・記号 → 半角
      if (c >= 0xFF01 && c <= 0xFF5E) c -= 0xFEE0;
      if (c == 0x3000) c = 0x20;
      // カタカナ → ひらがな（ヴ・ヵ・ヶもふくむ）
      if (c >= 0x30A1 && c <= 0x30F6) c -= 0x60;
      // 大文字 → 小文字
      if (c >= 0x41 && c <= 0x5A) c += 0x20;
      // 空白・中点・区切りは取る
      if (c == 0x20 ||
          c == 0x30FB ||
          c == 0x00B7 ||
          c == 0x2010 ||
          c == 0x2D ||
          c == 0x5F ||
          c == 0x2F) {
        continue;
      }
      b.writeCharCode(c);
    }
    return b.toString();
  }

  // 半角カタカナ（ｦ〜ﾝ）→ 全角
  static const _half =
      'ヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン';
  static const _voiced = 'カキクケコサシスセソタチツテトハヒフヘホウ';

  static String _fullKana(String s) {
    if (!s.runes.any((r) => r >= 0xFF66 && r <= 0xFF9F)) return s;
    final out = <int>[];
    for (final r in s.runes) {
      if (r >= 0xFF66 && r <= 0xFF9D) {
        out.add(_half.codeUnitAt(r - 0xFF66));
      } else if ((r == 0xFF9E || r == 0xFF9F) && out.isNotEmpty) {
        final prev = String.fromCharCode(out.last);
        if (r == 0xFF9E && _voiced.contains(prev)) {
          // 濁点（ウ → ヴ だけは別）
          out.last = prev == 'ウ' ? 0x30F4 : out.last + 1;
        } else if (r == 0xFF9F && 'ハヒフヘホ'.contains(prev)) {
          out.last += 2;
        }
      } else {
        out.add(r);
      }
    }
    return String.fromCharCodes(out);
  }

  /// ひらがな → カタカナ（本文を、打ったとおりの形とカタカナの形の両方で探すため）
  static String katakana(String s) => String.fromCharCodes([
        for (final r in s.runes) r >= 0x3041 && r <= 0x3096 ? r + 0x60 : r,
      ]);

  /// 検索語を、空白で区切ったことばに分ける
  static List<String> terms(String q) => [
        for (final t in q.trim().split(RegExp(r'[\s　]+')))
          if (t.isNotEmpty) t,
      ];

  static bool isAscii(String s) => s.runes.every((r) => r < 0x80);
}

/// 調べられる言語（翻訳）
enum SearchLang {
  ja('日本語'),
  en('英語'),
  fr('フランス語'),
  it('イタリア語'),
  zh('中国語'),
  ko('韓国語');

  const SearchLang(this.label);
  final String label;

  static SearchLang? byCode(String c) =>
      values.where((l) => l.name == c).firstOrNull;
}

/// 勉強の教科（ウィキペディアの分野の予測から決める）
const searchSubjects = ['国語', '数学', '英語', '理科', '社会', '情報', '音楽', '美術', '保健体育'];

List<String> _split(String s) => s.isEmpty ? const [] : s.split('\x1f');

/// `en=…\x1ffr=…` → 言語ごとの語
Map<SearchLang, String> _langs(String s) => {
      for (final p in _split(s))
        if (p.indexOf('=') case final i when i > 0)
          if (SearchLang.byCode(p.substring(0, i)) case final l?)
            if (p.length > i + 1) l: p.substring(i + 1),
    };

/// 百科事典の1項目（ウィキペディアの記事）
class WikiEntry {
  WikiEntry({
    required this.title,
    this.aliases = const [],
    this.reading = '',
    required this.lead,
    this.categories = const [],
    this.subjects = const [],
    this.langs = const {},
    this.refs = const [],
    required this.rank,
    this.full = true,
  })  : keyTitle = SearchText.norm(title),
        keyAliases = [for (final a in aliases) SearchText.norm(a)],
        keyReading = SearchText.norm(reading);

  final String title;
  final List<String> aliases;
  final String reading;

  /// 冒頭の文章（すべての記事のデータでは、はじめの1文だけ）
  final String lead;
  final List<String> categories;

  /// 勉強の教科（[searchSubjects] のどれか）
  final List<String> subjects;

  /// 外国語での題名
  final Map<SearchLang, String> langs;

  /// 記事にのっている出典のリンク（一次情報をたしかめるため）
  final List<String> refs;

  /// 人気の順位（0 がいちばん人気）
  final int rank;

  /// 冒頭の文章まで入っている（false は、すべての記事のデータの短い項目）
  final bool full;

  final String keyTitle;
  final List<String> keyAliases;
  final String keyReading;

  /// 題名の「（曖昧さ回避）」などをのぞいた形
  String get plainTitle =>
      title.replaceFirst(RegExp(r'\s*[（(][^）)]*[）)]$'), '');

  /// 基本データの1行：題名 \t 別名 \t 読み \t 冒頭 \t 分類 \t 教科 \t 外国語 \t 出典
  static WikiEntry? parse(String line, int rank) {
    final f = line.split('\t');
    if (f.length < 4 || f[0].isEmpty) return null;
    String at(int i) => f.length > i ? f[i] : '';
    return WikiEntry(
      title: f[0],
      aliases: _split(at(1)),
      reading: at(2),
      lead: at(3),
      categories: _split(at(4)),
      subjects: _split(at(5)),
      langs: _langs(at(6)),
      refs: _split(at(7)),
      rank: rank,
    );
  }

  /// すべての記事のデータの1行（見出しの形の後ろ）：題名 \t 読み \t 1文 \t 教科 \t 外国語
  static WikiEntry? parseShort(List<String> f, int rank) {
    if (f.isEmpty || f[0].isEmpty) return null;
    String at(int i) => f.length > i ? f[i] : '';
    return WikiEntry(
      title: f[0],
      reading: at(1),
      lead: at(2),
      subjects: _split(at(3)),
      langs: _langs(at(4)),
      rank: 1 << 20,
      full: false,
    );
  }
}

/// 辞書の1項目（ウィクショナリー）
class WiktEntry {
  WiktEntry({
    required this.word,
    required this.lang,
    this.reading = '',
    this.pos = '',
    required this.defs,
    this.trans = const {},
    this.forms = const [],
  })  : key = SearchText.norm(word),
        keyReading = SearchText.norm(reading),
        keyForms = [for (final f in forms) SearchText.norm(f)];

  final String word;

  /// ja・en・fr・it・zh・ko、または kanji（漢字の項目）
  final String lang;
  final String reading;
  final String pos;
  final List<String> defs;

  /// 訳語（日本語の見出しのとき）
  final Map<SearchLang, List<String>> trans;

  /// かなの見出しの、漢字の書き方
  final List<String> forms;

  final String key;
  final String keyReading;
  final List<String> keyForms;

  String get langLabel =>
      lang == 'kanji' ? '漢字' : SearchLang.byCode(lang)?.label ?? lang;

  /// 「はしる 参照」のように、ほかの見出しを見るように書いてあるとき、その見出し
  String? get seeAlso {
    for (final d in defs) {
      final m = RegExp(r'([ぁ-んァ-ヶー]+)\s*参照').firstMatch(d);
      if (m != null) return m.group(1);
    }
    return null;
  }

  /// 見出し \t 言語 \t 読み \t 品詞 \t 意味 \t 訳語(言語:語) \t 漢字の書き方
  static WiktEntry? parse(String line) {
    final f = line.split('\t');
    if (f.length < 5 || f[0].isEmpty) return null;
    final trans = <SearchLang, List<String>>{};
    for (final t in _split(f.length > 5 ? f[5] : '')) {
      final i = t.indexOf(':');
      if (i <= 0) continue;
      final l = SearchLang.byCode(t.substring(0, i));
      if (l != null) (trans[l] ??= []).add(t.substring(i + 1));
    }
    return WiktEntry(
      word: f[0],
      lang: f[1],
      reading: f[2],
      pos: f[3],
      defs: _split(f[4]),
      trans: trans,
      forms: _split(f.length > 6 ? f[6] : ''),
    );
  }
}

/// 英和辞典の1項目
class DictEntry {
  DictEntry(this.word, this.meaning) : key = SearchText.norm(word);
  final String word;
  final String meaning;
  final String key;

  static DictEntry? parse(String line) {
    final i = line.indexOf('\t');
    if (i <= 0) return null;
    return DictEntry(line.substring(0, i), line.substring(i + 1));
  }

  /// 見出し語のカンマ区切りの別のつづり
  List<String> get spellings => [
        for (final w in word.split(','))
          if (w.trim().isNotEmpty) w.trim(),
      ];

  /// 意味から、発音記号などをのぞいた短い訳
  String get shortMeaning => meaning
      .replaceAll(RegExp(r'【[^】]*】'), '')
      .replaceAll(RegExp(r'《[^》]*》'), '')
      .replaceAll(RegExp(r'[『』]'), '')
      .split(RegExp(r'\s*/\s*'))
      .first
      .trim();
}

/// 一次資料（公的な機関が出している、もとのデータ）の1項目。
///
/// 日本国憲法の条文（e-Gov 法令検索）・元素のデータ（PubChem）・物理定数（NIST）など
class DocEntry {
  DocEntry({
    required this.doc,
    required this.heading,
    this.aliases = const [],
    required this.lines,
    required this.source,
    required this.url,
    this.subjects = const [],
  })  : keyHeading = SearchText.norm(heading),
        keyAliases = [for (final a in aliases) SearchText.norm(a)];

  /// 資料の名前（日本国憲法・元素のデータなど）
  final String doc;
  final String heading;
  final List<String> aliases;
  final List<String> lines;

  /// 出した機関と、もとのページ
  final String source;
  final String url;
  final List<String> subjects;

  final String keyHeading;
  final List<String> keyAliases;

  String get text => lines.join('\n');

  /// 資料名 \t 見出し \t 別名 \t 本文(行を \x1f 区切り) \t 出典 \t URL \t 教科
  static DocEntry? parse(String line) {
    final f = line.split('\t');
    if (f.length < 6 || f[1].isEmpty) return null;
    return DocEntry(
      doc: f[0],
      heading: f[1],
      aliases: _split(f[2]),
      lines: _split(f[3]),
      source: f[4],
      url: f[5],
      subjects: _split(f.length > 6 ? f[6] : ''),
    );
  }
}

class DocHit {
  DocHit(this.entry, this.score);
  final DocEntry entry;
  final double score;
}

/// どこで見つかったか
enum SearchHitWhere { title, alias, reading, foreign, body }

/// 見つかった百科事典の項目
class WikiHit {
  WikiHit(this.entry, this.score, this.where, [this.alias]);
  final WikiEntry entry;
  final double score;
  final SearchHitWhere where;

  /// 別名・外国語の題名で見つかったときの、その名前
  final String? alias;
}

class WiktHit {
  WiktHit(this.entry, this.score);
  final WiktEntry entry;
  final double score;
}

class DictHit {
  DictHit(this.entry, this.score);
  final DictEntry entry;
  final double score;
}

/// 翻訳の1つ
class Translation {
  const Translation(this.lang, this.text, this.source);
  final SearchLang lang;
  final String text;

  /// どこから（辞書・百科事典の題名・英和辞典）
  final String source;
}

/// すべての記事のデータ（64に分けた見出しのファイル）を読む
typedef BucketLoader = Future<String?> Function(int bucket);

/// 読みこんだデータと、検索
///
/// メモリを少なくするため、項目は1行の文字のまま持ち、探すための見出しの形（正規化したもの）だけを
/// 別に持つ。画面に出す項目だけを、そのつど [WikiEntry] などにする
class OfflineIndex {
  OfflineIndex();

  /// すべての記事のデータの、見出しのファイルの数
  static const buckets = 64;

  /// 見出しの形（正規化したもの）の1文字目から、ファイルの番号を決める
  static int bucketOf(String key) =>
      key.isEmpty ? 0 : key.runes.first % buckets;

  // ── 百科事典（基本）：1行ずつと、`\x01題名\x01別名…\x02読み` の形の見出し
  final List<String> _wikiLines = [];
  final List<String> _wikiKeys = [];
  final Map<String, int> _wikiExact = {};
  Map<String, int>? _foreign;

  // ── 辞書
  final List<String> _wiktLines = [];
  final List<String> _wiktKeys = [];
  final List<String> _wiktReadings = [];

  /// 見出しの形 → 項目の番号（1つなら int、いくつもあれば List<int>。メモリを少なくするため）
  final Map<String, Object> _wiktByKey = {};

  void _wiktPut(String key, int i) {
    final v = _wiktByKey[key];
    if (v == null) {
      _wiktByKey[key] = i;
    } else if (v is int) {
      _wiktByKey[key] = <int>[v, i];
    } else {
      (v as List<int>).add(i);
    }
  }

  Iterable<int> _wiktAt(String key) {
    final v = _wiktByKey[key];
    if (v == null) return const [];
    return v is int ? [v] : v as List<int>;
  }

  // ── 英和辞典
  final List<String> _dictLines = [];
  final List<String> _dictKeys = [];
  final Map<String, int> _byWord = {};

  /// 一次資料（少ないので、そのまま持つ）
  final List<DocEntry> docs = [];

  /// すべての記事のデータ（なければ null）
  BucketLoader? more;
  final Map<int, List<String>> _bucketCache = {};

  int get wikiCount => _wikiLines.length;
  int get wiktCount => _wiktLines.length;
  int get dictCount => _dictLines.length;

  bool get isEmpty =>
      _wikiLines.isEmpty &&
      _wiktLines.isEmpty &&
      _dictLines.isEmpty &&
      docs.isEmpty;

  WikiEntry wikiAt(int i) => WikiEntry.parse(_wikiLines[i], i)!;
  WiktEntry wiktAt(int i) => WiktEntry.parse(_wiktLines[i])!;
  DictEntry dictAt(int i) => DictEntry.parse(_dictLines[i])!;

  static List<String> _lines(String text) => [
        for (final l in text.split('\n'))
          if (l.isNotEmpty) l,
      ];

  /// 百科事典（基本データ。1パートぶん）を足す
  void addWiki(String text) {
    for (final line in _lines(text)) {
      final f = line.split('\t');
      if (f.length < 4 || f[0].isEmpty) continue;
      final i = _wikiLines.length;
      _wikiLines.add(line);
      final title = SearchText.norm(f[0]);
      final plain = SearchText.norm(
        f[0].replaceFirst(RegExp(r'\s*[（(][^）)]*[）)]$'), ''),
      );
      final aliases = [
        if (plain != title) plain,
        for (final a in _split(f[1])) SearchText.norm(a),
      ];
      final reading = SearchText.norm(f[2]);
      _wikiKeys.add('\x01$title\x01${aliases.join('\x01')}\x02$reading\x02');
      _wikiExact.putIfAbsent(title, () => i);
      for (final a in aliases) {
        if (a.isNotEmpty) _wikiExact.putIfAbsent(a, () => i);
      }
      if (reading.isNotEmpty) _wikiExact.putIfAbsent(reading, () => i);
    }
    _foreign = null;
  }

  /// 辞書（ウィクショナリー）を足す
  void addWikt(String text) {
    for (final line in _lines(text)) {
      final f = line.split('\t');
      if (f.length < 5 || f[0].isEmpty) continue;
      final i = _wiktLines.length;
      _wiktLines.add(line);
      final key = SearchText.norm(f[0]);
      _wiktKeys.add(key);
      _wiktReadings.add(f[2].isEmpty ? '' : SearchText.norm(f[2]));
      _wiktPut(key, i);
      for (final form in _split(f.length > 6 ? f[6] : '')) {
        final k = SearchText.norm(form);
        if (k != key) _wiktPut(k, i);
      }
    }
  }

  /// 英和辞典を足す
  void addDict(String text) {
    for (final line in _lines(text)) {
      final t = line.indexOf('\t');
      if (t <= 0) continue;
      final i = _dictLines.length;
      _dictLines.add(line);
      final words = line.substring(0, t).split(',');
      _dictKeys.add(SearchText.norm(words.first));
      for (final w in words) {
        if (w.trim().isNotEmpty) {
          _byWord.putIfAbsent(SearchText.norm(w.trim()), () => i);
        }
      }
    }
  }

  /// 一次資料を足す
  void addDocs(String text) {
    for (final line in _lines(text)) {
      final e = DocEntry.parse(line);
      if (e != null) docs.add(e);
    }
  }

  /// 題名・別名・読みがちょうど [title] の項目（基本データの中）
  WikiEntry? byTitle(String title) {
    final i = _wikiExact[SearchText.norm(title)];
    return i == null ? null : wikiAt(i);
  }

  /// 見出し・漢字の書き方がちょうど [word] の辞書の項目
  List<WiktEntry> wiktOf(String word) => [
        for (final i in _wiktAt(SearchText.norm(word))) wiktAt(i),
      ];

  /// 人気の高さ（0〜1）
  double _pop(int rank) =>
      _wikiLines.isEmpty ? 0 : 1 - log(1 + rank) / log(2 + _wikiLines.length);

  /// 外国語の題名 → 項目（はじめて使うときに作る）
  Map<String, int> _foreignIndex() {
    final f = _foreign;
    if (f != null) return f;
    final out = <String, int>{};
    for (var i = 0; i < _wikiLines.length; i++) {
      final cols = _wikiLines[i].split('\t');
      if (cols.length < 7) continue;
      for (final v in _langs(cols[6]).values) {
        out.putIfAbsent(SearchText.norm(v), () => i);
      }
    }
    return _foreign = out;
  }

  /// 百科事典を探す。題名・別名・読み・外国語の題名に合うものを先に、つぎに本文に出てくるもの。
  ///
  /// 空白で区切ったことばは、すべてをふくむものだけ（AND）。[subject] を選ぶと、その教科だけ
  List<WikiHit> searchWiki(
    String query, {
    int limit = 50,
    bool body = true,
    String? subject,
  }) {
    final terms = SearchText.terms(query);
    if (terms.isEmpty || _wikiLines.isEmpty) return const [];
    final keys = [for (final t in terms) SearchText.norm(t)];
    final whole = SearchText.norm(query);
    if (whole.isEmpty) return const [];
    bool inSubject(int i) {
      if (subject == null) return true;
      final cols = _wikiLines[i].split('\t');
      return cols.length > 5 && _split(cols[5]).contains(subject);
    }

    final scored = <(int, double, SearchHitWhere)>[];
    final seen = <int>{};
    final exactTitle = '\x01$whole\x01';
    final exactAny = '\x01$whole\x01';
    final exactLastAlias = '\x01$whole\x02';
    final exactReading = '\x02$whole\x02';
    for (var i = 0; i < _wikiKeys.length; i++) {
      final k = _wikiKeys[i];
      double best;
      var where = SearchHitWhere.title;
      if (k.startsWith(exactTitle)) {
        best = 100;
      } else if (k.contains(exactAny) || k.contains(exactLastAlias)) {
        best = 90;
        where = SearchHitWhere.alias;
      } else if (k.contains(exactReading)) {
        best = 85;
        where = SearchHitWhere.reading;
      } else if (keys.every(k.contains)) {
        // 題名ではじまる → 題名にふくむ → 別名・読みにふくむ
        final reading = k.indexOf('\x02');
        final titleEnd = k.indexOf('\x01', 1);
        final first = k.indexOf(keys.first);
        if (first == 1) {
          best = 60;
        } else if (first > 0 && first < titleEnd) {
          best = 40;
        } else {
          best = 30;
          where =
              first > reading ? SearchHitWhere.reading : SearchHitWhere.alias;
        }
      } else {
        continue;
      }
      if (!inSubject(i)) continue;
      // 短い題名（ことばそのもの）を少し上に
      final titleLen = k.indexOf('\x01', 1) - 1;
      final short = 1 / (1 + max(0, titleLen - whole.length) / 8);
      scored.add((i, best + 30 * _pop(i) + 8 * short, where));
      seen.add(i);
    }
    // 外国語の題名（ぴったりのとき）
    final fi = _foreignIndex()[whole];
    if (fi != null && !seen.contains(fi) && inSubject(fi)) {
      scored.add((fi, 80 + 30 * _pop(fi), SearchHitWhere.foreign));
      seen.add(fi);
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    final hits = [
      for (final (i, s, w) in scored.take(limit)) _hit(i, s, w, whole),
    ];
    if (hits.length >= limit || !body) return hits;
    // ひらがなだけで、読みや題名で見つかったときは、本文は探さない（本文はふつう漢字・カタカナ）
    if (hits.isNotEmpty && RegExp(r'^[ぁ-んー\s]+$').hasMatch(query)) return hits;

    // 本文（打ったとおりの形と、カタカナの形の両方で）
    final variants = [
      for (final t in terms) {t, SearchText.katakana(t), t.toLowerCase()},
    ];
    final more = <(int, double)>[];
    for (var i = 0; i < _wikiLines.length; i++) {
      if (seen.contains(i)) continue;
      final text = _wikiLines[i];
      var count = 0;
      var ok = true;
      for (final v in variants) {
        var at = -1;
        for (final w in v) {
          at = text.indexOf(w);
          if (at >= 0) break;
        }
        if (at < 0) {
          ok = false;
          break;
        }
        // 文のはじめのほうに出てくるほど、その項目の話題に近い
        count += at < 60 ? 3 : 1;
      }
      if (!ok || !inSubject(i)) continue;
      more.add((i, count + 20 * _pop(i)));
      // 人気の順に並んでいるので、たくさん見つかったら止める
      if (more.length >= limit * 2) break;
    }
    more.sort((a, b) => b.$2.compareTo(a.$2));
    return [
      ...hits,
      for (final (i, s) in more.take(limit - hits.length))
        WikiHit(wikiAt(i), s, SearchHitWhere.body),
    ];
  }

  WikiHit _hit(int i, double score, SearchHitWhere where, String whole) {
    final e = wikiAt(i);
    String? alias;
    if (where == SearchHitWhere.alias) {
      for (final a in e.aliases) {
        if (SearchText.norm(a).contains(whole)) {
          alias = a;
          break;
        }
      }
    } else if (where == SearchHitWhere.foreign) {
      for (final f in e.langs.entries) {
        if (SearchText.norm(f.value) == whole) {
          alias = '${f.key.label}：${f.value}';
          break;
        }
      }
    }
    return WikiHit(e, score, where, alias);
  }

  Future<List<String>?> _bucket(int b) async {
    final c = _bucketCache[b];
    if (c != null) return c;
    final text = await more?.call(b);
    if (text == null) return null;
    final lines = _lines(text);
    // 使うのは最近の数ファイルだけ（メモリを使いすぎない）
    if (_bucketCache.length >= 4) _bucketCache.remove(_bucketCache.keys.first);
    return _bucketCache[b] = lines;
  }

  /// [key] ではじまる最初の行（見出しの順に並んでいる）
  static int _lower(List<String> lines, String key) {
    var lo = 0, hi = lines.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      final k = lines[mid];
      final t = k.indexOf('\t');
      if ((t < 0 ? k : k.substring(0, t)).compareTo(key) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// すべての記事のデータから、見出し・別名・読みがぴったり、または [query] ではじまるもの。
  ///
  /// 1行は `見出しの形 \t 題名 \t 読み \t 1文 \t 教科 \t 外国語`、
  /// 別名・読みの行は `見出しの形 \t @題名`
  Future<List<WikiHit>> searchMore(String query, {int limit = 30}) async {
    final key = SearchText.norm(query);
    if (key.isEmpty || more == null) return const [];
    final lines = await _bucket(bucketOf(key));
    if (lines == null) return const [];
    final out = <WikiHit>[];
    final seen = <String>{};
    for (var i = _lower(lines, key);
        i < lines.length && out.length < limit;
        i++) {
      final f = lines[i].split('\t');
      if (!f[0].startsWith(key)) break;
      final exact = f[0] == key;
      WikiEntry? e;
      var where = SearchHitWhere.title;
      String? alias;
      if (f.length > 1 && f[1].startsWith('@')) {
        // 別名・読み → 題名の行を探す（「題名#節」なら、その項目の中の節）
        final target = f[1].substring(1);
        final hash = target.indexOf('#');
        final title = hash < 0 ? target : target.substring(0, hash);
        final ci = _wikiExact[SearchText.norm(title)];
        e = ci != null ? wikiAt(ci) : await moreByTitle(title);
        where = SearchHitWhere.alias;
      } else {
        e = WikiEntry.parseShort(f.sublist(1), 1 << 20);
      }
      if (e == null || !seen.add(e.title)) continue;
      if (where == SearchHitWhere.alias && e.keyReading == f[0]) {
        where = SearchHitWhere.reading;
      } else if (where == SearchHitWhere.alias) {
        alias = f[0];
      }
      out.add(
        WikiHit(
          e,
          (exact ? 70 : 30) - min(20, f[0].length - key.length) * 0.5,
          where,
          alias,
        ),
      );
    }
    out.sort((a, b) => b.score.compareTo(a.score));
    return out;
  }

  /// すべての記事のデータから、題名がちょうど [title] の項目
  Future<WikiEntry?> moreByTitle(String title) async {
    final key = SearchText.norm(title);
    if (key.isEmpty || more == null) return null;
    final lines = await _bucket(bucketOf(key));
    if (lines == null) return null;
    WikiEntry? any;
    for (var i = _lower(lines, key); i < lines.length; i++) {
      final f = lines[i].split('\t');
      if (f[0] != key) break;
      if (f.length > 1 && !f[1].startsWith('@')) {
        if (f[1] == title) return WikiEntry.parseShort(f.sublist(1), 1 << 20);
        any ??= WikiEntry.parseShort(f.sublist(1), 1 << 20);
      }
    }
    return any;
  }

  /// 辞書（ウィクショナリー）を探す。見出し・読み・漢字の書き方がぴったり → ではじまる → 意味の中
  List<WiktHit> searchWikt(String query, {int limit = 30}) {
    final key = SearchText.norm(query);
    if (key.isEmpty || _wiktLines.isEmpty) return const [];
    final scored = <int, double>{};
    void add(int i, double s) {
      if (scored.containsKey(i)) return;
      final ja = _wiktLines[i].contains('\tja\t');
      scored[i] = s + (ja ? 5 : 0);
    }

    for (final i in _wiktAt(key)) {
      add(i, 100);
    }
    for (var i = 0; i < _wiktKeys.length; i++) {
      if (scored.containsKey(i)) continue;
      final k = _wiktKeys[i];
      if (_wiktReadings[i] == key) {
        add(i, 90);
      } else if (k.length <= key.length + 6 && k.startsWith(key)) {
        add(i, 50 - (k.length - key.length) * 3);
      }
    }
    final q = query.trim();
    if (scored.length < limit && key.length >= 2) {
      var n = 0;
      for (var i = 0; i < _wiktLines.length; i++) {
        if (scored.containsKey(i)) continue;
        final line = _wiktLines[i];
        if (!line.contains('\tja\t')) continue;
        final defs = line.split('\t')[4];
        final end = defs.indexOf('\x1f');
        if ((end < 0 ? defs : defs.substring(0, end)).contains(q)) {
          add(i, 10);
          if (++n >= limit * 2) break;
        }
      }
    }
    final list = scored.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in list.take(limit)) WiktHit(wiktAt(e.key), e.value),
    ];
  }

  /// 英和辞典を探す。英語なら見出し語から、日本語なら意味から
  List<DictHit> searchDict(String query, {int limit = 30}) {
    final q = query.trim();
    if (q.isEmpty || _dictLines.isEmpty) return const [];
    final hits = <(int, double)>[];
    if (SearchText.isAscii(q)) {
      final k = SearchText.norm(q);
      final exact = _byWord[k];
      if (exact != null) hits.add((exact, 100));
      for (var i = 0; i < _dictKeys.length; i++) {
        if (i == exact) continue;
        final key = _dictKeys[i];
        if (key.startsWith(k)) {
          hits.add((i, 50 - min(40, key.length - k.length).toDouble()));
        } else if (k.length >= 4 && key.contains(k)) {
          hits.add((i, 5));
        }
      }
    } else {
      // 日本語：意味の中に出てくる見出し語（ことばの区切りに合うものを上に）
      bool edge(String c) => c.isEmpty || '』『;,/（）《》\t'.contains(c);
      for (var i = 0; i < _dictLines.length; i++) {
        final line = _dictLines[i];
        final at = line.indexOf(q, line.indexOf('\t'));
        if (at < 0) continue;
        final before = at == 0 ? '' : line[at - 1];
        final after = at + q.length >= line.length ? '' : line[at + q.length];
        final wordLen = line.indexOf('\t');
        hits.add((
          i,
          (edge(before) && edge(after) ? 40 : 10) +
              10 / (1 + wordLen) -
              at / 200,
        ));
      }
    }
    hits.sort((a, b) => b.$2.compareTo(a.$2));
    return [
      for (final (i, s) in hits.take(limit)) DictHit(dictAt(i), s),
    ];
  }

  /// 一次資料を探す。見出し・別名に合うものを先に、つぎに本文に出てくるもの
  List<DocHit> searchDocs(String query, {int limit = 10, String? subject}) {
    final terms = SearchText.terms(query);
    if (terms.isEmpty || docs.isEmpty) return const [];
    final keys = [for (final t in terms) SearchText.norm(t)];
    final whole = SearchText.norm(query);
    final hits = <DocHit>[];
    for (final e in docs) {
      if (subject != null && !e.subjects.contains(subject)) continue;
      double best = 0;
      for (final k in [e.keyHeading, ...e.keyAliases]) {
        if (k == whole) {
          best = max(best, 100);
        } else if (keys.every(k.contains)) {
          best = max(best, 60);
        }
      }
      if (best == 0) {
        final t = e.text;
        if (terms.every(
          (w) => t.contains(w) || t.contains(SearchText.katakana(w)),
        )) {
          best = 20;
        }
      }
      if (best > 0) hits.add(DocHit(e, best));
    }
    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits.take(limit).toList();
  }

  /// ことば [word] の、ほかの言語での言い方。
  ///
  /// 辞書の訳語・外国語の見出しの意味・百科事典の外国語の題名・英和辞典を合わせる
  Future<List<Translation>> translate(String word) async {
    final w = word.trim();
    if (w.isEmpty) return const [];
    final key = SearchText.norm(w);
    final out = <Translation>[];
    void add(SearchLang l, String t, String src) {
      final v = t.trim();
      if (v.isEmpty) return;
      final n = SearchText.norm(v);
      if (out.any((x) => x.lang == l && SearchText.norm(x.text) == n)) return;
      out.add(Translation(l, v, src));
    }

    // 1. 辞書：日本語の見出しがあればその訳語。なければ外国語の見出しの日本語の意味
    final entries = wiktOf(w);
    final ja = [
      for (final e in entries)
        if (e.lang == 'ja') e,
    ];
    if (ja.isNotEmpty) {
      for (final e in ja) {
        add(SearchLang.ja, e.word, '辞書');
        for (final t in e.trans.entries) {
          for (final v in t.value.take(3)) {
            add(t.key, v, '辞書');
          }
        }
      }
    } else if (!(SearchText.isAscii(w) && _byWord.containsKey(key))) {
      // 英和辞典にある英単語は、そちらを使う（同じつづりのフランス語などとまぜない）
      for (final e in entries) {
        final l = SearchLang.byCode(e.lang);
        if (l == null) continue;
        add(l, e.word, '辞書');
        for (final d in e.defs.take(2)) {
          add(SearchLang.ja, _gloss(d), '辞書');
        }
      }
    }
    // 2. 百科事典の題名（日本語 → 外国語、外国語 → 日本語）
    var page = byTitle(w) ?? await moreByTitle(w);
    if (page == null) {
      final i = _foreignIndex()[key];
      if (i != null) page = wikiAt(i);
    }
    if (page != null) {
      add(SearchLang.ja, page.plainTitle, '百科事典');
      for (final f in page.langs.entries) {
        add(f.key, f.value, '百科事典');
      }
    }
    // 3. 英和辞典
    if (SearchText.isAscii(w)) {
      final d = _byWord[key];
      if (d != null) {
        add(SearchLang.en, w, '英和辞典');
        add(SearchLang.ja, dictAt(d).shortMeaning, '英和辞典');
      }
    } else {
      for (final h in searchDict(w, limit: 3)) {
        if (h.score >= 40) {
          add(SearchLang.en, h.entry.spellings.first, '英和辞典');
        }
      }
    }
    return out;
  }

  /// 意味の文から、訳として見せる短い形（かっこの注記などを取る）
  static String _gloss(String d) => d
      .replaceAll(RegExp(r'（[^）]*）'), '')
      .split(RegExp(r'[。、,;]'))
      .first
      .trim();

  /// 文を、知っていることばに分ける（日本語は長いものから、ほかは空白で）
  List<String> words(String sentence) {
    final s = sentence.trim();
    if (s.isEmpty) return const [];
    if (RegExp(r'^[\x00-\x7F\u00C0-\u024F\s]+$').hasMatch(s) ||
        RegExp(r'[\uAC00-\uD7AF]').hasMatch(s) && s.contains(' ')) {
      return [
        for (final w in s.split(RegExp(r'[\s,.!?;:()"]+')))
          if (w.isNotEmpty) w,
      ];
    }
    final out = <String>[];
    var i = 0;
    while (i < s.length) {
      var len = min(10, s.length - i);
      while (len > 1) {
        final k = SearchText.norm(s.substring(i, i + len));
        if (_wiktByKey.containsKey(k) || _wikiExact.containsKey(k)) break;
        len--;
      }
      out.add(s.substring(i, i + len));
      i += len;
    }
    return [
      for (final w in out)
        if (w.trim().isNotEmpty && !RegExp(r'^[、。！？「」（）\s]+$').hasMatch(w)) w,
    ];
  }
}
