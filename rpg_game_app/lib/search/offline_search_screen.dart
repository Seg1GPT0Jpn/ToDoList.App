import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/services.dart';
import '../app/theme.dart';
import '../art/paper.dart';
import '../meta/question_library_screen.dart';
import '../study/school_exam_store.dart';
import 'offline_pack.dart';

/// 教科の色
Color subjectColor(String s) => switch (s) {
  '国語' => const Color(0xFFC0504D),
  '数学' => const Color(0xFF2F6FB5),
  '英語' => const Color(0xFF7A5CFF),
  '理科' => const Color(0xFF2E8B57),
  '社会' => const Color(0xFFB8860B),
  '情報' => const Color(0xFF00838F),
  '音楽' => const Color(0xFFD81B60),
  '美術' => const Color(0xFFEF6C00),
  '保健体育' => const Color(0xFF5D4037),
  _ => const Color(0xFF6B6259),
};

/// 教科のしるし
class SubjectBadge extends StatelessWidget {
  const SubjectBadge(this.subject, {super.key});
  final String subject;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(right: 4),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: subjectColor(subject),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      subject,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

String _mb(int bytes) => '${(bytes / 1024 / 1024).toStringAsFixed(1)}MB';

/// オフライン検索：辞書・百科事典・英和辞典・問題集から探す、6か国語の翻訳。
///
/// データは、ネットにつながる場所で一度だけダウンロードして端末に置く。そのあとは、
/// 学校の Wi-Fi が使えなくても、機内モードでも使える
class OfflineSearchScreen extends StatefulWidget {
  const OfflineSearchScreen({super.key, this.pack});

  /// テスト用（ふだんは端末に合った置き場所を使う）
  final OfflinePack? pack;

  @override
  State<OfflineSearchScreen> createState() => _OfflineSearchScreenState();
}

class _OfflineSearchScreenState extends State<OfflineSearchScreen> {
  late final OfflinePack _pack = widget.pack ?? OfflinePack();
  final _query = TextEditingController();
  final _focus = FocusNode();

  OfflineIndex? _index;
  ({bool basic, bool full})? _installed;
  PackManifest? _remote;
  String? _error;
  PackProgress? _progress;
  double? _loadRate;
  var _cancel = false;

  /// 0：検索、1：翻訳
  var _mode = 0;
  String? _subject;
  Timer? _debounce;
  String _shown = '';

  static const _historyKey = 'offline_search_history';

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  @override
  void dispose() {
    _cancel = true;
    _debounce?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final inst = await _pack.installed();
    if (!mounted) return;
    setState(() => _installed = inst);
    if (inst.basic) {
      await _open();
    } else {
      await _checkRemote();
    }
  }

