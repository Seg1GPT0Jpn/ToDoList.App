import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/services.dart';
import '../app/theme.dart';
import '../art/paper.dart';

/// おこづかいの記録1件（金額は、もらったらプラス・使ったらマイナス）
class PocketEntry {
  const PocketEntry({
    required this.id,
    required this.time,
    required this.amount,
    this.category = '',
    this.memo = '',
  });

  final String id;
  final DateTime time;
  final int amount;
  final String category;
  final String memo;

  bool get isIncome => amount > 0;

  PocketEntry copyWith({String? category, String? memo}) => PocketEntry(
    id: id,
    time: time,
    amount: amount,
    category: category ?? this.category,
    memo: memo ?? this.memo,
  );

  Map<String, Object> toJson() => {
    'id': id,
    't': time.millisecondsSinceEpoch,
    'a': amount,
    if (category.isNotEmpty) 'c': category,
    if (memo.isNotEmpty) 'm': memo,
  };

  static PocketEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final t = j['t'], a = j['a'], id = j['id'];
    if (t is! int || a is! int || id is! String) return null;
    return PocketEntry(
      id: id,
      time: DateTime.fromMillisecondsSinceEpoch(t),
      amount: a,
      category: j['c'] is String ? j['c'] as String : '',
      memo: j['m'] is String ? j['m'] as String : '',
    );
  }
}

/// おこづかい帳：この端末の中だけに保存する（ログインしなくてもすぐ使える）
class PocketMoneyStore extends ChangeNotifier {
  PocketMoneyStore(this._prefs) {
    _load();
  }

  static const _key = 'pocket_money_v1';
  final SharedPreferences _prefs;

  int _start = 0;
  List<PocketEntry> _entries = [];

  /// はじめに持っていたお金
  int get start => _start;

  /// 新しい順
  List<PocketEntry> get entries => List.unmodifiable(_entries);

  int get balance => _entries.fold(_start, (s, e) => s + e.amount);

  void _load() {
    try {
      final raw = _prefs.getString(_key);
      if (raw == null) return;
      final j = jsonDecode(raw);
      if (j is! Map) return;
      _start = j['start'] is int ? j['start'] as int : 0;
      _entries = [
        for (final e in (j['entries'] as List? ?? const []))
          ?PocketEntry.fromJson(e),
      ]..sort((a, b) => b.time.compareTo(a.time));
    } catch (_) {
      // こわれた記録は読まない（はじめからになる）
    }
  }

  Future<void> _save() async {
    notifyListeners();
    await _prefs.setString(
      _key,
      jsonEncode({
        'start': _start,
        'entries': [for (final e in _entries) e.toJson()],
      }),
    );
  }

  Future<PocketEntry> add(int amount, {String category = '', DateTime? at}) {
    final now = at ?? DateTime.now();
    final e = PocketEntry(
      id: '${now.microsecondsSinceEpoch}',
      time: now,
      amount: amount,
      category: category,
    );
    _entries = [e, ..._entries]..sort((a, b) => b.time.compareTo(a.time));
    return _save().then((_) => e);
  }

  Future<void> update(PocketEntry e) {
    _entries = [for (final x in _entries) x.id == e.id ? e : x];
    return _save();
  }

  Future<void> remove(String id) {
    _entries = [
      for (final x in _entries)
        if (x.id != id) x,
    ];
    return _save();
  }

  /// 消したものを元に戻す
  Future<void> restore(PocketEntry e) {
    _entries = [e, ..._entries]..sort((a, b) => b.time.compareTo(a.time));
    return _save();
  }

  /// 今の残高を、実際に持っているお金に合わせる
  Future<void> setBalance(int value) {
    _start += value - balance;
    return _save();
  }

  /// [month] の月の、もらった合計と使った合計（使ったはプラスの数）
  (int, int) monthTotals(DateTime month) {
    var inc = 0, out = 0;
    for (final e in _entries) {
      if (e.time.year != month.year || e.time.month != month.month) continue;
      if (e.amount > 0) {
        inc += e.amount;
      } else {
        out -= e.amount;
      }
    }
    return (inc, out);
  }
}

