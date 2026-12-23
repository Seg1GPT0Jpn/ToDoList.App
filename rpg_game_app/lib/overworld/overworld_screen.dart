import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/services.dart';
import '../app/theme.dart';
import '../audio/music_director.dart';
import '../audio/music_scope.dart';
import '../battle/battle_screen.dart';
import '../world/world_map_screen.dart' show openWorldField;
import 'overworld_game.dart';
import 'tsukumo_ui.dart';

/// ツヅリ大陸を歩く画面（スティック・十字キー・タップで自由に歩く）
class OverworldScreen extends StatefulWidget {
  const OverworldScreen({super.key});

  /// 立っている場所（保存用）
  static const posKey = 'overworld_pos_v1';

  /// 行ったことのある場所
  static const seenKey = 'overworld_seen_v1';

  /// 最後に休んだ宿の場所（負けたらここから）
  static const innKey = 'overworld_inn_v1';

  @override
  State<OverworldScreen> createState() => _OverworldScreenState();
}

class _OverworldScreenState extends State<OverworldScreen> {
  late RpgServices _services;
  late String _areaId;
  late (int, int) _start;
  OverworldGame? _game;
  final _focus = FocusNode();

  /// 話していること（順に出す）
  final List<String> _lines = [];

  /// 場所に入ったときの名前の帯
  bool _banner = true;
  Timer? _bannerTimer;
  bool _ready = false;