  Future<void> _checkRemote() async {
    try {
      final m = await _pack.remoteManifest();
      if (mounted) setState(() => _remote = m);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'いまはネットにつながっていないようです。'
              '家などのつながる場所で開くと、データをダウンロードできます。',
        );
      }
    }
  }

  Future<void> _open() async {
    final index = await _pack.load(
      progress: (r) {
        if (mounted) setState(() => _loadRate = r);
      },
    );
    if (!mounted) return;
    setState(() {
      _index = index;
      _loadRate = null;
    });
    if (_query.text.isNotEmpty) _search();
  }

  Future<void> _download({bool full = false}) async {
    PackManifest? m = _remote;
    if (m == null) {
      try {
        m = await _pack.remoteManifest();
      } catch (_) {
        if (mounted) setState(() => _error = 'ネットにつながっていないようです。');
        return;
      }
    }
    _cancel = false;
    setState(() {
      _error = null;
      _progress = const PackProgress(0, 1, '');
    });
    try {
      await _pack.install(
        m,
        full: full,
        progress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        cancelled: () => _cancel,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'ダウンロードがとちゅうで止まりました。もう一度おすと、つづきから始めます。');
      }
    }
    if (!mounted) return;
    setState(() => _progress = null);
    final inst = await _pack.installed();
    if (!mounted) return;
    setState(() {
      _installed = inst;
      _index = null;
    });
    if (inst.basic) await _open();
  }

  void _changed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _search);
  }

  void _search() {
    if (!mounted) return;
    setState(() => _shown = _query.text.trim());
  }

  Future<void> _remember(String q) async {
    if (q.isEmpty) return;
    final prefs = RpgServices.of(context).personalBooks.prefs;
    final list = <String>{
      q,
      ...?prefs.getStringList(_historyKey),
    }.take(12).toList();
    await prefs.setStringList(_historyKey, list);
  }

  void _go(String q) {
    _query.text = q;
    _search();
    unawaited(_remember(q));
  }

  @override
  Widget build(BuildContext context) {
    final inst = _installed;
    return Scaffold(
      appBar: AppBar(
        title: Text('オフライン検索', style: serif(18)),
        actions: [
          if (inst?.basic ?? false)
            PopupMenuButton<String>(
              key: const ValueKey('search-menu'),
              onSelected: (v) async {
                if (v == 'full') {
                  await _checkRemote();
                  await _download(full: true);
                } else if (v == 'update') {
                  await _checkRemote();
                  if (_remote != null) await _download();
                } else if (v == 'remove') {
                  await _pack.remove();
                  if (mounted) {
                    setState(() {
                      _index = null;
                      _installed = (basic: false, full: false);
                    });
                  }
                  await _checkRemote();
                }
              },
              itemBuilder: (_) => [
                if (!(inst?.full ?? false))
                  const PopupMenuItem(
                    value: 'full',
                    child: Text('すべての記事の見出しも入れる'),
                  ),
                const PopupMenuItem(value: 'update', child: Text('データを新しくする')),
                const PopupMenuItem(value: 'remove', child: Text('データを消す')),
              ],
            ),
        ],
      ),
      body: NotebookPaper(
        child: inst == null
            ? const Center(child: CircularProgressIndicator())
            : !inst.basic || _progress != null
            ? _setup()
            : _index == null
            ? _loading()
            : _main(),
      ),
    );
  }

  Widget _loading() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('データを読みこんでいます…'),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: _loadRate),
        ],
      ),
    ),
  );

  /// はじめて使うとき：データのダウンロード
  Widget _setup() {
    final m = _remote;
    final p = _progress;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 32),
      children: [
        Text('ネットがなくても使える検索', style: serif(20)),
        const SizedBox(height: 8),
        const Text(
          '辞書（国語・漢字・外国語）、百科事典、英和辞典を、この端末の中に入れて使います。'
          '学校の Wi-Fi がつながらなくても、機内モードでも探せます。'
          'はじめに一度だけ、家などのつながる場所でダウンロードしてください。',
          style: TextStyle(height: 1.6),
        ),
        const SizedBox(height: 16),
        if (p != null) ...[
          Text(
            'ダウンロード中… ${_mb(p.done)} / ${_mb(p.total)}',
            key: const ValueKey('search-progress'),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: p.rate, minHeight: 10),
          const SizedBox(height: 8),
          const Text(
            '画面を閉じても、次に開いたときに、つづきから始めます。',
            style: TextStyle(fontSize: 12),
          ),
          TextButton(
            onPressed: () => setState(() => _cancel = true),
            child: const Text('とめる'),
          ),
        ] else if (m != null) ...[
          FilledButton.icon(
            key: const ValueKey('search-download'),
            onPressed: _download,
            icon: const Icon(Icons.download),
            label: Text('ダウンロードする（${_mb(m.basicBytes)}）'),
          ),
          const SizedBox(height: 8),
          Text(
            '百科事典 ${m.counts['wiki'] ?? 0}記事・辞書 ${m.counts['wikt'] ?? 0}語・'
            '英和辞典 ${m.counts['dict'] ?? 0}語',
            style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
          ),
          if (m.full.isNotEmpty)
            Text(
              'あとで「すべての記事の見出し」（${m.counts['more'] ?? 0}記事・${_mb(m.fullBytes)}）も入れられます。',
              style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
            ),
        ] else if (_error == null)
          const Center(child: CircularProgressIndicator()),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            key: const ValueKey('search-error'),
            style: const TextStyle(color: TsuzuriColors.wrong),
          ),
          TextButton(
            onPressed: () {
              setState(() => _error = null);
              if (_remote == null) {
                unawaited(_checkRemote());
              } else {
                unawaited(_download());
              }
            },
            child: const Text('もう一度'),
          ),
        ],
        const SizedBox(height: 24),
        const _Sources(),
      ],
    );
  }

  Widget _main() {
    final index = _index!;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
          child: Column(
            children: [
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    icon: Icon(Icons.search),
                    label: Text('検索'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: Icon(Icons.translate),
                    label: Text('翻訳'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (v) => setState(() => _mode = v.first),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('search-field'),
                controller: _query,
                focusNode: _focus,
                textInputAction: TextInputAction.search,
                maxLines: _mode == 1 ? 3 : 1,
                minLines: 1,
                decoration: InputDecoration(
                  hintText: _mode == 0
                      ? 'ことば・人・できごと・英単語など'
                      : '訳したいことば・文（日・英・仏・伊・中・韓）',
                  prefixIcon: Icon(_mode == 0 ? Icons.search : Icons.translate),
                  suffixIcon: _query.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _query.clear();
                            _search();
                          },
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: _changed,
                onSubmitted: (q) {
                  _search();
                  unawaited(_remember(q.trim()));
                },
              ),
              if (_mode == 0)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final s in [null, ...searchSubjects])
                        Padding(
                          padding: const EdgeInsets.only(right: 4, top: 4),
                          child: ChoiceChip(
                            key: ValueKey('search-subject-${s ?? 'all'}'),
                            label: Text(s ?? 'すべて'),
                            selected: _subject == s,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) => setState(() => _subject = s),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _shown.isEmpty
              ? _home(index)
              : _mode == 0
              ? _SearchResults(
                  key: ValueKey('r-$_shown-$_subject'),
                  index: index,
                  query: _shown,
                  subject: _subject,
                  onWord: _go,
                )
              : _TranslateResults(
                  key: ValueKey('t-$_shown'),
                  index: index,
                  text: _shown,
                  onWord: _go,
                ),
        ),
      ],
    );
  }

  /// 何も打っていないとき：最近さがしたことば・入っているデータ
  Widget _home(OfflineIndex index) {
    final prefs = RpgServices.of(context).personalBooks.prefs;
    final history = prefs.getStringList(_historyKey) ?? const <String>[];
    final inst = _installed!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 16, 32),
      children: [
        if (history.isNotEmpty) ...[
          Text('最近さがしたことば', style: serif(14)),
          Wrap(
            spacing: 6,
            children: [
              for (final h in history)
                ActionChip(label: Text(h), onPressed: () => _go(h)),
            ],
          ),
          const SizedBox(height: 16),
        ],
        Text('入っているデータ', style: serif(14)),
        const SizedBox(height: 4),
        Text(
          '百科事典 ${index.wikiCount}記事'
          '${inst.full ? '（＋すべての記事の見出し）' : ''}・'
          '辞書 ${index.wiktCount}語・英和辞典 ${index.dictCount}語',
          key: const ValueKey('search-counts'),
        ),
        if (!inst.full)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              key: const ValueKey('search-full'),
              onPressed: () async {
                await _checkRemote();
                await _download(full: true);
              },
              icon: const Icon(Icons.library_add),
              label: const Text('すべての記事の見出しも入れる（ネットが必要）'),
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          '・空白で区切ると、すべてのことばをふくむものを探します（例：植物 細胞）\n'
          '・ひらがな・カタカナ・英語の題名でも探せます\n'
          '・教科を選ぶと、その教科の記事だけにしぼれます\n'
          '・「翻訳」では、日本語・英語・フランス語・イタリア語・中国語・韓国語のことばを訳します',
          style: TextStyle(fontSize: 12, height: 1.7),
        ),
        const SizedBox(height: 24),
        const _Sources(),
      ],
    );
  }
}

