import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/edition.dart';
import '../app/theme.dart';
import '../art/paper.dart';
import 'word_dict_loader.dart';

/// 1語のくわしい意味のページ。
///
/// 単語帳の意味・覚え方・例文に加えて、英和辞典（EJDict-hand）の語義を品詞ごとに、
/// 変化した形なら元の形の意味も、同じ単語帳の関連する語もいっしょに見せる
class WordDetailScreen extends StatefulWidget {
  const WordDetailScreen({
    super.key,
    required this.card,
    this.meaning,
    this.related = const [],
    this.speak,
    this.onEdit,
    this.onOpenRelated,
    this.isFavorite,
    this.onToggleFavorite,
  });

  /// お気に入りか（null ならお気に入りのボタンを出さない）
  final bool Function()? isFavorite;
  final Future<void> Function()? onToggleFavorite;

  final VocabCard card;

  /// 単語帳での意味（省略すると card.meaning）
  final String? meaning;

  /// 同じ単語帳の、この語を含む・この語に含まれる語
  final List<VocabCard> related;

  /// 読み上げ（null なら読み上げボタンを出さない）
  final void Function(String text)? speak;

  /// 発音記号・例文を書きかえる（null なら出さない）。書きかえた後の card を返す
  final Future<VocabCard?> Function()? onEdit;

  final void Function(VocabCard c)? onOpenRelated;

  /// 同じ単語帳から関連する語を探す（同じ語を含む熟語など。多すぎないように）
  static List<VocabCard> relatedIn(List<VocabCard> cards, VocabCard c) {
    final words = _words(c.term);
    if (words.isEmpty) return const [];
    final out = <VocabCard>[];
    for (final x in cards) {
      if (x.id == c.id || x.term.toLowerCase() == c.term.toLowerCase()) {
        continue;
      }
      final w = _words(x.term);
      final share = words.length == 1
          ? w.contains(words.first)
          : (w.length == 1 && words.contains(w.first));
      if (share && (_isPhrase(x.term) || _isPhrase(c.term))) out.add(x);
      if (out.length >= 20) break;
    }
    return out;
  }

  static bool _isPhrase(String term) => term.trim().contains(' ');

  static List<String> _words(String term) => [
    for (final w in term.toLowerCase().split(RegExp(r'[^a-z\x27\-]+')))
      if (w.length >= 2 && !_stop.contains(w)) w,
  ];

  static const _stop = {
    'a',
    'an',
    'the',
    'of',
    'to',
    'in',
    'on',
    'at',
    'for',
    'with',
    'by',
    'one',
    'one\x27s',
    'oneself',
    'someone',
    'something',
    'sb',
    'sth',
    'be',
    'and',
    'or',
    'as',
    'from',
    'up',
    'out',
    'off',
    'into',
    'about',
  };

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

enum _DictState { loading, missing, downloading, error, ready }

class _WordDetailScreenState extends State<WordDetailScreen> {
  late VocabCard _card = widget.card;
  _DictState _state = _DictState.loading;
  WordLookup? _lookup;
  double? _rate;

  /// 品詞ごとに「もっと見る」を開いたか
  final Set<String> _open = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = WordDictLoader.loaded ?? await WordDictLoader.fromDevice();
    if (!mounted) return;
    if (d != null) return _use(d);
    setState(() => _state = _DictState.missing);
    // Light 以外は、はじめての1回だけ自動で取ってくる（約2MB）
    if (!lightEdition) _download();
  }

  void _use(WordDictionary d) => setState(() {
    _lookup = d.lookup(_card.term);
    _state = _DictState.ready;
  });