  OverworldArea get _area => Overworld.area(_areaId);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _services = RpgServices.of(context);
    final prefs = _services.personalBooks.prefs;
    try {
      final j = jsonDecode(prefs.getString(OverworldScreen.posKey) ?? '');
      final a = Overworld.areaOrNull('${j['a']}');
      if (a == null) throw const FormatException();
      _areaId = a.id;
      final m = Overworld.mapOf(a.id);
      final x = (j['x'] as num).toInt(), y = (j['y'] as num).toInt();
      _start = m.walkable(x, y) ? (x, y) : m.center;
    } catch (_) {
      _areaId = Overworld.startId;
      _start = Overworld.mapOf(_areaId).center;
    }
    _enter();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _savePos();
    _focus.dispose();
    super.dispose();
  }

  Set<String> get _seen => {
    ...(_services.personalBooks.prefs.getStringList(OverworldScreen.seenKey) ??
        const []),
  };

  void _savePos() {
    final g = _game;
    if (g == null || !g.isLoaded) return;
    final (x, y) = g.player.cell;
    final m = Overworld.mapOf(_areaId);
    final (sx, sy) = m.walkable(x, y) ? (x, y) : _start;
    _services.personalBooks.prefs.setString(
      OverworldScreen.posKey,
      jsonEncode({'a': _areaId, 'x': sx, 'y': sy}),
    );
  }

  /// いまの場所の地図とゲームを作る
  void _enter() {
    final prefs = _services.personalBooks.prefs;
    final seen = _seen..add(_areaId);
    prefs.setStringList(OverworldScreen.seenKey, seen.toList());
    final data = Overworld.mapOf(_areaId);
    _game = OverworldGame(
      data: data,
      kinds: _kindsFor(_area),
      start: _start,
      onExit: _onExit,
      onEncounter: _onEncounter,
      onThing: _onThing,
      party: _partyLooks(_progressCache),
    );
    _banner = true;
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _banner = false);
    });
    prefs.setString(
      OverworldScreen.posKey,
      jsonEncode({'a': _areaId, 'x': _start.$1, 'y': _start.$2}),
    );
  }

  /// この場所に出る魔物（その教科のエリアの敵。問題は、クリアしたエリアから出す）
  List<WildKind> _kindsFor(OverworldArea area) {
    final worldId = area.worldId;
    if (worldId == null || area.kind.isTown) return const [];
    final world = RpgCatalog.world(worldId);
    final progress = _progressNow;
    final stages = [
      for (final s in world.stages)
        if (!s.isBoss) s,
    ];
    if (stages.isEmpty) return const [];
    // 見た目：目安のレベルに近いエリアの敵
    final near = [
      for (final s in stages)
        if ((s.recommendedLevel - area.level).abs() <= 5) s,
    ];
    final looks = (near.length >= 3 ? near : stages.take(6).toList());
    // 問題：クリアしたエリア（なければ最初の2つのエリア）
    final cleared = [
      for (final s in stages)
        if (progress.clearedStageIds.contains(s.id)) s,
    ];
    final sources = cleared.isNotEmpty
        ? cleared
        : stages.where((s) => s.order <= 2).toList();
    final rnd = Random(area.id.hashCode);
    final picked = <WildKind>[];
    final seenLooks = <String>{};
    for (final s in [...looks]..shuffle(rnd)) {
      if (!seenLooks.add(s.enemy.look)) continue;
      picked.add(
        WildKind(enemy: s.enemy, source: sources[rnd.nextInt(sources.length)]),
      );
      if (picked.length >= 4) break;
    }
    return picked;
  }

  RpgProgress _progressCache = RpgProgress.initial;

  static List<FollowerLook> _partyLooks(RpgProgress p) => [
    for (final t in TsukumoBox.party(p))
      (look: t.look, color: t.color, form: t.form),
  ];

  /// つくもの画面を開き、もどったら連れている仲間を入れかえる
  Future<void> _openTsukumo() async {
    _game?.frozen = true;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const TsukumoScreen()));
    if (!mounted) return;
    _progressCache = await _services.repository.load();
    _game?.setParty(_partyLooks(_progressCache));
    _game?.resume();
    _focus.requestFocus();
  }

  /// 勝ったあと：連れている仲間が育ち、倒した魔物が仲間になりたがることがある
  Future<void> _afterWin(WildMonster m, BattleSummary s) async {
    var p = await _services.repository.load();
    final (grown, growth) = TsukumoBox.gainExp(
      p,
      TsukumoBox.expFor(_area.level, s),
    );
    p = grown;
    if (growth.isNotEmpty) await _services.repository.save(p);
    if (!mounted) return;
    await showGrowthDialog(context, growth);
    if (!mounted) return;
    if (Random().nextDouble() < TsukumoBox.befriendChance(s)) {
      final full = TsukumoBox.isFull(p);
      final yes = await showBefriendDialog(context, m.kind.enemy, full: full);
      if (yes && !full) {
        p = TsukumoBox.add(p, m.kind.enemy, level: max(1, _area.level - 2));
        await _services.repository.save(p);
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                TsukumoBox.party(p).any((t) => t.id == p.tsukumo.keys.last)
                    ? '${m.kind.enemy.name}が仲間になった！ いっしょに歩いてくれる。'
                    : '${m.kind.enemy.name}が仲間になった！（つくもの画面で連れていける）',
              ),
            ),
          );
        }
      }
    }
    _progressCache = p;
    _game?.setParty(_partyLooks(p));
  }

  RpgProgress get _progressNow => _progressCache;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = await _services.repository.load();
      if (!mounted) return;
      _progressCache = p;
      // 進み具合を読んだので、魔物を作りなおす
      setState(() {
        final g = _game;
        if (g != null && g.isLoaded) {
          final (x, y) = g.player.cell;
          if (Overworld.mapOf(_areaId).walkable(x, y)) _start = (x, y);
        }
        _enter();
        _banner = true;
      });
    });
  }

  void _onExit(OverworldExit exit) {
    final next = Overworld.area(exit.target);
    final data = Overworld.mapOf(next.id);
    setState(() {
      _areaId = next.id;
      _start = data.entryFrom(exit.side.opposite);
      _enter();
    });
  }

  Future<void> _onEncounter(WildMonster m) async {
    final g = _game!;
    final area = _area;
    final world = RpgCatalog.world(area.worldId!);
    final progress = await _services.repository.load();
    _progressCache = progress;
    if (!mounted) return;
    if (_services.unlock.availabilityOf(progress, world) !=
        WorldAvailability.playable) {
      g.retreat(m);
      g.resume();
      _say([
        'この魔物は「${world.name}」の問題で戦う魔物だ。',
        '戦うには、ホームから「${world.name}」を開いてね（購入・コード）。',
      ]);
      return;
    }
    final stage = _wildStage(area, m.kind);
    final pool = await _services.loadStagePool(stage);
    if (!mounted) return;
    if (pool == null || pool.questions.isEmpty) {
      g.retreat(m);
      g.resume();
      return;
    }
    BattleSummary? summary;
    _services.music.se('se_boss_appear');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BattleScreen(
          world: world,
          stage: stage,
          questions: pool.questions,
          progress: progress,
          mode: BattleMode.wild,
          relativePower: true,
          onFinished: (s) => summary = s,
        ),
      ),
    );
    if (!mounted) return;
    _progressCache = await _services.repository.load();
    if (summary case final s? when s.won) {
      g.defeat(m);
      await _afterWin(m, s);
      if (!mounted) return;
    } else {
      g.retreat(m);
    }
    g.resume();
    _focus.requestFocus();
  }

  /// 道の魔物のバトル（強さは場所の目安のレベルで決まる。エリアのクリアにはならない）
  StageDef _wildStage(OverworldArea area, WildKind k) {
    final base = PlayerStats.forLevel(area.level);
    final s = k.source;
    final enemy = k.enemy.copyWith(
      maxHp: max(1, (base.attack * (3.2 + area.level / 25)).round()),
      attack: max(1, (base.maxHp * 0.12 + base.defense / 2).round()),
    );
    return StageDef(
      id: 'wild_${area.id}',
      worldId: area.worldId!,
      order: s.order,
      name: area.name,
      enemy: enemy,
      questionSetIds: s.questionSetIds,
      expReward: 0,
      timeLimitSeconds: s.timeLimitSeconds,
      readingTimeLimitSeconds: s.readingTimeLimitSeconds,
      region: s.region,
      recommendedLevel: area.level,
      grammarTheme: s.grammarTheme,
      vocabLevel: s.vocabLevel,
      branch: s.branch,
      branchOrder: s.branchOrder,
    );
  }

  Future<void> _onThing(OverworldThing thing, OverworldNpc? npc) async {
    final g = _game!;
    switch (thing) {
      case OverworldThing.npc:
        _say(npc?.lines ?? const ['……']);
      case OverworldThing.sign:
        _say(Overworld.mapOf(_areaId).signText.split('\n'));
      case OverworldThing.inn:
        _services.personalBooks.prefs.setString(
          OverworldScreen.innKey,
          _areaId,
        );
        _savePos();
        _services.music.se('se_heal');
        _say(['宿でゆっくり休んだ。', 'ここが次の出発点になった。']);
      case OverworldThing.gate:
        final worldId = _area.worldId;
        if (worldId == null) return;
        g.frozen = true;
        _savePos();
        final progress = await _services.repository.load();
        if (!mounted) return;
        openWorldField(context, RpgCatalog.world(worldId), progress);
        g.resume();
    }
  }

  void _say(List<String> lines) {
    _game?.frozen = true;
    setState(() {
      _lines
        ..clear()
        ..addAll(lines);
    });
  }

  void _nextLine() {
    setState(() {
      if (_lines.isNotEmpty) _lines.removeAt(0);
    });
    if (_lines.isEmpty) {
      _game?.resume();
      _focus.requestFocus();
    }
  }

  /// 大陸の地図（行ったことのある町へは、ひとっとびで行ける）
  Future<void> _openMap() async {
    final g = _game;
    g?.frozen = true;
    final to = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ContinentSheet(current: _areaId, seen: _seen),
    );
    if (!mounted) return;
    if (to != null && to != _areaId) {
      final data = Overworld.mapOf(to);
      final inn = data.find('I');
      setState(() {
        _areaId = to;
        _start = inn == null ? data.center : _belowOf(data, inn);
        _enter();
      });
    } else {
      g?.resume();
    }
  }

  (int, int) _belowOf(OverworldMapData d, (int, int) c) {
    for (final (dx, dy) in const [(0, 1), (1, 0), (-1, 0), (0, -1)]) {
      if (d.walkable(c.$1 + dx, c.$2 + dy)) return (c.$1 + dx, c.$2 + dy);
    }
    return d.center;
  }

  @override
  Widget build(BuildContext context) {
    final game = _game!;
    final area = _area;
    return MusicScope(
      music: area.worldId == null
          ? 'home'
          : MusicDirector.fieldKey(area.worldId!),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTapUp: (d) => game.tapAt(
                  game.camera.globalToLocal(
                    Vector2(d.localPosition.dx, d.localPosition.dy),
                  ),
                ),
                child: GameWidget(
                  key: ValueKey('ow-${area.id}-${_start.$1}-${_start.$2}'),
                  game: game,
                  focusNode: _focus,
                  autofocus: true,
                ),
              ),
            ),
            // 日の光：上から少しあたたかい光、画面のふちはほんのり暗く
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x1FFFE3A8), Color(0x00FFE3A8)],
                      stops: [0, 0.55],
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: 1.05,
                        colors: [Color(0x00000000), Color(0x40000000)],
                        stops: [0.62, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 上：場所の名前・目安のレベル・地図・もどる
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    _RoundButton(
                      key: const ValueKey('ow-back'),
                      icon: Icons.arrow_back,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          area.kind.isTown
                              ? area.name
                              : '${area.name}　目安Lv${area.level}',
                          key: const ValueKey('ow-area-name'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _RoundButton(
                      key: const ValueKey('ow-tsukumo'),
                      icon: Icons.pets,
                      onTap: _openTsukumo,
                    ),
                    const SizedBox(width: 8),
                    _RoundButton(
                      key: const ValueKey('ow-map'),
                      icon: Icons.map_outlined,
                      onTap: _openMap,
                    ),
                  ],
                ),
              ),
            ),
            // 場所に入ったときの名前の帯
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _banner ? 1 : 0,
                duration: const Duration(milliseconds: 500),
                child: Align(
                  alignment: const Alignment(0, -0.55),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xE6FFFDF8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: TsuzuriColors.pen, width: 1.5),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          area.name,
                          style: serif(22, color: TsuzuriColors.pen),
                        ),
                        if (area.intro.isNotEmpty)
                          Text(
                            area.intro,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF5A4A3A),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 下：スティックと「しらべる」
            if (_lines.isEmpty)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _Stick(onChanged: (v) => game.stick = v),
                        const Spacer(),
                        _RoundButton(
                          key: const ValueKey('ow-action'),
                          icon: Icons.chat_bubble_outline,
                          size: 64,
                          label: 'しらべる',
                          onTap: game.interact,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // 会話
            if (_lines.isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: GestureDetector(
                    key: const ValueKey('ow-talk'),
                    onTap: _nextLine,
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFDF8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: TsuzuriColors.pen, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _lines.first,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.5,
                              color: Color(0xFF2E2A33),
                            ),
                          ),
                          const Align(
                            alignment: Alignment.bottomRight,
                            child: Icon(
                              Icons.arrow_drop_down,
                              color: Color(0xFF2E2A33),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.label,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(icon, color: Colors.white, size: size * 0.5),
          ),
        ),
      ),
      if (label != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            label!,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              shadows: [Shadow(blurRadius: 3)],
            ),
          ),
        ),
    ],
  );
}