/// データの出どころ（ライセンス）
class _Sources extends StatelessWidget {
  const _Sources();

  @override
  Widget build(BuildContext context) => Text(
    'データの出どころ\n'
    '・百科事典：ウィキペディア日本語版（CC BY-SA 4.0）。記事の冒頭・別名・読み・外国語の題名・出典のリンク\n'
    '・辞書：ウィクショナリー日本語版（CC BY-SA 4.0）\n'
    '・英和辞典：EJDict-hand（パブリックドメイン）\n'
    '・一次資料：日本国憲法（e-Gov 法令検索・デジタル庁）、元素のデータ（PubChem）、物理定数（NIST CODATA 2022）\n'
    '百科事典は二次的な情報です。大事なことは、記事の「出典（一次情報）」もたしかめましょう。',
    style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft, height: 1.6),
  );
}

/// 検索の結果
class _SearchResults extends StatefulWidget {
  const _SearchResults({
    super.key,
    required this.index,
    required this.query,
    required this.subject,
    required this.onWord,
  });

  final OfflineIndex index;
  final String query;
  final String? subject;
  final void Function(String) onWord;

  @override
  State<_SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<_SearchResults> {
  late final List<WikiHit> _wiki = widget.index.searchWiki(
    widget.query,
    subject: widget.subject,
  );
  late final List<WiktHit> _wikt = widget.subject == null
      ? widget.index.searchWikt(widget.query)
      : const [];
  late final List<DocHit> _docs = widget.index.searchDocs(
    widget.query,
    subject: widget.subject,
  );
  late final List<DictHit> _dict = widget.subject == null
      ? widget.index.searchDict(widget.query, limit: 10)
      : const [];
  List<WikiHit> _more = const [];
  List<QuizQuestion> _questions = const [];
  var _allWikt = false;

  /// 問題集（教科ごと）は、一度読んだら使いまわす
  static List<QuestionSet>? _sets;
  static Future<List<QuestionSet>>? _setsLoading;

  @override
  void initState() {
    super.initState();
    unawaited(_loadMore());
    unawaited(_loadQuestions());
  }

  Future<void> _loadMore() async {
    if (widget.subject != null) return;
    final m = await widget.index.searchMore(widget.query);
    if (!mounted) return;
    final have = {for (final h in _wiki) h.entry.title};
    setState(
      () => _more = [
        for (final h in m)
          if (!have.contains(h.entry.title)) h,
      ],
    );
  }

  Future<List<QuestionSet>> _allSets() async {
    final services = RpgServices.of(context);
    final school = SchoolExamStore.of(services.personalBooks).unlocked;
    final out = <QuestionSet>[];
    for (final (world, _, _) in QuestionLibraryScreen.subjects) {
      final ids = [
        for (final id in (await RpgServices.questionSetsOf(world)).keys)
          if (school || !id.contains('_shonan_')) id,
      ];
      for (final id in ids) {
        final s = await services.questions.load(id);
        if (s != null) out.add(s);
      }
    }
    return out;
  }

  Future<void> _loadQuestions() async {
    if (widget.query.trim().length < 2) return;
    try {
      final sets = _sets ??= await (_setsLoading ??= _allSets());
      final hits = <QuizQuestion>[];
      for (final s in sets) {
        for (final q in s.questions) {
          if (QuestionAnswerText.matches(q, widget.query.trim())) hits.add(q);
          if (hits.length >= 10) break;
        }
        if (hits.length >= 10) break;
      }
      if (mounted) setState(() => _questions = hits);
    } catch (_) {
      // 問題集が読めない環境（テストなど）では出さない
    }
  }

  @override
  Widget build(BuildContext context) {
    final wikt = _allWikt ? _wikt : _wikt.take(4).toList();
    final nothing =
        _docs.isEmpty &&
        _wiki.isEmpty &&
        _wikt.isEmpty &&
        _dict.isEmpty &&
        _more.isEmpty &&
        _questions.isEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 12, 32),
      children: [
        if (nothing)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              '「${widget.query}」は見つかりませんでした。ことばを短くしたり、ひらがなにしたりしてみてください。',
              key: const ValueKey('search-none'),
            ),
          ),
        if (_docs.isNotEmpty) ...[
          _head('一次資料（公的な機関のデータ）', Icons.verified, _docs.length),
          for (final h in _docs) _DocTile(h.entry),
        ],
        if (wikt.isNotEmpty) ...[
          _head('辞書', Icons.menu_book, _wikt.length),
          for (final h in wikt)
            _WiktTile(
              entry: h.entry,
              index: widget.index,
              onWord: widget.onWord,
            ),
          if (!_allWikt && _wikt.length > 4)
            TextButton(
              onPressed: () => setState(() => _allWikt = true),
              child: Text('辞書をもっと見る（${_wikt.length}）'),
            ),
        ],
        if (_wiki.isNotEmpty || _more.isNotEmpty) ...[
          _head('百科事典', Icons.public, _wiki.length + _more.length),
          for (final h in [..._wiki.take(30), ..._more])
            _WikiTile(hit: h, index: widget.index, onWord: widget.onWord),
        ],
        if (_dict.isNotEmpty) ...[
          _head('英和辞典', Icons.translate, _dict.length),
          for (final h in _dict.take(8))
            ListTile(
              dense: true,
              title: Text(
                h.entry.word,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(h.entry.meaning, maxLines: 3),
              onTap: () => widget.onWord(h.entry.spellings.first),
            ),
        ],
        if (_questions.isNotEmpty) ...[
          _head('問題集・解説（このアプリの問題）', Icons.quiz, _questions.length),
          for (final q in _questions) _QuestionTile(q),
        ],
      ],
    );
  }

  Widget _head(String t, IconData icon, int n) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 2),
    child: Row(
      children: [
        Icon(icon, size: 18, color: TsuzuriColors.accent),
        const SizedBox(width: 6),
        Text(t, style: serif(15)),
        const SizedBox(width: 6),
        Text(
          '$n件',
          style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
        ),
      ],
    ),
  );
}

