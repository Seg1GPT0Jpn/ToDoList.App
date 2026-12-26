/// 単語の「くわしい意味」に使う英和辞典（EJDict-hand、パブリックドメイン）。
///
/// オフライン検索と同じファイル（`ejdict-00.tsv.gz` を展開した文字）を読む。
/// 1行が「見出し語<TAB>意味」で、意味は「《他》【発音】…を捨てる / 《U》奔放さ」のように
/// 「 / 」で語義に分かれている。ここでは、それを品詞ごとの語義の一覧に組み立てる。
library;

/// 語義の中の文字のかたまり（『』で囲まれた大事な訳は [strong]）
class DictSpan {
  const DictSpan(this.text, {this.strong = false});
  final String text;
  final bool strong;
}

/// 1つの語義
class DictSense {
  const DictSense({
    required this.pos,
    required this.spans,
    this.labels = const [],
    this.patterns = const [],
  });

  /// 品詞（「他動詞」「名詞」など。わからなければ空）
  final String pos;

  /// 訳の本文
  final List<DictSpan> spans;

  /// 品詞のほかの注記（「数えられる」「単数形で」「米」など）
  final List<String> labels;

  /// 語法（「+名+from+名」など）
  final List<String> patterns;

  String get text => spans.map((s) => s.text).join();

  /// 『』のついた、よく使う訳があるか
  bool get important => spans.any((s) => s.strong);
}

/// 同じ品詞の語義のまとまり
class DictPosGroup {
  const DictPosGroup(this.pos, this.senses);
  final String pos;
  final List<DictSense> senses;
}

/// 1語の、組み立てた辞書の項目
class WordDictEntry {
  const WordDictEntry({
    required this.word,
    required this.pron,
    required this.senses,
  });

  final String word;

  /// 発音記号（【】の中身。なければ空）
  final String pron;
  final List<DictSense> senses;

  /// 品詞ごとにまとめる（出てきた順）
  List<DictPosGroup> get groups {
    final order = <String>[];
    final map = <String, List<DictSense>>{};
    for (final s in senses) {
      final k = s.pos.isEmpty ? 'そのほか' : s.pos;
      if (!map.containsKey(k)) order.add(k);
      (map[k] ??= []).add(s);
    }
    return [for (final k in order) DictPosGroup(k, map[k]!)];
  }

  /// 1行の生の意味から組み立てる
  static WordDictEntry parse(String word, String raw) {
    var pron = '';
    final senses = <DictSense>[];
    var lastPos = '';
    for (final part in raw.split(RegExp(r'\s+/\s+'))) {
      var s = part.trim();
      if (s.isEmpty) continue;
      // 発音記号
      s = s.replaceAllMapped(RegExp(r'【([^】]*)】'), (m) {
        if (pron.isEmpty) pron = m[1]!.trim();
        return '';
      });
      // 先頭の《》は品詞・注記、途中の《+…》は語法
      final labels = <String>[];
      final patterns = <String>[];
      var pos = '';
      s = s.replaceAllMapped(RegExp(r'《([^》]*)》'), (m) {
        final inner = m[1]!.trim();
        if (inner.startsWith('+')) {
          patterns.add(inner.replaceAll(RegExp(r'[『』]'), ''));
          return '';
        }
        final p = posNames[inner];
        if (p != null && pos.isEmpty) {
          pos = p;
          final sub = countLabels[inner];
          if (sub != null) labels.add(sub);
          return '';
        }
        labels.add(labelNames[inner] ?? inner.replaceAll(RegExp(r'[『』]'), ''));
        return '';
      });
      if (pos.isEmpty) pos = lastPos;
      lastPos = pos;
      s = s.replaceAll(RegExp(r'^[・\s]+'), '').trim();
      if (s.isEmpty) continue;
      senses.add(
        DictSense(
          pos: pos,
          spans: _spans(s),
          labels: labels,
          patterns: patterns,
        ),
      );
    }
    return WordDictEntry(word: word, pron: pron, senses: senses);
  }

