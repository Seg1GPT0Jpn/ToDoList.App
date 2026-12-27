import 'dart:math';

import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/theme.dart';
import '../art/paper.dart';
import '../app/edition.dart';
import 'speech.dart';
import 'vocab_import_screen.dart';
import 'resume_card.dart';
import 'vocab_session_screen.dart';
import 'vocab_store.dart';
import 'word_detail_screen.dart';
import 'status_dots.dart';
import '../meta/streak_store.dart';

/// 単語帳1冊：学習・単語一覧（力ごとの熟練度）・分析
class VocabBookScreen extends StatefulWidget {
  const VocabBookScreen({
    super.key,
    required this.store,
    required this.book,
    this.editable = true,
  });

  final VocabStore store;

  /// 取り込み・名前の変更・削除のメニューを出すか（試験対策の単語帳では出さない）
  final bool editable;
  final VocabBook book;

  @override
  State<VocabBookScreen> createState() => _VocabBookScreenState();
}

class _VocabBookScreenState extends State<VocabBookScreen> {
  @override
  void initState() {
    super.initState();
    // ほかのアプリ・端末で答えた分が届いたら描きなおす
    VocabStore.changes.addListener(_changed);
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    VocabStore.changes.removeListener(_changed);
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  VocabStore get store => widget.store;
  VocabBook get book => widget.book;
  BookProgress get progress => store.progress(book.id);

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() {});
  }

  void _start(String title, List<VocabTask> tasks) {
    if (tasks.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('いま出せる問題がありません')));
      return;
    }
    _open(
      VocabSessionScreen(
        store: store,
        book: book,
        tasks: tasks,
        title: title,
        resumable: true,
      ),
    );
  }

  Future<void> _menu(String v) async {
    switch (v) {
      case 'import':
        await _open(VocabImportScreen(store: store, book: book));
      case 'rename':
        final name = await _ask(context, '単語帳の名前', book.title);
        if (name != null && name.isNotEmpty) {
          book.title = name;
          await store.saveBooks();
        }
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(book.isProtected ? '取り込んだ単語を消しますか？' : '単語帳を消しますか？'),
            content: const Text('学習記録も消えます。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('やめる'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('消す'),
              ),
            ],
          ),
        );
        if (ok == true) {
          await store.deleteBook(book.id);
          if (mounted) Navigator.of(context).pop();
          return;
        }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: TsuzuriColors.paper,
          title: Text(
            '${book.title}（${book.cards.length}${book.unit}）',
            style: serif(17),
          ),
          actions: [
            if (!book.isTerms && widget.editable)
              PopupMenuButton<String>(
                onSelected: _menu,
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'import',
                    child: Text('単語を取り込む・例文を足す'),
                  ),
                  if (!book.isProtected)
                    const PopupMenuItem(value: 'rename', child: Text('名前を変える')),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(book.isProtected ? '取り込んだ単語を消す' : '単語帳を消す'),
                  ),
                ],
              ),
          ],
          bottom: TabBar(
            tabs: [
              const Tab(text: '学習'),
              Tab(text: book.noun),
              const Tab(text: '分析'),
            ],
          ),
        ),
        body: NotebookPaper(
          child: book.cards.isEmpty
              ? _empty()
              : TabBarView(children: [_study(), _words(), _analysis()]),
        ),
      ),
    );
  }

  Widget _empty() => ListView(
    padding: const EdgeInsets.fromLTRB(40, 32, 16, 24),
    children: [
      Text('まだ単語がありません', style: serif(16), textAlign: TextAlign.center),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: () => _open(VocabImportScreen(store: store, book: book)),
        icon: const Icon(Icons.download),
        label: const Text('単語を取り込む'),
      ),
    ],
  );

  // ---------------- 学習 ----------------

  Widget _study() {
    final now = DateTime.now();
    final plan = VocabPlanner.today(book, progress, now);
    final news = plan.where((t) => t.isNew).length;
    final weeks = book.isTerms
        ? VocabCourse.sections(book)
        : VocabCourse.weeks(book, size: _weekSize);
    return ListView(
      padding: const EdgeInsets.fromLTRB(40, 12, 16, 24),
      children: [
        ResumeCard(
          store: store,
          books: [book],
          onChanged: () {
            if (mounted) setState(() {});
          },
        ),
        Card(
          color: TsuzuriColors.tint(0xFFFFF8E1),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('今日の最適学習', style: serif(17)),
                const SizedBox(height: 4),
                Text(
                  '復習 ${plan.length - news}問（忘れかけた順）＋ 新しい${book.noun} $news${book.unit}',
                  style: TextStyle(color: TsuzuriColors.inkSoft),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  key: const ValueKey('vocab-today'),
                  onPressed: () => _start('今日の最適学習', plan),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('はじめる'),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '1日の新しい${book.noun}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    IconButton(
                      onPressed: progress.newPerDay <= 0
                          ? null
                          : () => _setNew(progress.newPerDay - 5),
                      icon: const Icon(Icons.remove, size: 18),
                    ),
                    InkWell(
                      key: const ValueKey('vocab-new-per-day'),
                      onTap: _askNewPerDay,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Text(
                          '${progress.newPerDay}${book.unit}',
                          style: const TextStyle(
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _setNew(progress.newPerDay + 5),
                      icon: const Icon(Icons.add, size: 18),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text('形式を選んで練習', style: serif(15)),
        const SizedBox(height: 4),
        _drillOptions(),
        const SizedBox(height: 6),
        _modeGrid(book.cards, '全体'),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () =>
              _start('間違いだけ', VocabPlanner.mistakesOnly(book, progress)),
          icon: const Icon(Icons.error_outline),
          label: Text('間違えた${book.noun}だけ'),
        ),
        const SizedBox(height: 16),
        _rangeCard(now),
        const SizedBox(height: 16),
        if (_favCards.isNotEmpty) ...[
          Text('お気に入り', style: serif(15)),
          Text(
            '★をつけた${book.noun}だけを練習できます（単語一覧や答え合わせの★で登録・解除）',
            style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
          ),
          const SizedBox(height: 6),
          KeyedSubtree(
            key: const ValueKey('vocab-fav-tile'),
            child: _weekTile(
              'お気に入り（${_favCards.length}${book.unit}）',
              _favCards,
              now,
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (VocabCourse.testRangesFor(book).isNotEmpty) ...[
          Text('テスト範囲', style: serif(15)),
          const SizedBox(height: 6),
          for (final (name, cards) in VocabCourse.testRangesFor(book))
            if (cards.isNotEmpty) _weekTile(name, cards, now),
          const SizedBox(height: 10),
        ],
        Text(book.isTerms ? '章ごとに練習' : 'コース', style: serif(15)),
        Text(
          book.isTerms
              ? '章を開くと、その章の用語を上の問題数・順番で練習できます'
              : 'Week を開くと、その$_weekSize語を上の問題数・順番で練習できます',
          style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
        ),
        const SizedBox(height: 6),
        for (final (name, cards) in weeks) _weekTile(name, cards, now),
      ],
    );
  }

  // ---------------- 範囲を決めて練習 ----------------

  late final (int, int) _span = book.numberSpan;
  late final _from = TextEditingController(
    text: '${store.rangeOf(book.id)?.$1 ?? _span.$1}',
  );
  late final _to = TextEditingController(
    text: '${store.rangeOf(book.id)?.$2 ?? _span.$2}',
  );

  /// 入力された範囲（数字でなければ、単語帳のはじめ・おわり）
  (int, int) get _range {
    final a = int.tryParse(_from.text.trim()) ?? _span.$1;
    final b = int.tryParse(_to.text.trim()) ?? _span.$2;
    return a <= b ? (a, b) : (b, a);
  }

  void _rangeChanged() {
    final (a, b) = _range;
    store.setRange(book.id, a, b);
    setState(() {});
  }

  Widget _numberField(TextEditingController c, String key) => SizedBox(
    width: 84,
    child: TextField(
      key: ValueKey(key),
      controller: c,
      keyboardType: TextInputType.number,
      textAlign: TextAlign.center,
      decoration: const InputDecoration(isDense: true),
      onChanged: (_) => _rangeChanged(),
    ),
  );

  Widget _rangeCard(DateTime now) {
    final (a, b) = _range;
    final cards = book.inRange(a, b);
    final sub = book.view(cards);
    final label = '$a〜$b';
    return Card(
      key: const ValueKey('vocab-range'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('範囲を決めて練習', style: serif(15)),
            const SizedBox(height: 4),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                const Text('番号'),
                _numberField(_from, 'vocab-range-from'),
                const Text('〜'),
                _numberField(_to, 'vocab-range-to'),
                Text(
                  '${cards.length}${book.unit}（この単語帳は ${_span.$1}〜${_span.$2}）',
                  key: const ValueKey('vocab-range-count'),
                  style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  key: const ValueKey('vocab-range-today'),
                  onPressed: cards.isEmpty
                      ? null
                      : () => _start(
                          '$label の最適学習',
                          VocabPlanner.today(sub, progress, now),
                        ),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('この範囲の最適学習'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('vocab-range-mistakes'),
                  onPressed: cards.isEmpty
                      ? null
                      : () => _start(
                          '$label の間違いだけ',
                          VocabPlanner.mistakesOnly(sub, progress),
                        ),
                  icon: const Icon(Icons.error_outline),
                  label: const Text('この範囲の間違いだけ'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '形式を選ぶ（問題数・順番は上の設定）',
              style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
            ),
            const SizedBox(height: 4),
            if (cards.isNotEmpty) _modeGrid(cards, label, keyPrefix: 'range-'),
          ],
        ),
      ),
    );
  }

  Future<void> _setNew(int n) async {
    progress.newPerDay = n.clamp(0, _maxNewPerDay);
    await store.saveProgress(book.id);
    setState(() {});
  }

  static const _maxNewPerDay = 500;

  /// 数を入れてもらう（やめたら null）
  Future<int?> _askNumber({
    required String title,
    required String hint,
    required int initial,
    required int min,
    required int max,
  }) => showDialog<int>(
    context: context,
    builder: (_) => _NumberDialog(
      title: title,
      hint: hint,
      initial: initial,
      min: min,
      max: max,
    ),
  );

  Future<void> _askNewPerDay() async {
    final n = await _askNumber(
      title: '1日の新しい${book.noun}',
      hint: '0〜$_maxNewPerDay${book.unit}',
      initial: progress.newPerDay,
      min: 0,
      max: _maxNewPerDay,
    );
    if (n != null) await _setNew(n);
  }

  /// 形式を選んで練習するときの問題数（null なら全部）と順番。単語帳ごとに覚えておく
  late int? _drillCount = switch (store.drillCountOf(book.id)) {
    null => 20,
    0 => null,
    final n => n,
  };

  static const _presetCounts = <int?>[20, 50, 100, null];

  Future<void> _setDrillCount(int? n) async {
    setState(() => _drillCount = n);
    await store.setDrillCount(book.id, n);
  }

  Future<void> _askDrillCount() async {
    final n = await _askNumber(
      title: '1回の問題数',
      hint: '1〜${book.cards.length}問（${book.noun}の数まで）',
      initial: _drillCount ?? book.cards.length,
      min: 1,
      max: max(1, book.cards.length),
    );
    if (n != null) await _setDrillCount(n);
  }

  /// コースの1 Week の語数（EEVI は毎週のテストに合わせて50語）
  int get _weekSize => book.id == 'eevi' ? 50 : 100;
  bool _shuffle = true;

  Widget _drillOptions() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('問題数', style: TextStyle(fontSize: 12)),
          for (final n in _presetCounts)
            ChoiceChip(
              key: ValueKey('drill-count-${n ?? 'all'}'),
              label: Text(n == null ? '全部（${book.cards.length}問）' : '$n問'),
              selected: _drillCount == n,
              visualDensity: VisualDensity.compact,
              onSelected: (_) => _setDrillCount(n),
            ),
          ChoiceChip(
            key: const ValueKey('drill-count-custom'),
            avatar: const Icon(Icons.edit, size: 16),
            label: Text(
              _presetCounts.contains(_drillCount)
                  ? '数を入れる'
                  : '$_drillCount問（変える）',
            ),
            selected: !_presetCounts.contains(_drillCount),
            visualDensity: VisualDensity.compact,
            onSelected: (_) => _askDrillCount(),
          ),
        ],
      ),
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('順番', style: TextStyle(fontSize: 12)),
          ChoiceChip(
            label: const Text('ランダム'),
            selected: _shuffle,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => setState(() => _shuffle = true),
          ),
          ChoiceChip(
            label: const Text('番号順'),
            selected: !_shuffle,
            visualDensity: VisualDensity.compact,
            onSelected: (_) => setState(() => _shuffle = false),
          ),
        ],
      ),
    ],
  );

  Widget _modeGrid(
    List<VocabCard> cards,
    String range, {
    String keyPrefix = '',
  }) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final m in VocabMode.of(book))
        if (m != VocabMode.compare)
          ActionChip(
            key: ValueKey('vocab-mode-$keyPrefix${m.name}'),
            label: Text(m.labelOf(book.isTerms)),
            onPressed: () {
              final tasks = VocabPlanner.drill(
                cards,
                m,
                count: _drillCount,
                shuffle: _shuffle,
              );
              _start(
                '$range ${m.labelOf(book.isTerms)}（${tasks.length}問）',
                tasks,
              );
            },
          ),
    ],
  );

  Widget _weekTile(String name, List<VocabCard> cards, DateTime now) {
    var stable = 0, started = 0;
    for (final c in cards) {
      final s = progress.cards[c.id]?.status(now) ?? CardStatus.unseen;
      if (s != CardStatus.unseen) started++;
      if (s == CardStatus.stable) stable++;
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ExpansionTile(
        title: Text(name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            LinearProgressIndicator(
              value: cards.isEmpty ? 0 : stable / cards.length,
              color: TsuzuriColors.correct,
              backgroundColor: TsuzuriColors.tint(0xFFE8E0D2),
            ),
            const SizedBox(height: 2),
            Text(
              '${book.isTerms ? '覚えた用語' : '使える単語'} $stable / ${cards.length}　学習ずみ $started',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          _modeGrid(cards, book.isTerms ? name : name.split('（').first),
        ],
      ),
    );
  }

  // ---------------- 単語 ----------------

  String _query = '';

  /// お気に入りだけを見るか
  bool _favOnly = false;

  /// お気に入りの単語（登録した順）
  List<VocabCard> get _favCards {
    final byId = {for (final c in book.cards) c.id: c};
    return [
      for (final id in progress.favoriteIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Future<void> _toggleFav(VocabCard c) async {
    progress.setFavorite(c.id, !progress.isFavorite(c.id), DateTime.now());
    await store.saveProgress(book.id);
    if (mounted) setState(() {});
  }

  /// 単語一覧の並べ方
  _WordOrder _order = _WordOrder.number;

  /// ABC順・Weekごとで選んでいるもの（null はすべて）
  String? _part;

  /// ABC順の頭文字（a〜z 以外は「#」）
  static String _initial(VocabCard c) {
    final t = c.term.trim().toLowerCase().replaceFirst(RegExp(r'^[^a-z]+'), '');
    return t.isEmpty ? '#' : t[0].toUpperCase();
  }

  /// 並べ方に合わせた、見出しつきのまとまり
  List<(String, List<VocabCard>)> _groups(List<VocabCard> cards) {
    switch (_order) {
      case _WordOrder.number:
        return [('', cards)];
      case _WordOrder.abc:
        final sorted = [...cards]
          ..sort((a, b) {
            final x = a.term.toLowerCase().replaceFirst(
              RegExp(r'^[^a-z]+'),
              '',
            );
            final y = b.term.toLowerCase().replaceFirst(
              RegExp(r'^[^a-z]+'),
              '',
            );
            final c = x.compareTo(y);
            return c != 0 ? c : a.term.compareTo(b.term);
          });
        final map = <String, List<VocabCard>>{};
        for (final c in sorted) {
          (map[_initial(c)] ??= []).add(c);
        }
        final keys = map.keys.toList()
          ..sort(
            (a, b) => a == '#'
                ? 1
                : b == '#'
                ? -1
                : a.compareTo(b),
          );
        return [for (final k in keys) (k, map[k]!)];
      case _WordOrder.week:
        final ids = {for (final c in cards) c.id};
        final parts = book.isTerms
            ? VocabCourse.sections(book)
            : VocabCourse.weeks(book, size: _weekSize);
        return [
          for (final (name, part) in parts)
            if (part.any((c) => ids.contains(c.id)))
              (
                name,
                [
                  for (final c in part)
                    if (ids.contains(c.id)) c,
                ],
              ),
        ];
    }
  }

  Widget _words() {
    final now = DateTime.now();
    final q = _query.toLowerCase();
    final list = [
      for (final c in book.cards)
        if ((q.isEmpty ||
                c.term.toLowerCase().contains(q) ||
                c.meaning.contains(q)) &&
            (!_favOnly || progress.isFavorite(c.id)))
          c,
    ];
    final groups = _groups(list);
    if (_part != null && !groups.any((g) => g.$1 == _part)) _part = null;
    final shown = [
      for (final g in groups)
        if (_part == null || g.$1 == _part) g,
    ];
    final rows = <Object>[
      for (final (name, cards) in shown) ...[
        if (name.isNotEmpty) name,
        ...cards,
      ],
    ];
    final weekLabel = book.isTerms ? '章ごと' : 'Weekごと';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 8, 16, 4),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: book.isTerms ? '用語・説明を検索' : '英単語・意味を検索',
              isDense: true,
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 4, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<_WordOrder>(
                key: const ValueKey('word-order'),
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(
                    value: _WordOrder.number,
                    label: Text('番号順'),
                  ),
                  if (!book.isTerms)
                    const ButtonSegment(
                      value: _WordOrder.abc,
                      label: Text('ABC順'),
                    ),
                  ButtonSegment(value: _WordOrder.week, label: Text(weekLabel)),
                ],
                selected: {_order},
                onSelectionChanged: (s) => setState(() {
                  _order = s.first;
                  _part = null;
                }),
              ),
              FilterChip(
                key: const ValueKey('word-fav-only'),
                avatar: Icon(
                  _favOnly ? Icons.star : Icons.star_border,
                  size: 18,
                  color: _favColor,
                ),
                label: Text('お気に入り ${progress.favoriteIds.length}'),
                selected: _favOnly,
                showCheckmark: false,
                onSelected: (v) => setState(() => _favOnly = v),
              ),
            ],
          ),
        ),
        if (_favOnly && list.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 12, 16, 0),
            child: Text(
              'まだお気に入りはありません。${book.noun}の右の☆をタップすると登録できます。',
              key: const ValueKey('word-fav-empty'),
              style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
            ),
          ),
        if (_order != _WordOrder.number && groups.length > 1)
          SizedBox(
            height: 44,
            child: ListView(
              key: const ValueKey('word-parts'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(40, 6, 16, 4),
              children: [
                _partChip('すべて', null),
                for (final (name, cards) in groups)
                  _partChip(
                    _order == _WordOrder.week ? name.split('（').first : name,
                    name,
                    count: cards.length,
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 4, 16, 4),
          child: Text(
            '熟練度：${[for (final k in VocabSkill.of(book)) '${k.labelOf(book.isTerms)}（${k.subOf(book.isTerms)}）'].join('・')}',
            style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
          ),
        ),
        Expanded(
          key: const ValueKey('word-detail-rows'),
          // 並べ方・選んだものが変わったら、いちばん上から
          child: ListView.builder(
            key: ValueKey('word-list-${_order.name}-$_part'),
            padding: const EdgeInsets.fromLTRB(36, 0, 12, 24),
            itemCount: rows.length,
            itemBuilder: (_, i) {
              final r = rows[i];
              return r is VocabCard
                  ? _wordRow(r, now)
                  : _partHeader(r as String);
            },
          ),
        ),
      ],
    );
  }

  Widget _partChip(String label, String? value, {int? count}) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ChoiceChip(
      key: ValueKey('word-part-${value ?? 'all'}'),
      label: Text(count == null ? label : '$label $count'),
      selected: _part == value,
      onSelected: (_) => setState(() => _part = value),
      visualDensity: VisualDensity.compact,
    ),
  );

  Widget _partHeader(String name) => Container(
    margin: const EdgeInsets.only(top: 10, bottom: 2),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: TsuzuriColors.accent.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(name, style: const TextStyle(fontWeight: FontWeight.w800)),
  );

  Widget _wordRow(VocabCard c, DateTime now) {
    final p = progress.cards[c.id];
    final status = p?.status(now) ?? CardStatus.unseen;
    final dot = switch (status) {
      CardStatus.weak => '🔴',
      CardStatus.shaky => '🟠',
      CardStatus.stable => '🟢',
      CardStatus.unseen => '⚪',
    };
    return InkWell(
      onTap: () => _detail(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DotText('$dot ', style: const TextStyle(fontSize: 11)),
                if (c.number != null)
                  Text(
                    '${c.number} ',
                    style: TextStyle(
                      fontSize: 11,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                Text(
                  c.term,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    book.meaningOf(c),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                ),
                Text(
                  '${p?.overall(now, hasExample: c.hasExample, listening: !book.isTerms && VocabPlanner.listeningAvailable) ?? 0}%',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                _favButton(c),
              ],
            ),
            if (p != null) ...[
              const SizedBox(height: 3),
              Row(
                children: [
                  for (final k in VocabSkill.of(book))
                    if (k != VocabSkill.context || c.hasExample)
                      Expanded(
                        child: _skillBar(k, p.mastery(k, now), p.mastered(k)),
                      ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static const _favColor = Color(0xFFE0A93B);

  Widget _favButton(VocabCard c) {
    final on = progress.isFavorite(c.id);
    return IconButton(
      key: ValueKey('word-fav-${c.id}'),
      tooltip: on ? 'お気に入りから外す' : 'お気に入りに登録',
      visualDensity: VisualDensity.compact,
      iconSize: 22,
      onPressed: () => _toggleFav(c),
      icon: Icon(
        on ? Icons.star : Icons.star_border,
        color: on ? _favColor : TsuzuriColors.inkSoft,
      ),
    );
  }

  Widget _skillBar(VocabSkill k, int v, bool mastered) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${k.labelOf(book.isTerms)} $v%${mastered ? '✓' : ''}',
          style: const TextStyle(fontSize: 9),
        ),
        LinearProgressIndicator(
          value: v / 100,
          minHeight: 3,
          color: v >= 80
              ? TsuzuriColors.correct
              : v >= 50
              ? TsuzuriColors.exp
              : TsuzuriColors.hpLow,
          backgroundColor: TsuzuriColors.tint(0xFFE8E0D2),
        ),
      ],
    ),
  );

  Future<void> _detail(VocabCard c) async {
    if (book.isTerms) return _termDetail(c);
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => _wordPage(c)));
    if (mounted) setState(() {});
  }

  /// 1語のくわしい意味のページ（関連する語から、次の語のページへも進める）
  Widget _wordPage(VocabCard c) => WordDetailScreen(
    card: c,
    meaning: book.meaningOf(c),
    related: WordDetailScreen.relatedIn(book.cards, c),
    // Light は音声を使わない
    speak: lightEdition
        ? null
        : (t) {
            final (lang, rate) = store.voice;
            speaker.speak(t, lang: lang, rate: rate);
          },
    onEdit: () => _edit(c),
    isFavorite: () => progress.isFavorite(c.id),
    onToggleFavorite: () => _toggleFav(c),
    onOpenRelated: (r) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => _wordPage(r))),
  );

  /// 発音記号・例文を書きかえる（保存したら新しいカードを返す）
  Future<VocabCard?> _edit(VocabCard c) async {
    final i = book.cards.indexWhere((x) => x.id == c.id);
    if (i < 0) return null;
    final cur = book.cards[i];
    final pron = TextEditingController(text: cur.pron);
    final ex = TextEditingController(text: cur.example);
    final exJa = TextEditingController(text: cur.exampleJa);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(cur.term),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pron,
                decoration: const InputDecoration(labelText: '発音記号（/…/）'),
              ),
              TextField(
                controller: ex,
                decoration: const InputDecoration(labelText: '例文'),
                maxLines: 2,
              ),
              TextField(
                controller: exJa,
                decoration: const InputDecoration(labelText: '例文の訳'),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    VocabCard? out;
    if (saved == true) {
      out = cur.copyWith(
        pron: pron.text.trim(),
        example: ex.text.trim(),
        exampleJa: exJa.text.trim(),
      );
      book.cards[i] = out;
      await store.saveBooks();
    }
    pron.dispose();
    ex.dispose();
    exJa.dispose();
    return out;
  }

  /// 暗記カードの用語（見るだけ）
  Future<void> _termDetail(VocabCard c) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(c.pron.isEmpty ? c.term : '${c.term}（${c.pron}）'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.group,
              style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
            ),
            const SizedBox(height: 4),
            Text(c.meaning, style: const TextStyle(height: 1.5)),
            if (c.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('💡 ${c.note}', style: const TextStyle(fontSize: 12)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('とじる'),
        ),
      ],
    ),
  );

  // ---------------- 分析 ----------------

  Widget _analysis() {
    final now = DateTime.now();
    final counts = progress.counts(book, now);
    final week = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    final maxAnswered = week
        .map((d) => progress.days[BookProgress.dayKey(d)]?.answered ?? 0)
        .fold(1, (a, b) => a > b ? a : b);
    final studied = [
      for (final c in book.cards)
        if (progress.cards[c.id] != null) (c, progress.cards[c.id]!),
    ];
    final weekAgo = now.subtract(const Duration(days: 7));
    final missedThisWeek = [
      for (final e in studied)
        if (e.$2.lastMistake != null && e.$2.lastMistake!.isAfter(weekAgo)) e,
    ]..sort((a, b) => b.$2.totalMistakes.compareTo(a.$2.totalMistakes));
    int lapses(CardProgress p) =>
        p.skills.values.fold(0, (a, s) => a + s.lapses);
    final forgetful = [
      for (final e in studied)
        if (lapses(e.$2) > 0) e,
    ]..sort((a, b) => lapses(b.$2).compareTo(lapses(a.$2)));
    final confused = [
      for (final e in studied)
        if (e.$2.confusedWith.isNotEmpty) e,
    ];
    final reasons = <MistakeReason, int>{};
    for (final e in studied) {
      for (final r in e.$2.mistakes.entries) {
        reasons[r.key] = (reasons[r.key] ?? 0) + r.value;
      }
    }
    final today = progress.days[BookProgress.dayKey(now)];
    return ListView(
      padding: const EdgeInsets.fromLTRB(40, 12, 16, 24),
      children: [
        Text('今日のあなた', style: serif(16)),
        const SizedBox(height: 4),
        DotText(
          '🔴 弱点 ${counts[CardStatus.weak]}${book.unit}　🟠 あやふや ${counts[CardStatus.shaky]}${book.unit}　'
          '🟢 安定 ${counts[CardStatus.stable]}${book.unit}　⚪ 未学習 ${counts[CardStatus.unseen]}${book.unit}',
        ),
        Text(
          '今日の復習予定 ${progress.dueCount(now)}問　$streakMark${progress.streak(now)}日連続',
        ),
        if (today != null)
          Text(
            '今日：${today.seconds ~/ 60}分　${today.answered}問（新規 ${today.news}・復習 ${today.reviews}）'
            '　正答率 ${today.answered == 0 ? 0 : (today.correct * 100 / today.answered).round()}%',
          ),
        const SizedBox(height: 14),
        Text('この1週間', style: serif(15)),
        const SizedBox(height: 6),
        for (final d in week) _dayBar(d, maxAnswered),
        const SizedBox(height: 14),
        if (reasons.isNotEmpty) ...[
          Text('間違えた理由', style: serif(15)),
          for (final r in MistakeReason.values)
            if ((reasons[r] ?? 0) > 0)
              Text('・${r.labelOf(book.isTerms)}　${reasons[r]}回'),
          const SizedBox(height: 14),
        ],
        _wordSection(
          '今週、最も間違えた${book.noun}',
          missedThisWeek,
          (p) => '${p.totalMistakes}回',
        ),
        _wordSection('忘れやすい${book.noun}', forgetful, (p) => '${lapses(p)}回忘れた'),
        if (confused.isNotEmpty) ...[
          Text('似た${book.noun}との混同', style: serif(15)),
          for (final (c, p) in confused.take(10))
            Text('・${c.term} ⇔ ${p.confusedWith.join(' / ')}'),
          const SizedBox(height: 6),
          OutlinedButton(
            onPressed: () => _start('似た${book.noun}の比較', [
              for (final (c, _) in confused.take(20))
                VocabTask(c.id, VocabMode.compare),
            ]),
            child: const Text('比較問題で練習'),
          ),
        ],
        const SizedBox(height: 18),
        ..._history(now),
      ],
    );
  }

  /// 学習履歴に出す日数（「もっと見る」でふやす）・ひらいている日
  var _historyDays = 14;
  final _openDays = <DateTime>{};

  static const _week = ['月', '火', '水', '木', '金', '土', '日'];

  String _dayLabel(DateTime d, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final ago = today.difference(d).inDays;
    final rel = switch (ago) {
      0 => '　今日',
      1 => '　昨日',
      2 => '　おととい',
      _ => '',
    };
    return '${d.month}/${d.day}（${_week[d.weekday - 1]}）$rel';
  }

  String _hm(DateTime t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

  /// 番号の範囲（番号がなければ、はじめのいくつかの単語）
  String _which(List<VocabCard> cards, {int max = 4}) {
    final r = VocabHistoryDay.ranges(cards, max: max);
    if (r.isNotEmpty) return 'No.$r';
    final t = cards.take(4).map((c) => c.term).join('・');
    return cards.length > 4 ? '$t ほか' : t;
  }

  /// 学習履歴：日ごとに、何をどこまでやったか
  List<Widget> _history(DateTime now) {
    final days = progress.history(book, limit: _historyDays + 1);
    final more = days.length > _historyDays;
    final shown = days.take(_historyDays).toList();
    final last = shown.isEmpty ? null : shown.first;
    return [
      Text('学習履歴', key: const ValueKey('vocab-history'), style: serif(16)),
      const SizedBox(height: 4),
      if (shown.isEmpty)
        Text(
          'まだ記録がありません。練習すると、ここに日ごとの記録が出ます。',
          style: TextStyle(color: TsuzuriColors.inkSoft),
        )
      else ...[
        if (last != null) ...[
          Text(
            '前回の学習：${_dayLabel(last.date, now).replaceAll('　', ' ')}'
            '${last.stat?.last == null ? '' : ' ${_hm(last.stat!.last!)}'}',
            style: TextStyle(color: TsuzuriColors.inkSoft, fontSize: 13),
          ),
          if (last.done.isNotEmpty)
            Text(
              '前回やった範囲：${_which(last.done, max: 6)}',
              key: const ValueKey('vocab-history-last'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
        ],
        const SizedBox(height: 8),
        for (final d in shown) _historyCard(d, now),
        if (more)
          TextButton(
            key: const ValueKey('vocab-history-more'),
            onPressed: () => setState(() => _historyDays += 30),
            child: const Text('もっと前の記録を見る'),
          ),
      ],
    ];
  }

  Widget _historyCard(VocabHistoryDay d, DateTime now) {
    final s = d.stat;
    final open = _openDays.contains(d.date);
    final pct = s == null || s.answered == 0
        ? null
        : (s.correct * 100 / s.answered).round();
    final soft = TextStyle(color: TsuzuriColors.inkSoft, fontSize: 12);
    Widget line(IconData icon, Color color, String text) => Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
    Widget words(String title, List<VocabCard> cards) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: serif(13)),
          for (final c in cards)
            Text(
              '${c.number == null ? '' : 'No.${c.number}　'}${c.term}　${book.meaningOf(c)}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
        ],
      ),
    );
    final hasWords =
        d.learned.isNotEmpty || d.reviewed.isNotEmpty || d.missed.isNotEmpty;
    return Card(
      key: ValueKey('vocab-day-${BookProgress.dayKey(d.date)}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: !hasWords
            ? null
            : () => setState(
                () => open ? _openDays.remove(d.date) : _openDays.add(d.date),
              ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(_dayLabel(d.date, now), style: serif(15)),
                  ),
                  if (s != null && s.answered > 0)
                    Text(
                      '${s.answered}問・$pct%・${s.seconds ~/ 60}分',
                      style: soft,
                    ),
                  if (hasWords)
                    Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: TsuzuriColors.inkSoft,
                    ),
                ],
              ),
              if (d.done.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.menu_book_outlined,
                        size: 18,
                        color: Color(0xFF6D4C41),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'やった範囲 ${d.done.length}${book.unit}：${_which(d.done, max: 6)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 24, top: 1),
                  child: Text(
                    [
                      if (d.learned.isNotEmpty)
                        '新しく ${d.learned.length}${book.unit}',
                      if (d.reviewed.isNotEmpty)
                        '復習 ${d.reviewed.length}${book.unit}',
                    ].join('・'),
                    style: soft,
                  ),
                ),
              ],
              if (d.missed.isNotEmpty)
                line(
                  Icons.close,
                  const Color(0xFFC62828),
                  'まちがえた ${d.missed.length}${book.unit}：'
                  '${d.missed.take(5).map((c) => c.term).join('・')}'
                  '${d.missed.length > 5 ? ' ほか' : ''}',
                ),
              if (s != null &&
                  s.words.isEmpty &&
                  s.answered > 0 &&
                  d.learned.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('（この日の単語は記録されていません）', style: soft),
                ),
              if (s?.last != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('最後に答えた時刻 ${_hm(s!.last!)}', style: soft),
                ),
              if (open) ...[
                if (d.done.isNotEmpty) words('やった${book.noun}', d.done),
                if (d.missed.isNotEmpty) words('まちがえた${book.noun}', d.missed),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayBar(DateTime d, int maxAnswered) {
    final s = progress.days[BookProgress.dayKey(d)];
    final n = s?.answered ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: Text(
              '${d.month}/${d.day}',
              style: const TextStyle(fontSize: 11),
            ),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: n / maxAnswered,
              minHeight: 8,
              color: TsuzuriColors.accent,
              backgroundColor: TsuzuriColors.tint(0xFFEFE8DA),
            ),
          ),
          SizedBox(
            width: 110,
            child: Text(
              n == 0
                  ? '―'
                  : ' $n問 ${s!.seconds ~/ 60}分 ${(s.correct * 100 / n).round()}%',
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wordSection(
    String title,
    List<(VocabCard, CardProgress)> list,
    String Function(CardProgress) note,
  ) {
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: serif(15)),
          for (final (c, p) in list.take(10))
            Text(
              '・${c.term}　${book.meaningOf(c)}　（${note(p)}）',
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}

Future<String?> _ask(BuildContext context, String title, String initial) async {
  final c = TextEditingController(text: initial);
  final v = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('やめる'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, c.text.trim()),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  c.dispose();
  return v;
}

Future<String?> askText(
  BuildContext context,
  String title, [
  String initial = '',
]) => _ask(context, title, initial);

/// 単語一覧の並べ方
enum _WordOrder { number, abc, week }

/// 数を1つ入れてもらうダイアログ（[min]〜[max] の外はことわる）
class _NumberDialog extends StatefulWidget {
  const _NumberDialog({
    required this.title,
    required this.hint,
    required this.initial,
    required this.min,
    required this.max,
  });

  final String title;
  final String hint;
  final int initial;
  final int min;
  final int max;

  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _ctrl = TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _ok() {
    final n = int.tryParse(_ctrl.text.trim());
    if (n == null || n < widget.min || n > widget.max) {
      setState(() => _error = '${widget.min}〜${widget.max} の数を入れてください');
      return;
    }
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const ValueKey('number-input'),
      controller: _ctrl,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(helperText: widget.hint, errorText: _error),
      onSubmitted: (_) => _ok(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('やめる'),
      ),
      TextButton(
        key: const ValueKey('number-ok'),
        onPressed: _ok,
        child: const Text('決める'),
      ),
    ],
  );
}
