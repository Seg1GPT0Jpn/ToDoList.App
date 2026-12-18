import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/asset_path.dart';
import '../app/services.dart';
import '../vocab/vocab_home.dart';
import '../vocab/vocab_store.dart';

part 'block_editor.dart';
part 'city_life.dart';

// ─────────────────────────────────────────────────────────────
// 保存
// ─────────────────────────────────────────────────────────────

/// ワードシティで使える単語帳（名前とパスワードで開いたもの）
enum CityBook {
  leap('leap', 'LEAP'),
  eevi('eevi', 'EEVI');

  const CityBook(this.id, this.label);
  final String id;
  final String label;
}

/// ワードシティの保存先（この端末の中）。街は単語帳ごとに別々に持つ
class WordCityStore {
  WordCityStore(this._prefs);

  final SharedPreferences _prefs;
  static const _key = 'word_city_v1';
  static const _bookKey = 'word_city_book';

  Map<String, dynamic> get _all {
    final raw = _prefs.getString(_key);
    if (raw == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  CityBook get book =>
      CityBook.values
          .where((b) => b.id == _prefs.getString(_bookKey))
          .firstOrNull ??
      CityBook.leap;

  Future<void> setBook(CityBook b) => _prefs.setString(_bookKey, b.id);

  String _slot(String id) => book == CityBook.leap ? id : '${book.id}:$id';

  WordCity? load(String id) => WordCity.fromJson(_all[_slot(id)]);

  Future<void> save(WordCity c) =>
      _prefs.setString(_key, jsonEncode({..._all, _slot(c.id): c.toJson()}));

  /// 出題する番号の範囲（単語帳ごと）
  (int, int) range(int last) {
    final v = _prefs.getStringList('word_city_range_${book.id}');
    final a = int.tryParse(v?.firstOrNull ?? '') ?? 1;
    final b = int.tryParse(v?.lastOrNull ?? '') ?? last;
    return (a.clamp(1, last), b.clamp(1, last));
  }

  Future<void> setRange(int a, int b) =>
      _prefs.setStringList('word_city_range_${book.id}', ['$a', '$b']);
}

class WordCityText {
  const WordCityText._();
  static const title = 'ワードシティ';
  static String needBook(String b) =>
      'ワードシティは $b で遊びます。単語帳の画面で「$b」を名前とパスワードで開いてから、もう一度来てください。';
  static const howTo =
      '問題を解いてコインをかせぎ、建物を建てて街を大きくしよう！問題を1回（10問）解くか対戦すると1日が進み、'
      '建物から収入と資材が入ります。ライバル市長に勝つと、その市と有利な値段で資材を売り買いできます。';
}

VocabBook? _open(VocabStore store, CityBook b) => store.visibleBooks
    .where((x) => x.id == b.id && x.cards.isNotEmpty)
    .firstOrNull;

int _last(VocabBook book) => book.cards.map((c) => c.number ?? 0).fold(0, max);

// ─────────────────────────────────────────────────────────────
// ゲームらしい見た目の部品
// ─────────────────────────────────────────────────────────────

class _G {
  const _G._();
  static const sky = [Color(0xFF6EC8FF), Color(0xFFB8F0FF), Color(0xFFDFFFE0)];
  static const night = [
    Color(0xFF2B2E6B),
    Color(0xFF5B3FA0),
    Color(0xFF8C4FB8),
  ];
  static const quiz = [Color(0xFFFFB86B), Color(0xFFFF7EB3), Color(0xFF9D7BFF)];
  static const spell = [
    Color(0xFF5EE7B0),
    Color(0xFF3FB6FF),
    Color(0xFF7A6BFF),
  ];

  /// FEVER 中の背景
  static const fever = [
    Color(0xFFFFE259),
    Color(0xFFFF8A3D),
    Color(0xFFFF3D7F),
  ];
  static const ink = Color(0xFF2A2350);
  static const soft = Color(0xFF7A7398);
  static const gold = Color(0xFFFFC93C);
  static const coin = Color(0xFFF5A300);
  static const brick = Color(0xFFC0673A);
  static const red = Color(0xFFFF5C7A);
  static const green = Color(0xFF2ECC71);
  static const orange = Color(0xFFFF8A3D);
  static const blue = Color(0xFF3FB6FF);
  static const purple = Color(0xFF7A5CFF);
  static const pink = Color(0xFFE0457B);

  static TextStyle bold(double size, [Color color = ink]) => TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w900,
    color: color,
    height: 1.2,
  );
}

/// 明るい背景の上でも読めるように、文字をふちどる
const _outline = [
  Shadow(color: Color(0xAA5B2A00), offset: Offset(1.5, 1.5)),
  Shadow(color: Color(0xAA5B2A00), offset: Offset(-1, -1)),
];

/// 建物のアイコンと色
(IconData, Color) _look(CityBuildingType t) => switch (t) {
  CityBuildingType.house => (Icons.house_rounded, const Color(0xFFFF7A59)),
  CityBuildingType.apartment => (
    Icons.apartment_rounded,
    const Color(0xFF5C8DFF),
  ),
  CityBuildingType.shop => (Icons.storefront_rounded, const Color(0xFFFF4F9A)),
  CityBuildingType.factory => (Icons.factory_rounded, const Color(0xFF8D7B68)),
  CityBuildingType.school => (Icons.school_rounded, const Color(0xFF7A5CFF)),
  CityBuildingType.park => (Icons.park_rounded, const Color(0xFF2EAD5B)),
  CityBuildingType.port => (Icons.anchor_rounded, const Color(0xFF1E9BE0)),
  CityBuildingType.tower => (Icons.cell_tower_rounded, const Color(0xFFE0A100)),
  CityBuildingType.road => (Icons.add_road_rounded, const Color(0xFF6B7280)),
  CityBuildingType.water => (Icons.water_rounded, const Color(0xFF1E9BE0)),
  CityBuildingType.plaza => (Icons.deck_rounded, const Color(0xFFB89B72)),
  CityBuildingType.forest => (Icons.forest_rounded, const Color(0xFF2E8B57)),
  CityBuildingType.flowers => (Icons.local_florist_rounded, _G.pink),
  CityBuildingType.farm => (Icons.agriculture_rounded, const Color(0xFF8D6E3F)),
  CityBuildingType.fountain => (Icons.water_drop_rounded, _G.blue),
  CityBuildingType.statue => (Icons.emoji_people_rounded, _G.coin),
  CityBuildingType.custom => (Icons.view_in_ar_rounded, _G.purple),
};

/// 3Dで描いた建物の画像（台座つき）。null は空き地。
/// 道路・川は、となりとのつながり [mask] で形が変わる
Widget _model(CityTile? t, double size, {int mask = 0}) {
  if (t != null && t.type == CityBuildingType.custom) {
    return _BlockModel(t.blocks ?? CityBlocks.empty, size: size);
  }
  final name = t == null
      ? 'empty_1'
      : t.type.connects
      ? '${t.type.name}_$mask'
      : '${t.type.name}_${t.level.clamp(1, t.type.maxLevel)}';
  final img = Image.asset(
    appAsset('assets/city/$name.webp'),
    width: size,
    height: size,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    errorBuilder: (_, _, _) => t == null
        ? SizedBox(width: size, height: size)
        : Icon(_look(t.type).$1, color: _look(t.type).$2, size: size * 0.6),
  );
  return t != null && t.flip ? Transform.flip(flipX: true, child: img) : img;
}

/// ライバル市長のアイコンと色
(IconData, Color) _rivalLook(RivalMayor r) => switch (r) {
  RivalMayor.minato => (Icons.sailing_rounded, const Color(0xFF2ECC71)),
  RivalMayor.kasumi => (Icons.business_center_rounded, const Color(0xFFFF8A3D)),
  RivalMayor.ryugu => (Icons.whatshot_rounded, const Color(0xFFE0457B)),
};

/// 丸い色つきのアイコン
class _Badge extends StatelessWidget {
  const _Badge(this.icon, this.color, {this.size = 40});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, 0.35)!, color],
      ),
      border: Border.all(color: Colors.white, width: size / 14),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 3,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Icon(icon, color: Colors.white, size: size * 0.58),
  );
}

/// グラデーションの背景
class _GameBg extends StatelessWidget {
  const _GameBg({required this.colors, required this.child});
  final List<Color> colors;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 500),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ),
    ),
    child: SafeArea(child: child),
  );
}

/// 上の帯（戻る・題名）
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    this.icon,
    this.trailing,
    this.light = false,
  });
  final String title;
  final IconData? icon;
  final Widget? trailing;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final c = light ? Colors.white : _G.ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'もどる',
            icon: Icon(Icons.arrow_back_rounded, color: c),
            onPressed: () => Navigator.maybePop(context),
          ),
          if (icon != null) ...[Icon(icon, color: c), const SizedBox(width: 6)],
          Expanded(
            child: Text(
              title,
              style: _G.bold(20, c),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// 白いふちの丸いパネル
class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.color = Colors.white,
    this.padding = 14,
  });
  final Widget child;
  final Color color;
  final double padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(padding),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 10,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: child,
  );
}

/// コイン・人口などの丸い表示
class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.color, this.text, {super.key, this.count});
  final IconData icon;
  final Color color;
  final String text;

  /// 数えあげて見せる数（あれば text のかわりに出す）
  final int? count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: _G.gold, width: 2.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Badge(icon, color, size: 24),
        const SizedBox(width: 5),
        if (count case final n?)
          _CountUp(n, from: n, style: _G.bold(15))
        else
          Text(text, style: _G.bold(15)),
      ],
    ),
  );
}