  static List<DictSpan> _spans(String s) {
    final out = <DictSpan>[];
    final re = RegExp(r'『([^』]*)』');
    var at = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > at) out.add(DictSpan(s.substring(at, m.start)));
      if (m[1]!.isNotEmpty) out.add(DictSpan(m[1]!, strong: true));
      at = m.end;
    }
    if (at < s.length) out.add(DictSpan(s.substring(at)));
    return out;
  }

  /// 品詞の印 → 名前
  static const posNames = {
    '他': '他動詞',
    '自': '自動詞',
    '名': '名詞',
    'C': '名詞',
    'U': '名詞',
    '形': '形容詞',
    '副': '副詞',
    '前': '前置詞',
    '接': '接続詞',
    '代': '代名詞',
    '助動': '助動詞',
    '間': '間投詞',
    '冠': '冠詞',
    '動': '動詞',
  };

  /// 名詞の数えられる・数えられない
  static const countLabels = {'C': '数えられる', 'U': '数えられない'};

  static const labelNames = {
    '米': 'アメリカ',
    '英': 'イギリス',
    '話': '話し言葉',
    '文': '書き言葉',
    '俗': '俗語',
    '古': '古い言い方',
    '詩': '詩',
    'C': '数えられる',
    'U': '数えられない',
  };
}

/// 熟語・成句など、見出し語で始まるほかの項目
class DictPhrase {
  const DictPhrase(this.phrase, this.meaning);
  final String phrase;
  final String meaning;

  /// 発音記号や注記をのぞいた、短い訳
  String get short => meaning
      .replaceAll(RegExp(r'【[^】]*】'), '')
      .replaceAll(RegExp(r'《[^》]*》'), '')
      .replaceAll(RegExp(r'[『』]'), '')
      .split(RegExp(r'\s*/\s*'))
      .where((s) => s.trim().isNotEmpty)
      .take(3)
      .join(' / ')
      .trim();
}

/// 引いた結果
class WordLookup {
  const WordLookup({
    required this.query,
    required this.entry,
    this.baseForm,
    this.baseEntry,
    this.phrases = const [],
  });

  final String query;

  /// 引いた語そのものの項目（なければ null）
  final WordDictEntry? entry;

  /// 変化した形のときの元の形（例：ran → run、children → child）
  final String? baseForm;

  /// 元の形の項目
  final WordDictEntry? baseEntry;

  /// 見出し語で始まる熟語・成句
  final List<DictPhrase> phrases;

  bool get found => entry != null || baseEntry != null || phrases.isNotEmpty;
}

/// 英和辞典の全体
class WordDictionary {
  WordDictionary._(this._raw, this._phraseKeys);

  /// 見出し語（小文字）→ 生の意味
  final Map<String, String> _raw;

  /// 2語以上の見出し語（小文字、並べたもの）と元の見出し
  final List<(String, String)> _phraseKeys;

  int get length => _raw.length;

  /// 展開した辞書の文字から作る
  static WordDictionary fromText(String text) {
    final raw = <String, String>{};
    final phrases = <(String, String)>[];
    for (final line in text.split('\n')) {
      final i = line.indexOf('\t');
      if (i <= 0) continue;
      final head = line.substring(0, i);
      final meaning = line.substring(i + 1).trim();
      for (final w in head.split(',')) {
        final word = w.trim();
        if (word.isEmpty) continue;
        final key = word.toLowerCase();
        raw[key] = raw.containsKey(key) ? '${raw[key]} / $meaning' : meaning;
        if (key.contains(' ')) phrases.add((key, word));
      }
    }
    phrases.sort((a, b) => a.$1.compareTo(b.$1));
    return WordDictionary._(raw, phrases);
  }

  /// 見出し語そのものの生の意味
  String? rawOf(String word) => _raw[word.trim().toLowerCase()];