  Future<void> _download() async {
    setState(() {
      _state = _DictState.downloading;
      _rate = null;
    });
    try {
      final d = await WordDictLoader.download(
        progress: (got, total) {
          if (!mounted || total == null || total <= 0) return;
          setState(() => _rate = got / total);
        },
      );
      if (mounted) _use(d);
    } catch (_) {
      if (mounted) setState(() => _state = _DictState.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _card;
    return Scaffold(
      appBar: AppBar(
        title: Text(c.term, style: serif(18)),
        actions: [
          if (widget.isFavorite != null && widget.onToggleFavorite != null)
            IconButton(
              key: const ValueKey('word-detail-fav'),
              tooltip: widget.isFavorite!() ? 'お気に入りから外す' : 'お気に入りに登録',
              icon: Icon(
                widget.isFavorite!() ? Icons.star : Icons.star_border,
                color: widget.isFavorite!() ? const Color(0xFFE0A93B) : null,
              ),
              onPressed: () async {
                await widget.onToggleFavorite!();
                if (mounted) setState(() {});
              },
            ),
          if (widget.onEdit != null)
            IconButton(
              key: const ValueKey('word-edit'),
              tooltip: '発音記号・例文を書きかえる',
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final n = await widget.onEdit!();
                if (n != null && mounted) setState(() => _card = n);
              },
            ),
        ],
      ),
      body: NotebookPaper(
        child: ListView(
          key: const ValueKey('word-detail'),
          padding: const EdgeInsets.fromLTRB(40, 16, 16, 32),
          children: [
            _head(c),
            const SizedBox(height: 12),
            _section('この単語帳の意味', [
              Text(
                widget.meaning ?? c.meaning,
                style: const TextStyle(fontSize: 16, height: 1.6),
              ),
              if (c.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                _box(
                  '覚え方・使い分け',
                  Text(c.note, style: const TextStyle(height: 1.5)),
                ),
              ],
            ]),
            if (_examples(c).isNotEmpty)
              _section('例文', [for (final x in _examples(c)) _example(x)]),
            _section('辞書でくわしく', _dict()),
            if (widget.related.isNotEmpty)
              _section('同じ単語帳の関連する語', [
                for (final r in widget.related) _relatedRow(r),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _head(VocabCard c) {
    final pron = c.pron.isNotEmpty
        ? c.pron
        : (_lookup?.entry?.pron ?? _lookup?.baseEntry?.pron ?? '');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Text(
            c.term,
            key: const ValueKey('word-term'),
            style: serif(c.term.length > 14 ? 24 : 32),
          ),
        ),
        if (pron.isNotEmpty) ...[
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              pron.startsWith('/') ? pron : '/$pron/',
              style: TextStyle(color: TsuzuriColors.inkSoft, fontSize: 15),
            ),
          ),
        ],
        if (widget.speak != null)
          IconButton(
            tooltip: '発音を聞く',
            icon: const Icon(Icons.volume_up),
            onPressed: () => widget.speak!(c.term),
          ),
      ],
    );
  }

  List<VocabExample> _examples(VocabCard c) {
    final out = <VocabExample>[];
    if (c.example.isNotEmpty) {
      out.add(VocabExample(sense: '', en: c.example, ja: c.exampleJa));
    }
    for (final x in c.examples) {
      if (x.en.isNotEmpty && x.en != c.example) out.add(x);
    }
    return out;
  }

  Widget _example(VocabExample x) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (x.sense.isNotEmpty)
          Text(
            '「${x.sense}」の例',
            style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                x.en,
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  height: 1.5,
                ),
              ),
            ),
            if (widget.speak != null)
              IconButton(
                tooltip: '例文を聞く',
                icon: const Icon(Icons.volume_up, size: 20),
                onPressed: () => widget.speak!(x.en),
              ),
          ],
        ),
        if (x.ja.isNotEmpty)
          Text(
            x.ja,
            style: TextStyle(color: TsuzuriColors.inkSoft, fontSize: 13),
          ),
      ],
    ),
  );

  List<Widget> _dict() {
    switch (_state) {
      case _DictState.loading:
        return [const LinearProgressIndicator()];
      case _DictState.downloading:
        return [
          Text(
            '英和辞典を読みこんでいます（はじめの1回だけ・約2MB）',
            style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: _rate),
        ];
      case _DictState.missing:
      case _DictState.error:
        return [
          Text(
            _state == _DictState.error
                ? '辞書を取ってこられませんでした。ネットにつながる場所で、もう一度ためしてください。'
                : '品詞ごとの語義・語法・関連する言葉を、英和辞典で見られます。'
                      'はじめの1回だけ辞書（約2MB）を読みこみます。',
            style: const TextStyle(fontSize: 13, height: 1.5),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const ValueKey('word-dict-download'),
              onPressed: _download,
              icon: const Icon(Icons.download),
              label: const Text('辞書を読みこむ'),
            ),
          ),
        ];
      case _DictState.ready:
        final l = _lookup!;
        if (!l.found) {
          return [
            Text(
              '英和辞典に「${_card.term}」は見つかりませんでした。',
              key: const ValueKey('word-dict-none'),
              style: TextStyle(color: TsuzuriColors.inkSoft),
            ),
            _credit(),
          ];
        }
        return [
          if (l.entry != null) ..._entry(l.entry!),
          if (l.baseEntry != null) ...[
            if (l.entry != null) const SizedBox(height: 12),
            _box(
              '元の形',
              Text(
                '「${_card.term}」は ${l.baseForm} の変化した形です。'
                '${l.entry == null ? '' : 'ここからは ${l.baseForm} の意味です。'}',
                key: const ValueKey('word-dict-base'),
                style: const TextStyle(height: 1.5),
              ),
            ),
            const SizedBox(height: 8),
            Text(l.baseForm!, style: serif(20)),
            ..._entry(l.baseEntry!),
          ],
          if (l.phrases.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('この語を使った言葉', style: serif(15)),
            const SizedBox(height: 4),
            for (final p in l.phrases)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: p.phrase,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: '　${p.short}'),
                    ],
                  ),
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
          ],
          _credit(),
        ];
    }
  }

  List<Widget> _entry(WordDictEntry e) {
    const shown = 8;
    return [
      for (final g in e.groups) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: TsuzuriColors.accent.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            g.pos,
            key: ValueKey('word-pos-${e.word}-${g.pos}'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        const SizedBox(height: 4),
        for (final (i, s) in g.senses.indexed)
          if (i < shown || _open.contains('${e.word}/${g.pos}'))
            _sense(i + 1, s),
        if (g.senses.length > shown && !_open.contains('${e.word}/${g.pos}'))
          TextButton(
            onPressed: () => setState(() => _open.add('${e.word}/${g.pos}')),
            child: Text('${g.pos}の意味をすべて見る（あと${g.senses.length - shown}）'),
          ),
      ],
    ];
  }

  Widget _sense(int n, DictSense s) => Padding(
    padding: const EdgeInsets.only(bottom: 6, left: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          child: Text(
            '$n',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: TsuzuriColors.inkSoft,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    for (final l in s.labels)
                      TextSpan(
                        text: '［$l］',
                        style: TextStyle(
                          fontSize: 11,
                          color: TsuzuriColors.inkSoft,
                        ),
                      ),
                    for (final sp in s.spans)
                      TextSpan(
                        text: sp.text,
                        style: sp.strong
                            ? TextStyle(
                                fontWeight: FontWeight.w800,
                                color: TsuzuriColors.ink,
                              )
                            : null,
                      ),
                  ],
                ),
                style: const TextStyle(fontSize: 14, height: 1.5),
              ),
              if (s.patterns.isNotEmpty)
                Text(
                  '語法：${s.patterns.map(_pattern).join('　')}',
                  style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  /// 「+名+from+名」→「～ from 名詞」のように読みやすく
  static String _pattern(String p) => p
      .split('+')
      .where((s) => s.trim().isNotEmpty)
      .map(
        (s) => switch (s.trim()) {
          '名' => '名詞',
          '動' => '動詞',
          '形' => '形容詞',
          '副' => '副詞',
          'do' => '動詞の原形',
          'to do' => 'to 不定詞',
          'doing' => '-ing',
          final t => t,
        },
      )
      .join(' + ');

  Widget _credit() => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      '辞書：EJDict-hand（パブリックドメイン）。太字はよく使う意味です。',
      style: TextStyle(fontSize: 10, color: TsuzuriColors.inkSoft),
    ),
  );

  Widget _relatedRow(VocabCard r) => InkWell(
    onTap: widget.onOpenRelated == null ? null : () => widget.onOpenRelated!(r),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(r.term, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              r.meaning,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
            ),
          ),
          if (widget.onOpenRelated != null)
            Icon(Icons.chevron_right, color: TsuzuriColors.inkSoft),
        ],
      ),
    ),
  );

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: serif(17)),
        const Divider(height: 10),
        ...children,
      ],
    ),
  );

  Widget _box(String label, Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: TsuzuriColors.card,
      border: Border.all(color: TsuzuriColors.kraft),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: TsuzuriColors.inkSoft,
          ),
        ),
        const SizedBox(height: 4),
        child,
      ],
    ),
  );
}