String yen(int v) {
  final s = v.abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b円';
}

const _spendTags = ['食べ物', '飲み物', '遊び', '交通', '文房具・本', 'ほか'];
const _getTags = ['おこづかい', 'お年玉', 'バイト', 'ほか'];

const _income = Color(0xFF2E8B57);
const _spend = Color(0xFFD0504A);

/// おこづかい帳：金額を押して「使った」「もらった」を押すだけ
class PocketMoneyScreen extends StatefulWidget {
  const PocketMoneyScreen({super.key, this.store});

  /// テスト用（ふだんは端末の保存場所を使う）
  final PocketMoneyStore? store;

  @override
  State<PocketMoneyScreen> createState() => _PocketMoneyScreenState();
}

class _PocketMoneyScreenState extends State<PocketMoneyScreen> {
  PocketMoneyStore? _store;
  String _digits = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _store ??=
        widget.store ??
        PocketMoneyStore(RpgServices.of(context).personalBooks.prefs);
  }

  int get _amount => int.tryParse(_digits) ?? 0;

  void _key(String k) {
    setState(() {
      if (k == 'del') {
        if (_digits.isNotEmpty) {
          _digits = _digits.substring(0, _digits.length - 1);
        }
      } else if (_digits.length < 7) {
        _digits = (_digits + k).replaceFirst(RegExp(r'^0+'), '');
      }
    });
  }

  Future<void> _record(bool income) async {
    final a = _amount;
    if (a <= 0) return;
    final e = await _store!.add(income ? a : -a);
    if (!mounted) return;
    setState(() => _digits = '');
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        content: Text('${income ? 'もらった' : '使った'} ${yen(a)} を記録しました'),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: 'とりけす',
          onPressed: () => _store!.remove(e.id),
        ),
      ),
    );
  }

  Future<void> _editBalance() async {
    final c = TextEditingController(text: '${_store!.balance}');
    final v = await showDialog<int>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('いま持っているお金'),
        content: TextField(
          key: const ValueKey('pocket-balance-field'),
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: '円'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const ValueKey('pocket-balance-ok'),
            onPressed: () =>
                Navigator.pop(d, int.tryParse(c.text.replaceAll(',', ''))),
            child: const Text('合わせる'),
          ),
        ],
      ),
    );
    if (v != null) await _store!.setBalance(v);
  }

  Future<void> _editEntry(PocketEntry e) async {
    final memo = TextEditingController(text: e.memo);
    var tag = e.category;
    final tags = e.isIncome ? _getTags : _spendTags;
    final r = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (s) => StatefulBuilder(
        builder: (s, set) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.viewInsetsOf(s).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${e.isIncome ? 'もらった' : '使った'} ${yen(e.amount.abs())}',
                style: serif(18),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final t in tags)
                    ChoiceChip(
                      label: Text(t),
                      selected: tag == t,
                      onSelected: (_) => set(() => tag = tag == t ? '' : t),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: memo,
                decoration: const InputDecoration(
                  labelText: 'メモ（なくてもよい）',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.pop(s, 'delete'),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('消す'),
                    style: TextButton.styleFrom(foregroundColor: _spend),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.pop(s, 'save'),
                    child: const Text('保存'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (r == 'save') {
      await _store!.update(e.copyWith(category: tag, memo: memo.text.trim()));
    } else if (r == 'delete') {
      await _remove(e);
    }
  }

  Future<void> _remove(PocketEntry e) async {
    await _store!.remove(e.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('消しました'),
        action: SnackBarAction(
          label: '元に戻す',
          onPressed: () => _store!.restore(e),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = _store!;
    return Scaffold(
      appBar: AppBar(title: Text('おこづかい帳', style: serif(18))),
      body: NotebookPaper(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final now = DateTime.now();
            final (inc, out) = store.monthTotals(now);
            return LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 720;
                final input = _input(store, inc, out, now);
                final list = _history(store);
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 380,
                        child: SingleChildScrollView(child: input),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: SingleChildScrollView(child: list)),
                    ],
                  );
                }
                return CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: input),
                    SliverToBoxAdapter(child: list),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _input(PocketMoneyStore store, int inc, int out, DateTime now) {
    final has = _amount > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 残高（押すと、実際に持っているお金に合わせられる）
          InkWell(
            key: const ValueKey('pocket-balance'),
            borderRadius: BorderRadius.circular(12),
            onTap: _editBalance,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Text(
                    'いま持っているお金',
                    style: TextStyle(
                      fontSize: 12,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                  FittedBox(
                    child: Text(
                      yen(store.balance),
                      key: const ValueKey('pocket-balance-value'),
                      style: serif(
                        34,
                        color: store.balance < 0 ? _spend : null,
                      ),
                    ),
                  ),
                  Text(
                    '${now.month}月　もらった ${yen(inc)}　使った ${yen(out)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          // 入力中の金額
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: TsuzuriColors.inkSoft),
            ),
            child: Text(
              has ? yen(_amount) : '金額を押してください',
              key: const ValueKey('pocket-amount'),
              textAlign: TextAlign.right,
              style: has
                  ? serif(26)
                  : TextStyle(fontSize: 16, color: TsuzuriColors.inkSoft),
            ),
          ),
          const SizedBox(height: 8),
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['00', '0', 'del'],
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (final k in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: SizedBox(
                          height: 50,
                          child: OutlinedButton(
                            key: ValueKey('pocket-key-$k'),
                            onPressed: () => _key(k),
                            child: k == 'del'
                                ? const Icon(Icons.backspace_outlined)
                                : Text(k, style: const TextStyle(fontSize: 22)),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    key: const ValueKey('pocket-spend'),
                    style: FilledButton.styleFrom(backgroundColor: _spend),
                    onPressed: has ? () => _record(false) : null,
                    icon: const Icon(Icons.remove),
                    label: const Text('使った', style: TextStyle(fontSize: 18)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    key: const ValueKey('pocket-get'),
                    style: FilledButton.styleFrom(backgroundColor: _income),
                    onPressed: has ? () => _record(true) : null,
                    icon: const Icon(Icons.add),
                    label: const Text('もらった', style: TextStyle(fontSize: 18)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '記録はこの端末の中だけに保存します。何に使ったか・メモは、下の記録を押すとあとから足せます。',
            style: TextStyle(fontSize: 11, color: TsuzuriColors.inkSoft),
          ),
        ],
      ),
    );
  }

  Widget _history(PocketMoneyStore store) {
    final entries = store.entries;
    final children = <Widget>[];
    DateTime? day;
    for (final e in entries.take(200)) {
      final d = DateTime(e.time.year, e.time.month, e.time.day);
      if (d != day) {
        day = d;
        const w = ['月', '火', '水', '木', '金', '土', '日'];
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Text(
              '${d.month}月${d.day}日（${w[d.weekday - 1]}）',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        );
      }
      children.add(
        Dismissible(
          key: ValueKey('pocket-entry-${e.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            color: _spend.withValues(alpha: 0.15),
            child: const Icon(Icons.delete_outline, color: _spend),
          ),
          onDismissed: (_) => _remove(e),
          child: Card(
            margin: const EdgeInsets.only(bottom: 4),
            child: ListTile(
              dense: true,
              onTap: () => _editEntry(e),
              leading: Icon(
                e.isIncome
                    ? Icons.add_circle_outline
                    : Icons.remove_circle_outline,
                color: e.isIncome ? _income : _spend,
              ),
              title: Text(
                [
                  if (e.category.isNotEmpty) e.category,
                  if (e.memo.isNotEmpty) e.memo,
                ].join('・').ifEmpty(e.isIncome ? 'もらった' : '使った'),
              ),
              subtitle: Text(
                '${e.time.hour}:${e.time.minute.toString().padLeft(2, '0')}',
              ),
              trailing: Text(
                '${e.isIncome ? '+' : '-'}${yen(e.amount.abs())}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: e.isIncome ? _income : _spend,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('記録', style: serif(16)),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'まだ記録はありません。上で金額を押して「使った」か「もらった」を押すと記録されます。',
                style: TextStyle(color: TsuzuriColors.inkSoft),
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