  /// 1語（または熟語）を引く
  WordLookup lookup(String term, {int maxPhrases = 40}) {
    final q = _clean(term);
    if (q.isEmpty) return WordLookup(query: term, entry: null);
    final raw = _raw[q];
    final entry = raw == null ? null : WordDictEntry.parse(q, raw);
    // 「goの過去」「childの複数形」のような項目は、元の形も引く
    String? base = entry == null ? null : formOf(entry);
    if (entry == null) {
      for (final b in baseForms(q)) {
        if (_raw.containsKey(b)) {
          base = b;
          break;
        }
      }
    }
    final baseRaw = base == null ? null : _raw[base];
    return WordLookup(
      query: term,
      entry: entry,
      baseForm: baseRaw == null ? null : base,
      baseEntry: baseRaw == null ? null : WordDictEntry.parse(base!, baseRaw),
      phrases: phrasesOf(base ?? q, limit: maxPhrases),
    );
  }

  /// 「goの過去」のように、ほかの語の変化した形だけを説明している項目なら、その元の形
  static String? formOf(WordDictEntry e) {
    if (e.senses.isEmpty || e.senses.length > 2) return null;
    final m = RegExp(
      r'^([A-Za-z][A-Za-z\-]*)の(複数|過去|現在分詞|三人称|比較級|最上級)',
    ).firstMatch(e.senses.first.text.trim());
    final b = m?[1]?.toLowerCase();
    return b == null || b == e.word.toLowerCase() ? null : b;
  }

  /// [word] で始まる熟語（take → take after, take off ...）
  List<DictPhrase> phrasesOf(String word, {int limit = 40}) {
    final prefix = '${word.toLowerCase()} ';
    var lo = 0, hi = _phraseKeys.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_phraseKeys[mid].$1.compareTo(prefix) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final out = <DictPhrase>[];
    for (var i = lo; i < _phraseKeys.length && out.length < limit; i++) {
      final (key, word) = _phraseKeys[i];
      if (!key.startsWith(prefix)) break;
      out.add(DictPhrase(word, _raw[key]!));
    }
    return out;
  }

  /// 引く前に、記号や「～」「A」などを取りのぞく
  static String _clean(String term) => term
      .toLowerCase()
      .replaceAll(RegExp(r'[（(][^）)]*[）)]'), '')
      .replaceAll(RegExp(r'[～~〜]'), '')
      .replaceAll(RegExp(r'[^a-z0-9\s\-\x27.]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// 変化した形から考えられる元の形（よく使う規則と、主な不規則動詞）
  static List<String> baseForms(String w) {
    final out = <String>[];
    void add(String s) {
      if (s.length >= 2 && s != w && !out.contains(s)) out.add(s);
    }

    final irr = irregular[w];
    if (irr != null) add(irr);
    if (w.endsWith('ies')) add('${w.substring(0, w.length - 3)}y');
    if (w.endsWith('ied')) add('${w.substring(0, w.length - 3)}y');
    if (w.endsWith('es')) add(w.substring(0, w.length - 2));
    if (w.endsWith('s') && !w.endsWith('ss')) add(w.substring(0, w.length - 1));
    if (w.endsWith('ed')) {
      final stem = w.substring(0, w.length - 2);
      add(stem);
      add('${stem}e');
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        add(stem.substring(0, stem.length - 1));
      }
    }
    if (w.endsWith('ing')) {
      final stem = w.substring(0, w.length - 3);
      add(stem);
      add('${stem}e');
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        add(stem.substring(0, stem.length - 1));
      }
      if (stem.endsWith('y')) add('${stem.substring(0, stem.length - 1)}ie');
    }
    if (w.endsWith('er') || w.endsWith('est')) {
      final stem = w.substring(0, w.length - (w.endsWith('er') ? 2 : 3));
      add(stem);
      add('${stem}e');
      if (stem.endsWith('i')) add('${stem.substring(0, stem.length - 1)}y');
      if (stem.length > 2 && stem[stem.length - 1] == stem[stem.length - 2]) {
        add(stem.substring(0, stem.length - 1));
      }
    }
    if (w.endsWith('ly')) {
      add(w.substring(0, w.length - 2));
      if (w.endsWith('ily')) add('${w.substring(0, w.length - 3)}y');
    }
    return out;
  }