/// 画面のスティック（指で動かした向きと強さで歩く）
class _Stick extends StatefulWidget {
  const _Stick({required this.onChanged});
  final void Function(Vector2 v) onChanged;

  @override
  State<_Stick> createState() => _StickState();
}

class _StickState extends State<_Stick> {
  static const _r = 56.0;
  Offset _knob = Offset.zero;

  void _set(Offset local) {
    var d = local - const Offset(_r, _r);
    if (d.distance > _r) d = d / d.distance * _r;
    setState(() => _knob = d);
    final v = Vector2(d.dx / _r, d.dy / _r);
    // 少しだけ動かしたときは止まる
    widget.onChanged(v.length < 0.18 ? Vector2.zero() : v);
  }

  void _end() {
    setState(() => _knob = Offset.zero);
    widget.onChanged(Vector2.zero());
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey('ow-stick'),
    onPanStart: (d) => _set(d.localPosition),
    onPanUpdate: (d) => _set(d.localPosition),
    onPanEnd: (_) => _end(),
    onPanCancel: _end,
    child: SizedBox.square(
      dimension: _r * 2,
      child: CustomPaint(painter: _StickPainter(_knob, _r)),
    ),
  );
}

class _StickPainter extends CustomPainter {
  _StickPainter(this.knob, this.r);
  final Offset knob;
  final double r;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()..color = const Color(0x55000000));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0x88FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      c + knob,
      r * 0.42,
      Paint()..color = const Color(0xCCFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_StickPainter old) => old.knob != knob;
}