/// 一次資料の1項目（一覧）
class _DocTile extends StatelessWidget {
  const _DocTile(this.entry);
  final DocEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => _DocPage(e))),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (final s in e.subjects) SubjectBadge(s),
                  Flexible(
                    child: Text(
                      '${e.doc}　${e.heading}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                e.lines.take(2).join(' '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
              Text(
                '出典：${e.source}',
                style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一次資料の項目（全文）
class _DocPage extends StatelessWidget {
  const _DocPage(this.entry);
  final DocEntry entry;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Scaffold(
      appBar: AppBar(title: Text(e.doc, style: serif(17))),
      body: NotebookPaper(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 32),
          children: [
            Wrap(children: [for (final s in e.subjects) SubjectBadge(s)]),
            SelectableText(e.heading, style: serif(20)),
            const SizedBox(height: 10),
            for (final l in e.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SelectableText(
                  l,
                  key: const ValueKey('doc-line'),
                  style: const TextStyle(fontSize: 15, height: 1.8),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              '出典（一次情報）：${e.source}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(e.url),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: Text(e.url),
            ),
          ],
        ),
      ),
    );
  }
}

/// 辞書の1項目（一覧）
class _WiktTile extends StatelessWidget {
  const _WiktTile({
    required this.entry,
    required this.index,
    required this.onWord,
  });
  final WiktEntry entry;
  final OfflineIndex index;
  final void Function(String) onWord;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _WiktPage(entry: e, index: index, onWord: onWord),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      e.word,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (e.reading.isNotEmpty) Text('（${e.reading}）'),
                  const SizedBox(width: 6),
                  Text(
                    [e.langLabel, if (e.pos.isNotEmpty) e.pos].join('・'),
                    style: TextStyle(
                      fontSize: 11,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                ],
              ),
              Text(
                e.defs.take(2).join(' / '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 百科事典の1項目（一覧）
class _WikiTile extends StatelessWidget {
  const _WikiTile({
    required this.hit,
    required this.index,
    required this.onWord,
  });
  final WikiHit hit;
  final OfflineIndex index;
  final void Function(String) onWord;

  @override
  Widget build(BuildContext context) {
    final e = hit.entry;
    final note = switch (hit.where) {
      SearchHitWhere.alias when hit.alias != null => '「${hit.alias}」で見つかりました',
      SearchHitWhere.foreign => hit.alias ?? '',
      SearchHitWhere.body => '本文に出てきます',
      _ => '',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _WikiPage(entry: e, index: index, onWord: onWord),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (final s in e.subjects) SubjectBadge(s),
                  Flexible(
                    child: Text(
                      e.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (note.isNotEmpty)
                Text(
                  note,
                  style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
                ),
              Text(
                e.lead,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 問題集の1問（答えと解説）
class _QuestionTile extends StatefulWidget {
  const _QuestionTile(this.q);
  final QuizQuestion q;

  @override
  State<_QuestionTile> createState() => _QuestionTileState();
}

class _QuestionTileState extends State<_QuestionTile> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final explain = QuestionAnswerText.explain(q);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(q.prompt, maxLines: _open ? null : 2),
              if (_open) ...[
                const SizedBox(height: 6),
                Text(
                  '答え：${QuestionAnswerText.answer(q)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (explain.isNotEmpty) Text(explain),
              ] else
                Text(
                  'タップで答えと解説',
                  style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 外国語での言い方の一覧
class _LangTable extends StatelessWidget {
  const _LangTable(this.items);
  final List<Translation> items;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final l in SearchLang.values)
        if (items.where((t) => t.lang == l).toList() case final ts
            when ts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 88,
                  child: Text(
                    l.label,
                    style: TextStyle(
                      fontSize: 12,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                ),
                Expanded(
                  child: SelectableText(
                    ts.map((t) => t.text).join('、'),
                    key: ValueKey('trans-${l.name}'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'コピー',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy, size: 16),
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: ts.first.text)),
                ),
              ],
            ),
          ),
    ],
  );
}

/// 翻訳の結果。ことば1つならすべての言語で、文なら単語ごとに
class _TranslateResults extends StatefulWidget {
  const _TranslateResults({
    super.key,
    required this.index,
    required this.text,
    required this.onWord,
  });
  final OfflineIndex index;
  final String text;
  final void Function(String) onWord;

  @override
  State<_TranslateResults> createState() => _TranslateResultsState();
}

class _TranslateResultsState extends State<_TranslateResults> {
  List<Translation>? _whole;
  List<(String, List<Translation>)>? _words;
  SearchLang _to = SearchLang.en;

  @override
  void initState() {
    super.initState();
    final ja =
        RegExp(r'[ぁ-んァ-ヶ一-龯]').hasMatch(widget.text) &&
        !RegExp(r'[\uAC00-\uD7AF]').hasMatch(widget.text);
    _to = ja ? SearchLang.en : SearchLang.ja;
    unawaited(_run());
  }

  Future<void> _run() async {
    final whole = await widget.index.translate(widget.text);
    final words = widget.index.words(widget.text);
    final list = <(String, List<Translation>)>[];
    if (words.length > 1) {
      for (final w in words.take(40)) {
        list.add((w, await widget.index.translate(w)));
      }
    }
    if (mounted) {
      setState(() {
        _whole = whole;
        _words = list;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final whole = _whole, words = _words;
    if (whole == null || words == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 32),
      children: [
        if (whole.isNotEmpty) ...[
          Text('「${widget.text}」', style: serif(16)),
          const SizedBox(height: 4),
          _LangTable(whole),
          const SizedBox(height: 4),
          Text(
            'もと：${{for (final t in whole) t.source}.join('・')}',
            style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
          ),
        ] else if (words.isEmpty)
          Text(
            '「${widget.text}」の訳は見つかりませんでした。',
            key: const ValueKey('trans-none'),
          ),
        if (words.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('単語ごとの意味', style: serif(15)),
          Text(
            'オフラインでは文全体の翻訳はできないので、知っていることばごとに訳を並べます。',
            style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
          ),
          Wrap(
            spacing: 4,
            children: [
              for (final l in SearchLang.values)
                ChoiceChip(
                  label: Text(l.label),
                  selected: _to == l,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _to = l),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (w, ts) in words)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(w),
              trailing: SizedBox(
                width: 180,
                child: Text(
                  ts
                      .where((t) => t.lang == _to)
                      .map((t) => t.text)
                      .take(2)
                      .join('、')
                      .ifEmpty('—'),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              onTap: () => widget.onWord(w),
            ),
        ],
      ],
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// 百科事典の記事
class _WikiPage extends StatefulWidget {
  const _WikiPage({
    required this.entry,
    required this.index,
    required this.onWord,
  });
  final WikiEntry entry;
  final OfflineIndex index;
  final void Function(String) onWord;

  @override
  State<_WikiPage> createState() => _WikiPageState();
}

class _WikiPageState extends State<_WikiPage> {
  List<Translation> _trans = const [];

  @override
  void initState() {
    super.initState();
    unawaited(() async {
      final t = await widget.index.translate(widget.entry.title);
      if (mounted) setState(() => _trans = t);
    }());
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final related = widget.index
        .searchWiki(e.plainTitle, limit: 8)
        .where((h) => h.entry != e && h.where == SearchHitWhere.body)
        .take(5)
        .toList();
    final wikt = widget.index.wiktOf(e.plainTitle);
    final url = Uri.https(
      'ja.wikipedia.org',
      '/wiki/${e.title.replaceAll(' ', '_')}',
    );
    return Scaffold(
      appBar: AppBar(title: Text(e.title, style: serif(17))),
      body: NotebookPaper(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 32),
          children: [
            Wrap(children: [for (final s in e.subjects) SubjectBadge(s)]),
            SelectableText(e.title, style: serif(22)),
            if (e.reading.isNotEmpty)
              Text(e.reading, style: TextStyle(color: TsuzuriColors.inkSoft)),
            if (e.aliases.isNotEmpty)
              Text(
                '別名：${e.aliases.take(8).join('、')}',
                style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
              ),
            const SizedBox(height: 10),
            SelectableText(
              e.lead,
              key: const ValueKey('wiki-lead'),
              style: const TextStyle(fontSize: 15, height: 1.8),
            ),
            if (!e.full)
              Text(
                '（すべての記事のデータなので、はじめの1文だけです）',
                style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
              ),
            if (e.categories.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                '分類：${e.categories.join('・')}',
                style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
              ),
            ],
            if (_trans.where((t) => t.lang != SearchLang.ja).isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('外国語では', style: serif(15)),
              _LangTable([
                for (final t in _trans)
                  if (t.lang != SearchLang.ja) t,
              ]),
            ],
            if (wikt.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('辞書', style: serif(15)),
              for (final w in wikt.take(3))
                _WiktTile(entry: w, index: widget.index, onWord: widget.onWord),
            ],
            if (related.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('このことばが出てくる記事', style: serif(15)),
              for (final h in related)
                _WikiTile(hit: h, index: widget.index, onWord: widget.onWord),
            ],
            if (e.refs.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('出典（一次情報）', style: serif(15)),
              Text(
                'この記事が参考にしている資料です。ネットにつながるときに開いて、たしかめられます。',
                style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
              ),
              for (final r in e.refs)
                InkWell(
                  onTap: () => launchUrl(
                    Uri.parse(r),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      r,
                      style: const TextStyle(
                        fontSize: 12,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            Text(
              '出典：ウィキペディア日本語版「${e.title}」（CC BY-SA 4.0）',
              style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
            ),
            TextButton.icon(
              onPressed: () =>
                  launchUrl(url, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('ウィキペディアで全文を見る（ネットが必要）'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 辞書の項目
class _WiktPage extends StatelessWidget {
  const _WiktPage({
    required this.entry,
    required this.index,
    required this.onWord,
  });
  final WiktEntry entry;
  final OfflineIndex index;
  final void Function(String) onWord;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final see = e.seeAlso;
    final seeEntries = see == null ? const <WiktEntry>[] : index.wiktOf(see);
    final trans = [
      for (final t in e.trans.entries)
        for (final v in t.value) Translation(t.key, v, '辞書'),
    ];
    final page = index.byTitle(e.word);
    return Scaffold(
      appBar: AppBar(title: Text(e.word, style: serif(17))),
      body: NotebookPaper(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 16, 32),
          children: [
            SelectableText(e.word, style: serif(24)),
            Text(
              [
                if (e.reading.isNotEmpty) e.reading,
                e.langLabel,
                if (e.pos.isNotEmpty) e.pos,
              ].join('・'),
              style: TextStyle(color: TsuzuriColors.inkSoft),
            ),
            if (e.forms.isNotEmpty) Text('書き方：${e.forms.join('、')}'),
            const SizedBox(height: 10),
            for (final (i, d) in e.defs.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SelectableText(
                  '${i + 1}. $d',
                  style: const TextStyle(fontSize: 15, height: 1.7),
                ),
              ),
            for (final s in seeEntries)
              if (s != e) ...[
                const SizedBox(height: 8),
                Text('「${s.word}」の意味', style: serif(15)),
                for (final (i, d) in s.defs.indexed)
                  Text('${i + 1}. $d', style: const TextStyle(height: 1.7)),
              ],
            if (trans.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('外国語では', style: serif(15)),
              _LangTable(trans),
            ],
            if (page != null) ...[
              const SizedBox(height: 14),
              Text('百科事典', style: serif(15)),
              _WikiTile(
                hit: WikiHit(page, 0, SearchHitWhere.title),
                index: index,
                onWord: onWord,
              ),
            ],
            const SizedBox(height: 20),
            Text(
              '出典：ウィクショナリー日本語版「${e.word}」（CC BY-SA 4.0）',
              style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}