  static const irregular = {
    'was': 'be',
    'were': 'be',
    'been': 'be',
    'is': 'be',
    'are': 'be',
    'am': 'be',
    'had': 'have',
    'has': 'have',
    'did': 'do',
    'done': 'do',
    'does': 'do',
    'went': 'go',
    'gone': 'go',
    'came': 'come',
    'saw': 'see',
    'seen': 'see',
    'took': 'take',
    'taken': 'take',
    'gave': 'give',
    'given': 'give',
    'made': 'make',
    'got': 'get',
    'gotten': 'get',
    'knew': 'know',
    'known': 'know',
    'thought': 'think',
    'told': 'tell',
    'said': 'say',
    'found': 'find',
    'ran': 'run',
    'began': 'begin',
    'begun': 'begin',
    'wrote': 'write',
    'written': 'write',
    'spoke': 'speak',
    'spoken': 'speak',
    'broke': 'break',
    'broken': 'break',
    'chose': 'choose',
    'chosen': 'choose',
    'ate': 'eat',
    'eaten': 'eat',
    'fell': 'fall',
    'fallen': 'fall',
    'felt': 'feel',
    'left': 'leave',
    'kept': 'keep',
    'brought': 'bring',
    'bought': 'buy',
    'caught': 'catch',
    'taught': 'teach',
    'fought': 'fight',
    'sought': 'seek',
    'held': 'hold',
    'stood': 'stand',
    'understood': 'understand',
    'lost': 'lose',
    'meant': 'mean',
    'met': 'meet',
    'paid': 'pay',
    'sent': 'send',
    'spent': 'spend',
    'built': 'build',
    'lent': 'lend',
    'led': 'lead',
    'fed': 'feed',
    'fled': 'flee',
    'sold': 'sell',
    'slept': 'sleep',
    'sat': 'sit',
    'won': 'win',
    'drew': 'draw',
    'drawn': 'draw',
    'drove': 'drive',
    'driven': 'drive',
    'rode': 'ride',
    'ridden': 'ride',
    'rose': 'rise',
    'risen': 'rise',
    'grew': 'grow',
    'grown': 'grow',
    'threw': 'throw',
    'thrown': 'throw',
    'flew': 'fly',
    'flown': 'fly',
    'wore': 'wear',
    'worn': 'wear',
    'bore': 'bear',
    'born': 'bear',
    'borne': 'bear',
    'tore': 'tear',
    'torn': 'tear',
    'swore': 'swear',
    'sworn': 'swear',
    'forgot': 'forget',
    'forgotten': 'forget',
    'forgave': 'forgive',
    'forgiven': 'forgive',
    'hid': 'hide',
    'hidden': 'hide',
    'bit': 'bite',
    'bitten': 'bite',
    'shook': 'shake',
    'shaken': 'shake',
    'woke': 'wake',
    'woken': 'wake',
    'lay': 'lie',
    'lain': 'lie',
    'laid': 'lay',
    'sang': 'sing',
    'sung': 'sing',
    'swam': 'swim',
    'swum': 'swim',
    'drank': 'drink',
    'drunk': 'drink',
    'rang': 'ring',
    'rung': 'ring',
    'sank': 'sink',
    'sunk': 'sink',
    'struck': 'strike',
    'stuck': 'stick',
    'hung': 'hang',
    'dug': 'dig',
    'shot': 'shoot',
    'shone': 'shine',
    'children': 'child',
    'men': 'man',
    'women': 'woman',
    'feet': 'foot',
    'teeth': 'tooth',
    'mice': 'mouse',
    'geese': 'goose',
    'people': 'person',
    'better': 'good',
    'best': 'good',
    'worse': 'bad',
    'worst': 'bad',
    'less': 'little',
    'least': 'little',
    'more': 'many',
    'most': 'many',
    'further': 'far',
    'farther': 'far',
  };
}