/// 押すと沈む、立体的な大きいボタン
class _GameButton extends StatefulWidget {
  const _GameButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = _G.orange,
    this.sub,
  });

  final String label;
  final IconData? icon;
  final String? sub;
  final Color color;
  final VoidCallback? onTap;

  @override
  State<_GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<_GameButton> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final c = on ? widget.color : Colors.grey;
    final dark = Color.lerp(c, Colors.black, 0.3)!;
    const shadow = [Shadow(color: Color(0x66000000), offset: Offset(0, 2))];
    return Semantics(
      button: true,
      enabled: on,
      label: widget.label,
      child: GestureDetector(
        onTapDown: on ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: on ? (_) => setState(() => _down = false) : null,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          margin: EdgeInsets.only(top: _down ? 5 : 0, bottom: _down ? 0 : 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(c, Colors.white, 0.25)!, c],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              BoxShadow(color: dark, offset: Offset(0, _down ? 0 : 5)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  color: Colors.white,
                  size: 24,
                  shadows: shadow,
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: _G
                          .bold(17, Colors.white)
                          .copyWith(shadows: shadow),
                    ),
                    if (widget.sub != null)
                      Text(
                        widget.sub!,
                        textAlign: TextAlign.center,
                        style: _G.bold(
                          11,
                          Colors.white.withValues(alpha: 0.92),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 正解・不正解のときに飛び出す文字
class _Pop extends StatelessWidget {
  const _Pop({required this.text, required this.color, required this.icon});
  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 600),
    curve: Curves.elasticOut,
    builder: (_, t, child) =>
        Transform.scale(scale: 0.4 + 0.6 * t, child: child),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 36),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: _G
                .bold(26, color)
                .copyWith(
                  shadows: const [
                    Shadow(color: Colors.white, offset: Offset(2, 2)),
                    Shadow(color: Colors.white, offset: Offset(-2, -2)),
                  ],
                ),
          ),
        ),
      ],
    ),
  );
}

/// ゲームらしい結果ダイアログ
Future<void> _gameDialog(
  BuildContext context, {
  required IconData icon,
  required Color color,
  required String title,
  required List<String> lines,
  bool party = false,
  int? stars,
  List<(String, int)> counts = const [],
}) => showDialog<void>(
  context: context,
  builder: (c) => Dialog(
    backgroundColor: Colors.transparent,
    child: _Panel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (party)
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.star_rounded, color: _G.gold, size: 26),
                Icon(Icons.auto_awesome, color: _G.pink, size: 22),
                Icon(Icons.star_rounded, color: _G.gold, size: 26),
              ],
            ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (_, t, child) => Transform.scale(scale: t, child: child),
            child: _Badge(icon, color, size: 76),
          ),
          if (stars != null) _Stars(stars),
          const SizedBox(height: 6),
          Text(title, textAlign: TextAlign.center, style: _G.bold(22)),
          const SizedBox(height: 8),
          for (final (i, (label, n)) in counts.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(label, style: _G.bold(15, _G.soft))),
                  _CountUp(
                    n,
                    delay: i * 0.15,
                    prefix: '+',
                    style: _G.bold(18, _G.coin),
                  ),
                ],
              ),
            ),
          if (counts.length > 1) ...[
            const Divider(),
            Row(
              children: [
                Expanded(child: Text('合計', style: _G.bold(17))),
                const Icon(Icons.monetization_on_rounded, color: _G.gold),
                const SizedBox(width: 4),
                _CountUp(
                  counts.fold(0, (a, e) => a + e.$2),
                  delay: counts.length * 0.15,
                  prefix: '+',
                  style: _G.bold(26, _G.coin),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Text(
            lines.join('\n'),
            key: const ValueKey('city-day-report'),
            textAlign: TextAlign.center,
            style: _G.bold(15, const Color(0xFF5B5480)),
          ),
          const SizedBox(height: 14),
          _GameButton(
            key: const ValueKey('city-day-ok'),
            label: 'OK!',
            color: _G.green,
            onTap: () => Navigator.pop(c),
          ),
        ],
      ),
    ),
  ),
);

/// 星（0〜3）を1つずつはずませて出す
class _Stars extends StatelessWidget {
  const _Stars(this.n);
  final int n;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: const ValueKey('city-stars'),
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1200),
    builder: (_, t, _) => Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          () {
            final local = ((t - i * 0.25) / 0.4).clamp(0.0, 1.0);
            final on = i < n;
            return Transform.translate(
              offset: Offset(0, i == 1 ? -8 : 0),
              child: Transform.scale(
                scale: on ? Curves.elasticOut.transform(local) : 1,
                child: Icon(
                  Icons.star_rounded,
                  size: i == 1 ? 54 : 42,
                  color: on ? _G.gold : const Color(0xFFDDD8EE),
                  shadows: on
                      ? const [Shadow(color: Color(0x55FF8A3D), blurRadius: 8)]
                      : null,
                ),
              ),
            );
          }(),
      ],
    ),
  );
}

/// 数を 0 から数えあげて見せる（値が変わったら、前の値から数える）
class _CountUp extends StatelessWidget {
  const _CountUp(
    this.value, {
    required this.style,
    this.delay = 0,
    this.prefix = '',
    this.from,
  });
  final int value;
  final TextStyle style;

  /// 始まるまでの割合（0〜1、全体 1.2 秒の中で）
  final double delay;
  final String prefix;

  /// はじめの値（null なら 0）
  final int? from;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: (from ?? 0).toDouble(), end: value.toDouble()),
    duration: const Duration(milliseconds: 1200),
    curve: Interval(delay.clamp(0, 0.8), 1, curve: Curves.easeOutCubic),
    builder: (_, v, _) => Text('$prefix${v.round()}', style: style),
  );
}

// ─────────────────────────────────────────────────────────────
// はじめの画面
// ─────────────────────────────────────────────────────────────

/// ワードシティのはじめの画面：単語帳・範囲・モード（シナリオ・自由モード）を選ぶ
class WordCityHomeScreen extends StatefulWidget {
  const WordCityHomeScreen({super.key});

  @override
  State<WordCityHomeScreen> createState() => _WordCityHomeScreenState();
}

class _WordCityHomeScreenState extends State<WordCityHomeScreen> {
  WordCityStore get _store =>
      WordCityStore(RpgServices.of(context).personalBooks.prefs);

  VocabStore get _vocab => VocabStore.of(RpgServices.of(context).personalBooks);