/// 大陸の地図。行ったことのある場所だけ名前が出る。町へは、ひとっとびで行ける
class _ContinentSheet extends StatelessWidget {
  const _ContinentSheet({required this.current, required this.seen});
  final String current;
  final Set<String> seen;

  @override
  Widget build(BuildContext context) {
    final cols = Overworld.areas.map((a) => a.col).reduce(max) + 1;
    final rows = Overworld.areas.map((a) => a.row).reduce(max) + 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ツヅリ大陸', style: serif(20)),
            const SizedBox(height: 4),
            Text(
              '行ったことのある町をえらぶと、その町の宿の前へ、ひとっとびで行けます。',
              style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
            ),
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: cols / rows,
              child: LayoutBuilder(
                builder: (context, box) {
                  final cw = box.maxWidth / cols, ch = box.maxHeight / rows;
                  return Stack(
                    children: [
                      for (final a in Overworld.areas)
                        Positioned(
                          left: a.col * cw,
                          top: a.row * ch,
                          width: cw,
                          height: ch,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _AreaTile(
                              area: a,
                              seen: seen.contains(a.id),
                              here: a.id == current,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaTile extends StatelessWidget {
  const _AreaTile({required this.area, required this.seen, required this.here});
  final OverworldArea area;
  final bool seen;
  final bool here;

  @override
  Widget build(BuildContext context) {
    final town = area.kind.isTown;
    final color = !seen
        ? const Color(0xFFBDB6A8)
        : town
        ? const Color(0xFFE9C46A)
        : const Color(0xFF9CCB86);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: ValueKey('ow-area-${area.id}'),
        borderRadius: BorderRadius.circular(8),
        onTap: seen && town ? () => Navigator.pop(context, area.id) : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: here ? TsuzuriColors.stamp : TsuzuriColors.pen,
              width: here ? 3 : 1,
            ),
          ),
          padding: const EdgeInsets.all(2),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (here)
                const Icon(
                  Icons.person_pin_circle,
                  size: 16,
                  color: TsuzuriColors.stamp,
                ),
              Text(
                seen ? area.name : '？？？',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (seen && !town)
                Text('Lv${area.level}', style: const TextStyle(fontSize: 9)),
            ],
          ),
        ),
      ),
    );
  }
}