  Future<void> _go(String id, WordCity Function() create) async {
    final store = _store;
    await store.save(store.load(id) ?? create());
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => CityScreen(cityId: id)));
    if (mounted) setState(() {});
  }

  Future<void> _editRange(int last) async {
    final (a, b) = _store.range(last);
    final from = TextEditingController(text: '$a');
    final to = TextEditingController(text: '$b');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('出題する ${_store.book.label} の範囲'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('city-range-from'),
                controller: from,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'から'),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('〜'),
            ),
            Expanded(
              child: TextField(
                key: const ValueKey('city-range-to'),
                controller: to,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: 'まで（最大 $last）'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const ValueKey('city-range-ok'),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('決める'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final x = int.tryParse(from.text) ?? 1, y = int.tryParse(to.text) ?? last;
    await _store.setRange(min(x, y).clamp(1, last), max(x, y).clamp(1, last));
    if (mounted) setState(() {});
  }

  static const _stageLooks = [
    (Icons.grass_rounded, Color(0xFF2EAD5B)),
    (Icons.factory_rounded, Color(0xFF8D7B68)),
    (Icons.anchor_rounded, Color(0xFF1E9BE0)),
    (Icons.school_rounded, Color(0xFF7A5CFF)),
    (Icons.cell_tower_rounded, Color(0xFFE0A100)),
  ];

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final which = store.book;
    final book = _open(_vocab, which);
    return Scaffold(
      body: _GameBg(
        colors: _G.sky,
        child: Column(
          children: [
            const _TopBar(
              title: WordCityText.title,
              icon: Icons.location_city_rounded,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                children: [
                  _Panel(
                    child: Text(
                      WordCityText.howTo,
                      style: _G.bold(13, const Color(0xFF5B5480)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final b in CityBook.values)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: _GameButton(
                              key: ValueKey('city-book-${b.id}'),
                              label: b.label,
                              icon: Icons.menu_book_rounded,
                              sub: _open(_vocab, b) == null ? '未開放' : null,
                              color: b == which
                                  ? _G.purple
                                  : const Color(0xFFB5ACD6),
                              onTap: () async {
                                await store.setBook(b);
                                setState(() {});
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (book == null) ...[
                    _Panel(
                      child: Text(
                        WordCityText.needBook(which.label),
                        key: const ValueKey('city-need-leap'),
                        style: _G.bold(14),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _GameButton(
                      label: '単語帳を開く',
                      icon: Icons.key_rounded,
                      color: _G.blue,
                      onTap: () => Navigator.of(context)
                          .push(
                            MaterialPageRoute<void>(
                              builder: (_) => VocabHome(
                                books: RpgServices.of(context).personalBooks,
                              ),
                            ),
                          )
                          .then((_) => setState(() {})),
                    ),
                  ] else ...[
                    () {
                      final last = _last(book);
                      final (a, b) = store.range(last);
                      return _GameButton(
                        key: const ValueKey('city-range'),
                        label: '出題範囲：${which.label} $a〜$b',
                        sub: 'タップで変える（20語以上）',
                        icon: Icons.track_changes_rounded,
                        color: _G.blue,
                        onTap: () => _editRange(last),
                      );
                    }(),
                    const SizedBox(height: 16),
                    const _Heading(Icons.all_inclusive_rounded, '自由モード（無制限）'),
                    _CityCard(
                      key: const ValueKey('city-free'),
                      icon: Icons.all_inclusive_rounded,
                      color: _G.orange,
                      title: '自由に街をつくる',
                      subtitle: '日数の制限なし。どこまで大きくできるか！',
                      city: store.load('free'),
                      onTap: () => _go('free', WordCity.free),
                    ),
                    const SizedBox(height: 16),
                    const _Heading(Icons.emoji_events_rounded, 'シナリオ（クリア条件つき）'),
                    for (final (i, s) in CityScenario.all.indexed)
                      _CityCard(
                        key: ValueKey('city-scenario-${s.id}'),
                        icon: _stageLooks[i % 5].$1,
                        color: _stageLooks[i % 5].$2,
                        title: 'STAGE ${i + 1}　${s.title}',
                        subtitle: '${s.goal}（${s.days}日以内）',
                        city: store.load(s.id),
                        onTap: () => _go(s.id, () => WordCity.scenario(s)),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Icon(icon, color: _G.ink),
        const SizedBox(width: 6),
        Text(text, style: _G.bold(18)),
      ],
    ),
  );
}

class _CityCard extends StatelessWidget {
  const _CityCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.city,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final WordCity? city;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = city;
    final (status, statusColor) = c == null
        ? ('NEW!', _G.orange)
        : c.cleared
        ? ('CLEAR（${c.clearedDay}日目）', _G.green)
        : c.failed
        ? ('日数切れ…やりなおせる', _G.red)
        : ('${c.day}日目・人口${c.population}', _G.blue);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: _Panel(
          padding: 12,
          child: Row(
            children: [
              _Badge(icon, color, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: _G.bold(16)),
                    Text(subtitle, style: _G.bold(12, _G.soft)),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(status, style: _G.bold(11, Colors.white)),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.play_circle_fill_rounded,
                color: _G.orange,
                size: 36,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// 街の画面
// ─────────────────────────────────────────────────────────────

/// 街の画面
class CityScreen extends StatefulWidget {
  const CityScreen({super.key, required this.cityId, this.random});

  final String cityId;

  /// テスト用
  final Random? random;

  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen> {
  late WordCity _city;
  var _loaded = false;
  late final Random _rng = widget.random ?? Random();
  var _shownClear = false;

  /// さっき建てた・レベルを上げた区画（はずむ演出）
  int? _bounce;

  /// もう見せた街の規模（上がったら演出）・受け取れるミッションの数
  var _rankSeen = 0;
  var _claimSeen = 0;

  /// 画面の上に出る短いお知らせ
  ({int n, IconData icon, Color color, String text})? _toast;

  DateTime? _toastAt;

  /// お知らせを出す（すぐあとに続いたときは、前のお知らせの下に足す）
  void _say(String text, IconData icon, Color color) {
    final now = DateTime.now();
    final prev = _toast;
    final join =
        prev != null &&
        _toastAt != null &&
        now.difference(_toastAt!) < const Duration(milliseconds: 1500);
    _toastAt = now;
    setState(
      () => _toast = (
        n: (prev?.n ?? 0) + 1,
        icon: join ? prev.icon : icon,
        color: join ? prev.color : color,
        text: join ? '${prev.text}\n$text' : text,
      ),
    );
  }

  WordCityStore get _store =>
      WordCityStore(RpgServices.of(context).personalBooks.prefs);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _city = _store.load(widget.cityId) ?? WordCity.free();
    // 前にクリアした街を開いたときは、クリアの演出を出さない
    _shownClear = _city.cleared;
    _rankSeen = _city.rankLevel;
    _claimSeen = _city.claimable.length;
  }

  /// 街が変わったあと：クリア・規模アップ・ミッション達成を知らせる
  Future<void> _afterChange() async {
    await _celebrate();
    if (!mounted) return;
    final r = _city.rankLevel;
    if (r > _rankSeen) {
      final from = WordCity.ranks[_rankSeen].$2;
      _rankSeen = r;
      unawaited(HapticFeedback.heavyImpact());
      await _gameDialog(
        context,
        icon: Icons.location_city_rounded,
        color: _G.purple,
        title: 'RANK UP!!',
        party: true,
        lines: [
          '$from → ${_city.rank}',
          '人口 ${_city.population}人',
          if (_city.nextRank case (final p, final name)) '次は「$name」（人口$p人）',
        ],
      );
      if (!mounted) return;
    }
    final m = _city.claimable.length;
    if (m > _claimSeen) {
      _say('ミッション達成！ごほうびを受け取ろう', Icons.flag_rounded, _G.green);
    }
    _claimSeen = m;
  }

  List<VocabCard> get _cards {
    final store = _store;
    final book = _open(
      VocabStore.of(RpgServices.of(context).personalBooks),
      store.book,
    );
    if (book == null) return const [];
    final (a, b) = store.range(_last(book));
    final inRange = [
      for (final c in book.cards)
        if ((c.number ?? 0) >= a && (c.number ?? 0) <= b) c,
    ];
    return inRange.length >= 20 ? inRange : book.cards;
  }

  Future<void> _save() => _store.save(_city);

  /// 単語帳の学習記録（そろそろ忘れそうな語・まちがえた語を先に出し、答えを残す）
  (VocabStore, String, BookProgress)? _memory() {
    final vs = VocabStore.of(RpgServices.of(context).personalBooks);
    final book = _open(vs, _store.book);
    if (book == null) return null;
    return (vs, book.id, vs.progress(book.id));
  }

  /// 1回目の答えを学習記録に残す
  void Function(VocabCard, Rating) _recorder(
    BookProgress progress,
    VocabSkill skill,
  ) => (card, rating) {
    progress.record(
      cardId: card.id,
      skill: skill,
      rating: rating,
      now: DateTime.now(),
      isNew: progress.cards[card.id]?.skills[skill] == null,
    );
  };

  bool get _locked => _city.failed;

  Future<void> _play(bool spelling) async {
    final cards = _cards;
    if (cards.length < 6) return;
    final quiz = CityQuiz(cards, random: _rng);
    final started = DateTime.now();
    final skill = spelling ? VocabSkill.spelling : VocabSkill.meaning;
    final mem = _memory();
    final words = quiz.pick(
      WordCity.roundSize,
      progress: mem?.$3,
      now: started,
      skill: skill,
    );
    final onAnswer = mem == null ? null : _recorder(mem.$3, skill);
    final reward = _city.reward(
      spelling ? WordCity.spellingReward : WordCity.meaningReward,
    );
    final score = await Navigator.of(context).push<CityScore>(
      MaterialPageRoute(
        builder: (_) => spelling
            ? CitySpellingRound(
                quiz: quiz,
                reward: reward,
                words: words,
                onAnswer: onAnswer,
              )
            : CityMeaningRound(
                quiz: quiz,
                reward: reward,
                words: words,
                onAnswer: onAnswer,
              ),
      ),
    );
    if (mem != null) await mem.$1.saveProgress(mem.$2);
    if (score == null || !mounted) return;
    final correct = score.correct;
    unawaited(
      RpgServices.of(context).studyLog.add(
        'english',
        spent: DateTime.now().difference(started),
        answered: WordCity.roundSize,
        correct: correct,
      ),
    );
    final base = _city.reward(
      spelling ? WordCity.spellingReward : WordCity.meaningReward,
    );
    final best = _city.bestCombo;
    _city.earn(
      spelling ? WordCity.spellingReward : WordCity.meaningReward,
      correct,
      partial: score.partial,
      combo: score.combo,
      best: score.best,
    );
    final perfect = correct >= WordCity.roundSize;
    final day = _city.endDay();
    await _save();
    if (!mounted) return;
    setState(() {});
    unawaited(
      perfect ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact(),
    );
    await _report(
      icon: perfect
          ? Icons.workspace_premium_rounded
          : correct >= 8
          ? Icons.star_rounded
          : correct >= 5
          ? Icons.monetization_on_rounded
          : Icons.fitness_center_rounded,
      color: correct >= 5 ? _G.coin : _G.blue,
      title: perfect ? 'PERFECT!!' : '$correct / ${WordCity.roundSize} 問正解！',
      party: perfect,
      stars: perfect
          ? 3
          : correct >= 8
          ? 2
          : correct >= 5
          ? 1
          : 0,
      counts: [
        ('正解の報酬', base * correct),
        if (score.partial > 0) ('部分点', (base * score.partial).round()),
        if (score.combo > 0) ('コンボボーナス', score.combo),
        if (perfect) ('PERFECTボーナス', WordCity.perfectBonus),
        ('1日の収入', day.income),
      ],
      lines: [
        if (score.best > best && score.best >= 3) '最長コンボ更新！ ${score.best}コンボ',
        if (day.produced > 0) '資材 +${day.produced}',
      ],
    );
  }

  Future<void> _battle() async {
    final rival = await showModalBottomSheet<RivalMayor>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => _Panel(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ライバル市長に挑戦', style: _G.bold(20), textAlign: TextAlign.center),
            Text(
              '意味の4択10問。正解数が多いほうの勝ち！勝つと有利な値段で貿易できる',
              style: _G.bold(12, _G.soft),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            for (final r in RivalMayor.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _GameButton(
                  key: ValueKey('city-rival-${r.name}'),
                  icon: _rivalLook(r).$1,
                  label: '${r.city}（${r.level}）',
                  sub:
                      '勝つと 賞金${r.prize}・資材を${r.buy}で買える/${r.sell}で売れる×${r.trades}回',
                  color: _rivalLook(r).$2,
                  onTap: () => Navigator.pop(c, r),
                ),
              ),
          ],
        ),
      ),
    );
    if (rival == null || !mounted) return;
    final quiz = CityQuiz(_cards, random: _rng);
    final theirs = rival.play(WordCity.roundSize, _rng);
    final mem = _memory();
    final words = quiz.pick(
      WordCity.roundSize,
      progress: mem?.$3,
      now: DateTime.now(),
    );
    final mine = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => CityBattleRound(
          quiz: quiz,
          rival: rival,
          theirs: theirs,
          words: words,
          onAnswer: mem == null ? null : _recorder(mem.$3, VocabSkill.meaning),
        ),
      ),
    );
    if (mem != null) await mem.$1.saveProgress(mem.$2);
    if (mine == null || !mounted) return;
    final r = _city.battle(rival, mine, theirs);
    final day = _city.endDay();
    await _save();
    if (!mounted) return;
    setState(() {});
    await _report(
      icon: r.win
          ? Icons.emoji_events_rounded
          : Icons.sentiment_dissatisfied_rounded,
      color: r.win ? _G.coin : _G.soft,
      title: r.win ? 'WIN!! ${rival.city}に勝利！' : 'LOSE… ${rival.city}に負けた',
      party: r.win,
      lines: [
        'あなた $mine 問 vs ${rival.city} $theirs 問',
        r.win
            ? '賞金 +${r.prize} コイン・有利な貿易 ${rival.trades}回'
            : '参加賞 +${r.prize} コイン',
        '収入 +${day.income} コイン',
        if (day.produced > 0) '資材 +${day.produced}',
      ],
    );
  }

  Future<void> _report({
    required IconData icon,
    required Color color,
    required String title,
    required List<String> lines,
    bool party = false,
    int? stars,
    List<(String, int)> counts = const [],
  }) async {
    await _gameDialog(
      context,
      icon: icon,
      color: color,
      title: title,
      party: party,
      stars: stars,
      counts: counts,
      lines: [
        ...lines,
        '→ ${_city.day}日目へ',
        if (_city.failed) '\n日数を使い切りました…右上のボタンでやりなおせます',
      ],
    );
    if (mounted) await _afterChange();
  }

  /// シナリオをクリアした瞬間だけ出す
  Future<void> _celebrate() async {
    if (!_city.cleared || _city.scenario == null || _shownClear) return;
    _shownClear = true;
    await _gameDialog(
      context,
      icon: Icons.emoji_events_rounded,
      color: _G.coin,
      title: 'STAGE CLEAR!!',
      party: true,
      lines: [
        '「${_city.scenario!.title}」をクリア！',
        '${_city.clearedDay}日目で達成',
        'このまま街づくりを続けられます',
      ],
    );
  }

  Future<void> _trade() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final d = _city.deal;
          Widget row(
            IconData icon,
            String label,
            String? Function(int n) act,
            String key,
            Color color,
          ) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                _Badge(icon, color, size: 34),
                const SizedBox(width: 8),
                Expanded(child: Text(label, style: _G.bold(14))),
                for (final n in [1, 10])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _GameButton(
                      key: ValueKey('$key-$n'),
                      label: '×$n',
                      color: color,
                      onTap: () {
                        final e = act(n);
                        if (e != null) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(content: Text(e)));
                        }
                        unawaited(_save());
                        set(() {});
                        setState(() {});
                      },
                    ),
                  ),
              ],
            ),
          );
          return _Panel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.directions_boat_rounded, color: _G.blue),
                    const SizedBox(width: 6),
                    Text('貿易', style: _G.bold(22)),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: d == null
                        ? const Color(0xFFF1EEFF)
                        : const Color(0xFFFFF1C9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    d == null
                        ? '市場の値段で売り買い。ライバル市長に勝つと、もっと有利な値段に！'
                        : '${d.rival.city}との有利な貿易（あと${d.remaining}回）',
                    key: const ValueKey('city-trade-deal'),
                    style: _G.bold(13),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    _Chip(
                      Icons.monetization_on_rounded,
                      _G.coin,
                      '${_city.coins}',
                    ),
                    _Chip(
                      Icons.view_in_ar_rounded,
                      _G.brick,
                      '${_city.materials}',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                row(
                  Icons.shopping_cart_rounded,
                  '資材を買う（1つ ${_city.buyPrice}コイン）',
                  _city.buy,
                  'city-buy',
                  _G.blue,
                ),
                row(
                  Icons.sell_rounded,
                  '資材を売る（1つ ${_city.sellPrice}コイン）',
                  _city.sell,
                  'city-sell',
                  _G.orange,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _tile(int cell) async {
    final t = _city.tiles[cell];
    final pop = _city.population, income = _city.income;
    String costText(({int coins, int materials}) c) =>
        '${c.coins}コイン${c.materials > 0 ? '・資材${c.materials}' : ''}';
    final changed = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(c).size.height * 0.8,
        ),
        child: _Panel(
          child: ListView(
            shrinkWrap: true,
            children: t == null
                ? [
                    Text(
                      'なにを建てる？',
                      style: _G.bold(20),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    for (final b in CityBuildingType.values) ...[
                      if (b == CityBuildingType.road)
                        const _Heading(Icons.park_rounded, '飾り・地面'),
                      if (b == CityBuildingType.custom)
                        const _Heading(
                          Icons.view_in_ar_rounded,
                          'ブロック建築（自由につくる）',
                        ),
                      () {
                        final err = _city.canBuild(cell, b);
                        return Opacity(
                          opacity: err == null ? 1 : 0.45,
                          child: InkWell(
                            key: ValueKey('city-build-${b.name}'),
                            borderRadius: BorderRadius.circular(16),
                            onTap: err != null
                                ? null
                                : () {
                                    _city.build(cell, b);
                                    Navigator.pop(c, true);
                                  },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  _model(CityTile(b), 56),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(b.label, style: _G.bold(16)),
                                        Text(
                                          b.effect,
                                          style: _G.bold(11, _G.soft),
                                        ),
                                        if (err != null)
                                          Text(err, style: _G.bold(11, _G.red)),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    costText(b.costFor(1)),
                                    style: _G.bold(12),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }(),
                    ],
                  ]
                : [
                    Center(child: _model(t, 150)),
                    const SizedBox(height: 6),
                    Text(
                      t.type.maxLevel > 1
                          ? '${t.type.label}　Lv.${t.level}'
                          : t.type == CityBuildingType.custom
                          ? '${t.type.label}（${t.blockCount}こ）'
                          : t.type.label,
                      style: _G.bold(20),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      t.type.effect,
                      style: _G.bold(12, _G.soft),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    if (t.level < t.type.maxLevel)
                      () {
                        final err = _city.canUpgrade(cell);
                        return _GameButton(
                          key: const ValueKey('city-upgrade'),
                          icon: Icons.upgrade_rounded,
                          label: 'Lv.${t.level + 1} にする',
                          sub:
                              '${costText(t.type.costFor(t.level + 1))}${err == null ? '' : '　$err'}',
                          color: _G.green,
                          onTap: err != null
                              ? null
                              : () {
                                  _city.upgrade(cell);
                                  Navigator.pop(c, true);
                                },
                        );
                      }(),
                    if (t.type == CityBuildingType.custom)
                      _GameButton(
                        key: const ValueKey('city-edit-blocks'),
                        icon: Icons.view_in_ar_rounded,
                        label: 'ブロックでつくる',
                        sub: '人口+${t.pop}・人口+${t.happy}%',
                        color: _G.purple,
                        onTap: () => Navigator.pop(c, 'blocks'),
                      ),
                    if (!t.type.connects &&
                        t.type != CityBuildingType.custom) ...[
                      const SizedBox(height: 8),
                      _GameButton(
                        key: const ValueKey('city-flip'),
                        icon: Icons.flip_rounded,
                        label: '向きを変える',
                        color: _G.blue,
                        onTap: () {
                          _city.flip(cell);
                          Navigator.pop(c, 'flip');
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    _GameButton(
                      key: const ValueKey('city-demolish'),
                      icon: Icons.delete_forever_rounded,
                      label: 'とりこわす',
                      sub: t.type == CityBuildingType.custom
                          ? '費用の半分と、ブロックの代金がもどる'
                          : '費用の半分がもどる',
                      color: _G.red,
                      onTap: () {
                        _city.demolish(cell);
                        Navigator.pop(c, false);
                      },
                    ),
                  ],
          ),
        ),
      ),
    );
    await _save();
    if (!mounted) return;
    setState(
      () => _bounce = changed == true || changed == 'flip' ? cell : null,
    );
    final now = _city.tiles[cell];
    if (changed == 'blocks' ||
        (changed == true &&
            t == null &&
            now?.type == CityBuildingType.custom)) {
      await _editBlocks(cell);
      return;
    }
    if (changed == true) {
      unawaited(HapticFeedback.mediumImpact());
      final dp = _city.population - pop, di = _city.income - income;
      _say(
        [
          t == null ? '完成！' : 'レベルアップ！',
          if (dp > 0) '人口 +$dp',
          if (di > 0) '収入 +$di',
        ].join('　'),
        Icons.construction_rounded,
        _G.orange,
      );
    }
    await _afterChange();
  }

  /// ブロック建築の画面を開き、保存したらブロックの代金をはらう
  Future<void> _editBlocks(int cell) async {
    final t = _city.tiles[cell];
    if (t == null || t.type != CityBuildingType.custom) return;
    final pop = _city.population;
    final b = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CityBlockEditor(
          blocks: t.blocks ?? CityBlocks.empty,
          coins: _city.coins,
        ),
      ),
    );
    if (b == null || !mounted) return;
    final err = _city.saveBlocks(cell, b);
    if (err != null) {
      _say(err, Icons.error_outline_rounded, _G.red);
      return;
    }
    await _save();
    if (!mounted) return;
    setState(() => _bounce = cell);
    unawaited(HapticFeedback.mediumImpact());
    final dp = _city.population - pop;
    _say(
      ['ブロック建築を保存！', if (dp > 0) '人口 +$dp'].join('　'),
      Icons.view_in_ar_rounded,
      _G.purple,
    );
    await _afterChange();
  }

  /// すぐ置くモード：選んだものを、空き地をタップするだけで置く
  CityBuildingType? _brush;
  var _eraser = false;

  Future<void> _tapCell(int cell) async {
    final t = _city.tiles[cell];
    if (_eraser) {
      if (t == null) return;
      _city.demolish(cell);
      await _save();
      if (mounted) setState(() {});
      return;
    }
    final b = _brush;
    if (b == null || t != null) return _tile(cell);
    final pop = _city.population;
    final err = _city.build(cell, b);
    if (err != null) {
      _say(err, Icons.error_outline_rounded, _G.red);
      return;
    }
    await _save();
    if (!mounted) return;
    setState(() => _bounce = cell);
    unawaited(HapticFeedback.lightImpact());
    if (b == CityBuildingType.custom) {
      await _editBlocks(cell);
      return;
    }
    final dp = _city.population - pop;
    if (dp > 0) _say('人口 +$dp', Icons.groups_rounded, _G.pink);
    await _afterChange();
  }

  /// 土地を広げる
  Future<void> _expand() async {
    final err = _city.expand();
    if (err != null) {
      _say(err, Icons.error_outline_rounded, _G.red);
      return;
    }
    await _save();
    if (!mounted) return;
    setState(() {});
    unawaited(HapticFeedback.heavyImpact());
    await _gameDialog(
      context,
      icon: Icons.landscape_rounded,
      color: _G.green,
      title: '土地が広がった！',
      party: true,
      lines: ['${_city.size}×${_city.size} になりました', '新しい土地に街を広げよう'],
    );
    if (mounted) await _afterChange();
  }

  /// すぐ置くモードのボタン
  Widget _brushBar() {
    Widget chip(
      String key,
      Widget icon,
      String label,
      bool on,
      VoidCallback tap, {
      String? sub,
    }) => Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        key: ValueKey(key),
        onTap: tap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 66,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: on ? const Color(0xFFFFF1B8) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: on ? _G.coin : const Color(0xFFE3DFF2),
              width: 2.5,
            ),
          ),
          child: Column(
            children: [
              SizedBox(height: 40, child: icon),
              Text(label, style: _G.bold(10), maxLines: 1),
              if (sub != null) Text(sub, style: _G.bold(9, _G.soft)),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _eraser
              ? '消すモード：建物をタップすると とりこわす'
              : _brush == null
              ? 'すぐ置く：選んでから空き地をタップ'
              : 'すぐ置く：「${_brush!.label}」を空き地をタップして置く',
          style: _G.bold(12, const Color(0xFF3D3670)),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              chip(
                'city-brush-off',
                const Icon(Icons.touch_app_rounded, size: 32, color: _G.ink),
                'えらぶ',
                _brush == null && !_eraser,
                () => setState(() {
                  _brush = null;
                  _eraser = false;
                }),
              ),
              chip(
                'city-brush-erase',
                const Icon(Icons.delete_rounded, size: 32, color: _G.red),
                '消す',
                _eraser,
                () => setState(() {
                  _brush = null;
                  _eraser = true;
                }),
              ),
              for (final b in [
                for (final b in CityBuildingType.values)
                  if (b.decor) b,
                CityBuildingType.custom,
                for (final b in CityBuildingType.values)
                  if (!b.decor && b != CityBuildingType.custom) b,
              ])
                chip(
                  'city-brush-${b.name}',
                  _model(CityTile(b), 40),
                  b.label,
                  _brush == b,
                  () => setState(() {
                    _brush = b;
                    _eraser = false;
                  }),
                  sub: '${b.coins}コイン',
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// ミッションの一覧。達成したものはごほうびを受け取れる
  Future<void> _missions() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(c).size.height * 0.85,
          ),
          child: _Panel(
            child: ListView(
              shrinkWrap: true,
              children: [
                Text('ミッション', style: _G.bold(22), textAlign: TextAlign.center),
                Text(
                  '${_city.claimed.length} / ${CityMission.all.length} 達成',
                  style: _G.bold(12, _G.soft),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                for (final m in [
                  // 受け取れるもの → まだのもの → 受け取ったもの
                  ..._city.claimable,
                  for (final m in CityMission.all)
                    if (!m.done(_city) && !_city.claimed.contains(m.id)) m,
                  for (final m in CityMission.all)
                    if (_city.claimed.contains(m.id)) m,
                ])
                  _MissionRow(
                    mission: m,
                    city: _city,
                    onClaim: () async {
                      if (_city.claim(m) != null) return;
                      unawaited(HapticFeedback.heavyImpact());
                      await _save();
                      _claimSeen = _city.claimable.length;
                      set(() {});
                      if (mounted) setState(() {});
                      if (!c.mounted) return;
                      await _gameDialog(
                        c,
                        icon: Icons.redeem_rounded,
                        color: _G.green,
                        title: 'MISSION CLEAR!',
                        party: true,
                        counts: [('ごほうび', m.coins)],
                        lines: [
                          m.title,
                          if (m.materials > 0) '資材 +${m.materials}',
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {});
    await _afterChange();
  }

  Future<void> _restart() async {
    final s = _city.scenario;
    _city = s == null ? WordCity.free() : WordCity.scenario(s);
    _shownClear = false;
    _rankSeen = 0;
    _claimSeen = 0;
    await _save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = _city;
    final s = c.scenario;
    final toast = _toast;
    return Scaffold(
      body: Stack(
        children: [
          _cityBody(c, s),
          if (toast != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 60,
              left: 16,
              right: 16,
              child: IgnorePointer(
                child: _Toast(
                  key: ValueKey('city-toast-${toast.n}'),
                  icon: toast.icon,
                  color: toast.color,
                  text: toast.text,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cityBody(WordCity c, CityScenario? s) {
    return Builder(
      builder: (context) => _GameBg(
        colors: _G.sky,
        child: Column(
          children: [
            _TopBar(
              title: s == null ? '自由モード' : s.title,
              icon: s == null
                  ? Icons.all_inclusive_rounded
                  : Icons.emoji_events_rounded,
              trailing: IconButton(
                tooltip: 'はじめからやりなおす',
                icon: const Icon(Icons.restart_alt_rounded, color: _G.ink),
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (d) => AlertDialog(
                      content: const Text('この街をはじめからやりなおしますか？'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d, false),
                          child: const Text('やめる'),
                        ),
                        FilledButton(
                          key: const ValueKey('city-restart-ok'),
                          onPressed: () => Navigator.pop(d, true),
                          child: const Text('やりなおす'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) await _restart();
                },
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 32),
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      _Chip(
                        Icons.monetization_on_rounded,
                        _G.coin,
                        '${c.coins}',
                        count: c.coins,
                        key: const ValueKey('city-coins'),
                      ),
                      _Chip(
                        Icons.view_in_ar_rounded,
                        _G.brick,
                        '${c.materials}',
                        count: c.materials,
                        key: const ValueKey('city-materials'),
                      ),
                      _Chip(
                        Icons.groups_rounded,
                        _G.pink,
                        '${c.population}（${c.rank}）',
                        key: const ValueKey('city-pop'),
                      ),
                      _Chip(
                        Icons.calendar_month_rounded,
                        _G.blue,
                        s == null ? '${c.day}日目' : '${c.day}/${s.days}日',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '1日の収入 ${c.income}コイン・資材 ${c.production}・報酬 +${c.bonus}%'
                    '${c.deal == null ? '' : '・${c.deal!.rival.city}と有利な貿易あと${c.deal!.remaining}回'}',
                    textAlign: TextAlign.center,
                    style: _G.bold(11, const Color(0xFF3D3670)),
                  ),
                  if (c.nextRank case (final need, final name)) ...[
                    const SizedBox(height: 6),
                    _RankBar(
                      key: const ValueKey('city-rank'),
                      rank: c.rank,
                      next: name,
                      value: () {
                        final from = WordCity.ranks[c.rankLevel].$1;
                        return (c.population - from) / (need - from);
                      }(),
                      left: need - c.population,
                    ),
                  ],
                  if (s != null) ...[
                    const SizedBox(height: 6),
                    _Panel(
                      padding: 10,
                      color: c.cleared
                          ? const Color(0xFFD8FFE4)
                          : c.failed
                          ? const Color(0xFFFFE0E6)
                          : Colors.white,
                      child: Column(
                        key: const ValueKey('city-goal'),
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.flag_rounded,
                                color: _G.red,
                                size: 20,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  'クリア条件：${s.goal}',
                                  style: _G.bold(14),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (c.cleared)
                            Text(
                              '${c.clearedDay}日目にクリア！このまま続けられます',
                              style: _G.bold(12, _G.green),
                            )
                          else if (c.failed)
                            Text(
                              '日数を使い切りました…右上のボタンでやりなおせます',
                              style: _G.bold(12, _G.red),
                            )
                          else
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: (c.day - 1) / s.days,
                                minHeight: 10,
                                color: _G.orange,
                                backgroundColor: const Color(0xFFFFE6CF),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9F6FF),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x44000000),
                          blurRadius: 12,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 3 + (c.size - WordCity.startSize) / 2,
                        child: _IsoBoard(
                          city: c,
                          bounce: _bounce,
                          onTap: _locked ? null : _tapCell,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (!_locked) _brushBar(),
                  if (c.nextLand case final n? when !_locked) ...[
                    const SizedBox(height: 6),
                    _GameButton(
                      key: const ValueKey('city-expand'),
                      icon: Icons.landscape_rounded,
                      label: '土地を広げる（${n.size}×${n.size}）',
                      sub:
                          '${n.coins}コイン${n.materials > 0 ? '・資材${n.materials}' : ''}',
                      color: const Color(0xFF8D6E3F),
                      onTap: _expand,
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _GameButton(
                          key: const ValueKey('city-meaning'),
                          icon: Icons.checklist_rounded,
                          label: '意味編',
                          sub: '1問 ${c.reward(WordCity.meaningReward)}コイン',
                          color: _G.orange,
                          onTap: _locked ? null : () => _play(false),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _GameButton(
                          key: const ValueKey('city-spelling'),
                          icon: Icons.keyboard_rounded,
                          label: 'スペル編',
                          sub: '1問 ${c.reward(WordCity.spellingReward)}コイン',
                          color: _G.purple,
                          onTap: _locked ? null : () => _play(true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _GameButton(
                          key: const ValueKey('city-battle'),
                          icon: Icons.sports_martial_arts_rounded,
                          label: '対戦',
                          color: _G.pink,
                          onTap: _locked ? null : _battle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _GameButton(
                          key: const ValueKey('city-trade'),
                          icon: Icons.directions_boat_rounded,
                          label: '貿易',
                          color: _G.blue,
                          onTap: _locked ? null : _trade,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: _GameButton(
                          key: const ValueKey('city-missions'),
                          icon: Icons.flag_rounded,
                          label: 'ミッション',
                          sub: c.claimable.isEmpty
                              ? '${c.claimed.length} / ${CityMission.all.length} 達成'
                              : 'ごほうびを受け取れます！',
                          color: _G.green,
                          onTap: _missions,
                        ),
                      ),
                      if (c.claimable.isNotEmpty)
                        Positioned(
                          right: -4,
                          top: -8,
                          child: _Pulse(
                            child: Container(
                              key: const ValueKey('city-missions-badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _G.red,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                              ),
                              child: Text(
                                '${c.claimable.length}',
                                style: _G.bold(15, Colors.white),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '空き地をタップして建てよう！建物をタップするとレベルアップ・向きを変えられます。2本指で拡大できます',
                    textAlign: TextAlign.center,
                    style: _G.bold(12, const Color(0xFF3D3670)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 次の街の規模までのバー
class _RankBar extends StatelessWidget {
  const _RankBar({
    required this.rank,
    required this.next,
    required this.value,
    required this.left,
    super.key,
  });
  final String rank;
  final String next;
  final double value;
  final int left;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _Chip(Icons.location_city_rounded, _G.purple, rank),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '「$next」まで人口あと$left人',
              style: _G.bold(11, const Color(0xFF3D3670)),
            ),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: value.clamp(0, 1)),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 12,
                  color: _G.purple,
                  backgroundColor: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// ゆっくり大きく・小さくなる（目立たせたいバッジ）
class _Pulse extends StatelessWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.6, end: 1),
    duration: const Duration(milliseconds: 700),
    curve: Curves.elasticOut,
    builder: (_, v, c) => Transform.scale(scale: v, child: c),
    child: child,
  );
}

/// 画面の上に出て、少しして消えるお知らせ
class _Toast extends StatelessWidget {
  const _Toast({
    required this.icon,
    required this.color,
    required this.text,
    super.key,
  });
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 2200),
    builder: (_, t, child) {
      // 0〜0.15 で入ってきて、0.8〜1 で消える
      final inT = Curves.easeOutBack.transform((t / 0.15).clamp(0, 1));
      final out = ((1 - t) / 0.2).clamp(0.0, 1.0);
      return Opacity(
        opacity: out,
        child: Transform.translate(
          offset: Offset(0, -30 * (1 - inT)),
          child: child,
        ),
      );
    },
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              color: Color(0x44000000),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                style: _G.bold(15, Colors.white),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// ミッション1つ（進みぐあい・ごほうび・受け取るボタン）
class _MissionRow extends StatelessWidget {
  const _MissionRow({
    required this.mission,
    required this.city,
    required this.onClaim,
  });
  final CityMission mission;
  final WordCity city;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final m = mission;
    final got = city.claimed.contains(m.id);
    final done = m.done(city);
    final reward = [
      '${m.coins}コイン',
      if (m.materials > 0) '資材${m.materials}',
    ].join('・');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: got
            ? const Color(0xFFF1EFF8)
            : done
            ? const Color(0xFFFFF6D6)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: done && !got ? _G.gold : const Color(0xFFE3DFF2),
          width: 2.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            got
                ? Icons.check_circle_rounded
                : done
                ? Icons.redeem_rounded
                : Icons.flag_outlined,
            color: got
                ? _G.green
                : done
                ? _G.coin
                : _G.soft,
            size: 30,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.title, style: _G.bold(14)),
                Text('ごほうび：$reward', style: _G.bold(11, _G.soft)),
                if (!got) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: m.value(city) / m.target,
                      minHeight: 8,
                      color: done ? _G.coin : _G.blue,
                      backgroundColor: const Color(0xFFE9E6F5),
                    ),
                  ),
                  Text(
                    '${m.value(city)} / ${m.target}',
                    style: _G.bold(10, _G.soft),
                  ),
                ],
              ],
            ),
          ),
          if (done && !got)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: FilledButton(
                key: ValueKey('city-claim-${m.id}'),
                style: FilledButton.styleFrom(backgroundColor: _G.coin),
                onPressed: onClaim,
                child: const Text('受け取る'),
              ),
            ),
        ],
      ),
    );
  }
}

/// 3Dの区画を、ななめ上から見たジオラマのように並べた盤。
///
/// 画像（256×256）は、2×2の台座を平行投影で描いたもの。隣の区画は画像の上で
/// 右下へ（120.7, 64.0）、左下へ（−120.7, 64.0）ずれ、台座の中心は画像の（128, 175）にある。
class _IsoBoard extends StatelessWidget {
  const _IsoBoard({
    required this.city,
    required this.bounce,
    required this.onTap,
  });

  final WordCity city;
  Map<int, CityTile> get tiles => city.tiles;
  final int? bounce;
  final void Function(int cell)? onTap;

  static const _img = 256.0;
  static const _dx = 120.7;
  static const _dy = 64.0;
  static const _cx = 128.0;
  static const _cy = 175.0;
  static const _st = WordCity.stride;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final n = city.size;
      final s = box.maxWidth / ((n - 1) * 2 * _dx + _img);
      final h = ((n - 1) * 2 * _dy + _img) * s;
      // 区画の左上（画像の位置）。列 c は右下へ、行 r は左下へ進む
      Offset at(int c, int r) =>
          Offset((c - r + n - 1) * _dx * s, (c + r) * _dy * s);
      // 奥（c+r が小さい）から順に描く
      final order =
          [
            for (var r = 0; r < n; r++)
              for (var c = 0; c < n; c++) r * _st + c,
          ]..sort((a, b) {
            final ka = a % _st + a ~/ _st, kb = b % _st + b ~/ _st;
            return ka != kb ? ka - kb : a - b;
          });
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: onTap == null
            ? null
            : (d) {
                // 台座の中心（列0・行0）からのずれを、列と行に直す
                final o = at(0, 0) + Offset(_cx * s, _cy * s);
                final u = (d.localPosition.dx - o.dx) / (_dx * s);
                final v = (d.localPosition.dy - o.dy) / (_dy * s);
                final c = ((u + v) / 2).round(), r = ((v - u) / 2).round();
                if (c < 0 || r < 0 || c >= n || r >= n) return;
                onTap!(r * _st + c);
              },
        child: SizedBox(
          height: h,
          child: _CityClock(
            city: city,
            builder: (crowd) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (final i in order) ...[
                  () {
                    final p = at(i % _st, i ~/ _st);
                    final t = tiles[i];
                    final mask = city.connections(i);
                    return Positioned(
                      left: p.dx,
                      top: p.dy,
                      width: _img * s,
                      height: _img * s,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: TweenAnimationBuilder<double>(
                              key: ValueKey(
                                '${t?.type.name}${t?.level}${bounce == i}$mask${t?.flip}${t?.blocks?.hashCode}',
                              ),
                              tween: Tween(
                                begin: bounce == i ? 0.3 : 1,
                                end: 1,
                              ),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.elasticOut,
                              builder: (_, v, child) => Transform.scale(
                                scale: v,
                                alignment: Alignment(
                                  0,
                                  (_cy - _img / 2) / (_img / 2),
                                ),
                                child: child,
                              ),
                              child: _model(t, _img * s, mask: mask),
                            ),
                          ),
                          // タップの目じるし（テストで区画を見つけるため。タップは盤が受ける）
                          Positioned(
                            left: (_cx - 30) * s,
                            top: (_cy - 16) * s,
                            width: 60 * s,
                            height: 32 * s,
                            child: SizedBox(key: ValueKey('city-cell-$i')),
                          ),
                        ],
                      ),
                    );
                  }(),
                  // この区画にいる人・車・船
                  () {
                    final p = at(i % _st, i ~/ _st);
                    return Positioned(
                      left: p.dx,
                      top: p.dy,
                      width: _img * s,
                      height: _img * s,
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _LifePainter(crowd, i, p, s, n),
                        ),
                      ),
                    );
                  }(),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

// ─────────────────────────────────────────────────────────────
// 問題
// ─────────────────────────────────────────────────────────────

/// 問題の上の帯：何問目・コンボ・かせいだコイン
class _QuizHud extends StatelessWidget {
  const _QuizHud({
    required this.index,
    required this.total,
    required this.combo,
    required this.earned,
    this.retry = false,
  });
  final int index;
  final int total;
  final int combo;
  final int earned;

  /// まちがえた語の出し直し
  final bool retry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Column(
      children: [
        Row(
          children: [
            _Chip(Icons.help_rounded, _G.purple, '${index + 1}/$total'),
            if (retry) ...[
              const SizedBox(width: 6),
              const _Chip(Icons.replay_rounded, _G.pink, 'もう一度'),
            ],
            const Spacer(),
            if (combo >= 2)
              TweenAnimationBuilder<double>(
                key: ValueKey(combo),
                tween: Tween(begin: 1.6, end: 1),
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutBack,
                builder: (_, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          color: Color(0xFFFFF36B),
                        ),
                        Text(
                          '$combo COMBO',
                          style: _G
                              .bold(18, const Color(0xFFFFF36B))
                              .copyWith(shadows: _outline),
                        ),
                      ],
                    ),
                    if (WordCity.comboRate(combo) > 1)
                      Text(
                        '${WordCity.fever(combo) ? 'FEVER ' : ''}'
                        'コイン×${WordCity.comboRate(combo)}',
                        key: const ValueKey('city-combo-rate'),
                        style: _G
                            .bold(12, Colors.white)
                            .copyWith(shadows: _outline),
                      ),
                  ],
                ),
              ),
            const Spacer(),
            _Chip(Icons.monetization_on_rounded, _G.coin, '+$earned'),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: index / total,
            minHeight: 10,
            color: _G.gold,
            backgroundColor: Colors.white.withValues(alpha: 0.5),
          ),
        ),
      ],
    ),
  );
}

/// 1回の結果：全部正解した数、部分点の合計、コンボで上乗せされたお金、いちばん長いコンボ
typedef CityScore = ({int correct, double partial, int combo, int best});

/// コンボ・FEVER の計算と手ごたえ（意味編・スペル編で共通）
mixin _ComboRound<T extends StatefulWidget> on State<T> {
  var _combo = 0;
  var _best = 0;

  /// コンボで上乗せされたお金
  var _comboBonus = 0;

  /// さっきの問題でもらったお金（演出用）
  var _gain = 0;

  /// FEVER に入った瞬間
  var _feverStart = false;

  bool get _fever => WordCity.fever(_combo);

  /// 正解。1回目ならコンボの倍率をかけたお金をもらう
  void _hit(int reward, {required bool first}) {
    final was = _fever;
    _combo++;
    _best = max(_best, _combo);
    _feverStart = _fever && !was;
    _gain = 0;
    if (first) {
      _gain = WordCity.comboReward(reward, _combo);
      _comboBonus += _gain - reward;
    }
    unawaited(
      _feverStart ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact(),
    );
  }

  /// まちがい：コンボが切れる
  void _miss() {
    _combo = 0;
    _gain = 0;
    _feverStart = false;
    unawaited(HapticFeedback.selectionClick());
  }

  /// 正解・不正解の文字に、コインが飛び散る演出と FEVER の文字をかさねる
  Widget _burst(Widget pop, {required int index}) => Stack(
    alignment: Alignment.center,
    clipBehavior: Clip.none,
    children: [
      pop,
      if (_gain > 0)
        IgnorePointer(child: _CoinBurst(key: ValueKey('burst-$index'))),
      if (_feverStart)
        Positioned(
          top: -46,
          child: IgnorePointer(
            // 少しして消える（下の選択肢を隠したままにしない）
            child: TweenAnimationBuilder<double>(
              key: ValueKey('fever-$index'),
              tween: Tween(begin: 1, end: 0),
              duration: const Duration(milliseconds: 1600),
              curve: const Interval(0.6, 1),
              builder: (_, o, child) => Opacity(opacity: o, child: child),
              child: const _Pop(
                icon: Icons.local_fire_department_rounded,
                text: 'FEVER!! コイン×1.5',
                color: Color(0xFFFF3D7F),
              ),
            ),
          ),
        ),
    ],
  );
}

/// 正解したときに、コインがはじけて飛ぶ
class _CoinBurst extends StatelessWidget {
  const _CoinBurst({super.key});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, t, _) => SizedBox(
      width: 1,
      height: 1,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var k = 0; k < 10; k++)
            () {
              final a = k * pi * 2 / 10 + 0.3;
              final r = 30 + 90 * t;
              return Positioned(
                left: cos(a) * r - 12,
                top: sin(a) * r - 12 - 40 * t + 60 * t * t,
                child: Opacity(
                  opacity: (1 - t).clamp(0, 1),
                  child: Transform.rotate(
                    angle: t * 6 + k,
                    child: const Icon(
                      Icons.monetization_on_rounded,
                      color: _G.gold,
                      size: 24,
                      shadows: [
                        Shadow(color: Color(0x66000000), offset: Offset(1, 2)),
                      ],
                    ),
                  ),
                ),
              );
            }(),
        ],
      ),
    ),
  );
}

/// 意味編：あてはまる意味をすべて選ぶ（10問）。
/// 正解の一部だけ選べたら部分点（まちがいを1つでも選んだら0点）
class CityMeaningRound extends StatefulWidget {
  const CityMeaningRound({
    super.key,
    required this.quiz,
    this.reward = WordCity.meaningReward,
    this.words,
    this.onAnswer,
  });
  final CityQuiz quiz;

  /// 出す単語（null なら [quiz] から選ぶ）
  final List<VocabCard>? words;

  /// 1回目の答え（出し直しはふくまない）。学習記録に残す
  final void Function(VocabCard card, Rating rating)? onAnswer;

  /// 1問正解の報酬（表示用）
  final int reward;

  @override
  State<CityMeaningRound> createState() => _CityMeaningRoundState();
}

class _CityMeaningRoundState extends State<CityMeaningRound> with _ComboRound {
  /// まちがえた語は、少しあとでもう一度出す
  late final _round = CityRound<CityMeaningQuestion>([
    for (final c in widget.words ?? widget.quiz.pick(WordCity.roundSize))
      widget.quiz.meaning(c),
  ]);
  List<(CityMeaningQuestion, bool)> get _qs => _round.items;
  bool get _retry => _qs[_i].$2;
  var _i = 0;
  var _correct = 0;

  /// 部分点の合計（正解の一部だけ選べた問題の割合）
  var _partial = 0.0;
  final _chosen = <int>{};
  bool? _result;

  /// この問題の点数（0〜1）
  var _score = 0.0;

  void _check() => setState(() {
    final q = _qs[_i].$1;
    _score = q.score(_chosen);
    _result = _score >= 1;
    final full = _result!;
    if (full) {
      _hit(widget.reward, first: !_retry);
    } else {
      _miss();
    }
    if (_retry) return;
    // 報酬は1回目だけ。ぜんぶ選べなかった語は少しあとでもう一度出す
    if (full) {
      _correct++;
    } else {
      _partial += _score;
      _round.missed(_i);
    }
    widget.onAnswer?.call(
      q.card,
      full
          ? Rating.good
          : _score > 0
          ? Rating.hard
          : Rating.again,
    );
  });

  void _next() {
    if (_i + 1 >= _qs.length) {
      Navigator.pop<CityScore>(context, (
        correct: _correct,
        partial: _partial,
        combo: _comboBonus,
        best: _best,
      ));
      return;
    }
    setState(() {
      _i++;
      _chosen.clear();
      _result = null;
    });
  }

  static const _optColors = [
    _G.orange,
    _G.blue,
    _G.green,
    _G.pink,
    _G.purple,
    Color(0xFFFFB300),
  ];

  @override
  Widget build(BuildContext context) {
    final q = _qs[_i].$1;
    final done = _result != null;
    return Scaffold(
      body: _GameBg(
        colors: _fever ? _G.fever : _G.quiz,
        child: Column(
          children: [
            const _TopBar(
              title: '意味編',
              icon: Icons.checklist_rounded,
              light: true,
            ),
            _QuizHud(
              index: _i,
              total: _qs.length,
              combo: _combo,
              earned:
                  _correct * widget.reward +
                  (_partial * widget.reward).round() +
                  _comboBonus,
              retry: _retry,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Panel(
                    child: Column(
                      children: [
                        Text(
                          q.card.term,
                          key: const ValueKey('city-q-term'),
                          style: _G.bold(34),
                          textAlign: TextAlign.center,
                        ),
                        Text('あてはまる意味を ぜんぶ 選ぼう！', style: _G.bold(13, _G.soft)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final (i, o) in q.options.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: GestureDetector(
                        key: ValueKey('city-opt-$i'),
                        onTap: done
                            ? null
                            : () => setState(
                                () => _chosen.contains(i)
                                    ? _chosen.remove(i)
                                    : _chosen.add(i),
                              ),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: done
                                ? (q.correct.contains(i)
                                      ? const Color(0xFFD8FFE4)
                                      : _chosen.contains(i)
                                      ? const Color(0xFFFFE0E6)
                                      : Colors.white)
                                : _chosen.contains(i)
                                ? _optColors[i % _optColors.length]
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _optColors[i % _optColors.length],
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x33000000),
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(
                                done
                                    ? (q.correct.contains(i)
                                          ? Icons.check_circle
                                          : Icons.circle_outlined)
                                    : (_chosen.contains(i)
                                          ? Icons.check_box
                                          : Icons.check_box_outline_blank),
                                color: done
                                    ? (q.correct.contains(i)
                                          ? _G.green
                                          : Colors.black26)
                                    : (_chosen.contains(i)
                                          ? Colors.white
                                          : _optColors[i % _optColors.length]),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  o,
                                  style: _G.bold(
                                    15,
                                    !done && _chosen.contains(i)
                                        ? Colors.white
                                        : _G.ink,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (done)
                    Center(
                      key: const ValueKey('city-q-result'),
                      child: _result!
                          ? _burst(
                              _Pop(
                                icon: Icons.circle_outlined,
                                text: _gain > 0 ? '正解！ +$_gainコイン' : '正解！',
                                color: _G.green,
                              ),
                              index: _i,
                            )
                          : _score > 0
                          ? _Pop(
                              icon: Icons.change_history_rounded,
                              text: _retry
                                  ? 'おしい！ ${_chosen.length}/${q.correct.length}'
                                  : 'おしい！ 部分点 +${(_score * widget.reward).round()}コイン',
                              color: _G.orange,
                            )
                          : const _Pop(
                              icon: Icons.close_rounded,
                              text: 'ざんねん…',
                              color: _G.red,
                            ),
                    ),
                  if (done && !_result!)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        _score > 0
                            ? '選んだ意味は合っています。あと${q.correct.length - _chosen.length}つ'
                            : 'あてはまらない意味を選ぶと0点です',
                        textAlign: TextAlign.center,
                        style: _G.bold(13, Colors.white),
                      ),
                    ),
                  const SizedBox(height: 10),
                  _GameButton(
                    key: const ValueKey('city-q-go'),
                    label: done
                        ? (_i + 1 >= _qs.length ? '結果を見る！' : '次へ')
                        : 'これで答える！',
                    icon: done ? Icons.arrow_forward_rounded : null,
                    color: done ? _G.purple : _G.green,
                    onTap: !done && _chosen.isEmpty
                        ? null
                        : (done ? _next : _check),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// スペル編：意味と例文の空欄から単語を入力する（10問）。正解数を返す
class CitySpellingRound extends StatefulWidget {
  const CitySpellingRound({
    super.key,
    required this.quiz,
    this.reward = WordCity.spellingReward,
    this.words,
    this.onAnswer,
  });
  final CityQuiz quiz;

  /// 出す単語（null なら [quiz] から選ぶ）
  final List<VocabCard>? words;

  /// 1回目の答え（出し直しはふくまない）。学習記録に残す
  final void Function(VocabCard card, Rating rating)? onAnswer;
  final int reward;

  @override
  State<CitySpellingRound> createState() => _CitySpellingRoundState();
}

class _CitySpellingRoundState extends State<CitySpellingRound>
    with _ComboRound {
  /// まちがえた語は、少しあとでもう一度出す
  late final _round = CityRound<CitySpellingQuestion>([
    for (final c in widget.words ?? widget.quiz.pick(WordCity.roundSize))
      widget.quiz.spelling(c),
  ]);
  List<(CitySpellingQuestion, bool)> get _qs => _round.items;
  bool get _retry => _qs[_i].$2;
  var _i = 0;
  var _correct = 0;
  final _input = TextEditingController();
  bool? _result;
  var _hint = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _check() => setState(() {
    _result = _qs[_i].$1.check(_input.text);
    _answered(_result!);
  });

  /// 答えたあと：報酬は1回目の正解だけ。まちがえたら少しあとでもう一度出す
  void _answered(bool ok) {
    if (ok) {
      _hit(widget.reward, first: !_retry);
      if (!_retry) _correct++;
    } else {
      _miss();
      if (!_retry) _round.missed(_i);
    }
    if (!_retry) {
      widget.onAnswer?.call(_qs[_i].$1.card, ok ? Rating.good : Rating.again);
    }
  }

  void _next() {
    if (_i + 1 >= _qs.length) {
      Navigator.pop<CityScore>(context, (
        correct: _correct,
        partial: 0,
        combo: _comboBonus,
        best: _best,
      ));
      return;
    }
    setState(() {
      _i++;
      _input.clear();
      _result = null;
      _hint = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = _qs[_i].$1;
    final done = _result != null;
    return Scaffold(
      body: _GameBg(
        colors: _fever ? _G.fever : _G.spell,
        child: Column(
          children: [
            const _TopBar(
              title: 'スペル編',
              icon: Icons.keyboard_rounded,
              light: true,
            ),
            _QuizHud(
              index: _i,
              total: _qs.length,
              combo: _combo,
              earned: _correct * widget.reward + _comboBonus,
              retry: _retry,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Panel(
                    child: Column(
                      children: [
                        Text(
                          q.meaning,
                          key: const ValueKey('city-sp-meaning'),
                          style: _G.bold(22),
                          textAlign: TextAlign.center,
                        ),
                        if (q.cloze != null) ...[
                          const Divider(height: 20),
                          Text(
                            q.cloze!,
                            key: const ValueKey('city-sp-cloze'),
                            style: _G.bold(17, const Color(0xFF3D3670)),
                            textAlign: TextAlign.center,
                          ),
                          if (q.ja.isNotEmpty)
                            Text(
                              q.ja,
                              style: _G.bold(12, _G.soft),
                              textAlign: TextAlign.center,
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Panel(
                    padding: 8,
                    child: TextField(
                      key: const ValueKey('city-sp-input'),
                      controller: _input,
                      enabled: !done,
                      autocorrect: false,
                      enableSuggestions: false,
                      textAlign: TextAlign.center,
                      style: _G.bold(24),
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => done ? null : _check(),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'スペルを入力',
                        helperText: _hint ? 'ヒント：${q.hint}' : null,
                      ),
                    ),
                  ),
                  if (!done && !_hint)
                    Center(
                      child: TextButton.icon(
                        key: const ValueKey('city-sp-hint'),
                        onPressed: () => setState(() => _hint = true),
                        icon: const Icon(
                          Icons.lightbulb_rounded,
                          color: Color(0xFFFFF36B),
                        ),
                        label: Text(
                          'ヒント（頭文字）',
                          style: _G.bold(14, Colors.white),
                        ),
                      ),
                    ),
                  if (done)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Center(
                        key: const ValueKey('city-sp-result'),
                        child: _result!
                            ? _burst(
                                _Pop(
                                  icon: Icons.circle_outlined,
                                  text: _gain > 0
                                      ? '${q.answer}！ +$_gainコイン'
                                      : '${q.answer}！',
                                  color: _G.green,
                                ),
                                index: _i,
                              )
                            : _Pop(
                                icon: Icons.close_rounded,
                                text: '正解は ${q.answer}',
                                color: _G.red,
                              ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  _GameButton(
                    key: const ValueKey('city-sp-go'),
                    label: done
                        ? (_i + 1 >= _qs.length ? '結果を見る！' : '次へ')
                        : 'これで答える！',
                    icon: done ? Icons.arrow_forward_rounded : null,
                    color: done ? _G.purple : _G.orange,
                    onTap: done ? _next : _check,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 対戦：意味の4択10問。正解数を返す（相手の正解は、1問ごとに少しずつ見えてくる）
class CityBattleRound extends StatefulWidget {
  const CityBattleRound({
    super.key,
    required this.quiz,
    required this.rival,
    required this.theirs,
    this.words,
    this.onAnswer,
  });
  final CityQuiz quiz;
  final RivalMayor rival;
  final List<VocabCard>? words;
  final void Function(VocabCard card, Rating rating)? onAnswer;

  /// 相手の正解数（はじめに決まっている）
  final int theirs;

  @override
  State<CityBattleRound> createState() => _CityBattleRoundState();
}

class _CityBattleRoundState extends State<CityBattleRound> {
  late final _qs = [
    for (final c in widget.words ?? widget.quiz.pick(WordCity.roundSize))
      widget.quiz.duel(c),
  ];
  var _i = 0;
  var _correct = 0;
  int? _picked;

  /// 相手のここまでの正解（全体の数を、問題数にならして見せる）
  int get _theirsSoFar => (widget.theirs * _answered / _qs.length).round();
  int get _answered => _i + (_picked == null ? 0 : 1);

  void _pick(int i) {
    if (_picked != null) return;
    setState(() {
      _picked = i;
      final ok = i == _qs[_i].answer;
      if (ok) _correct++;
      widget.onAnswer?.call(_qs[_i].card, ok ? Rating.good : Rating.again);
    });
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      if (_i + 1 >= _qs.length) {
        Navigator.pop(context, _correct);
        return;
      }
      setState(() {
        _i++;
        _picked = null;
      });
    });
  }

  Widget _side(IconData icon, Color color, String name, int score, Color bar) =>
      Expanded(
        child: Column(
          children: [
            _Badge(icon, color, size: 56),
            const SizedBox(height: 2),
            Text(
              name,
              style: _G.bold(13, Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: score / _qs.length,
                minHeight: 12,
                color: bar,
                backgroundColor: Colors.white24,
              ),
            ),
            Text('$score', style: _G.bold(22, Colors.white)),
          ],
        ),
      );

  static const _colors = [_G.orange, _G.blue, _G.green, _G.pink];

  @override
  Widget build(BuildContext context) {
    final q = _qs[_i];
    final look = _rivalLook(widget.rival);
    return Scaffold(
      body: _GameBg(
        colors: _G.night,
        child: Column(
          children: [
            _TopBar(
              title: 'VS ${widget.rival.city}　${_i + 1}/${_qs.length}',
              icon: Icons.sports_martial_arts_rounded,
              light: true,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _side(
                    Icons.person_rounded,
                    _G.blue,
                    'あなた',
                    _correct,
                    _G.gold,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      'VS',
                      style: _G.bold(30, const Color(0xFFFFF36B)),
                    ),
                  ),
                  _side(
                    look.$1,
                    look.$2,
                    widget.rival.city,
                    _theirsSoFar,
                    _G.red,
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Panel(
                    child: Text(
                      q.card.term,
                      key: const ValueKey('city-duel-term'),
                      style: _G.bold(34),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final (i, ch) in q.choices.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _GameButton(
                        key: ValueKey('city-duel-$i'),
                        label: ch,
                        color: _picked == null
                            ? _colors[i % 4]
                            : i == q.answer
                            ? _G.green
                            : i == _picked
                            ? _G.red
                            : Colors.grey,
                        onTap: () => _pick(i),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
