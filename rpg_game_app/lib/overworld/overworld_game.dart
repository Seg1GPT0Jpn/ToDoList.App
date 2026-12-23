import 'dart:math';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;
import 'package:rpg_game/rpg_game.dart';

import '../app/theme.dart' show bodyFontFamily;
import '../art/enemy_painter.dart';
import '../art/hero_painter.dart';
import '../field/field_game.dart' show MapLayer, NpcToken, tileSize;
import '../field/field_map.dart';
import 'ow_art.dart';
import 'tsukumo_ui.dart' show paintTsukumo;

/// ツヅリ大陸の地図を、フィールドの絵の部品（MapLayer）で描けるようにする
FieldMap overworldFieldMap(OverworldMapData d) {
  final kinds = {for (final k in LandmarkKind.values) k.name: k};
  return FieldMap(
    [
      for (final r in d.rows)
        r.replaceAll('N', '.').replaceAll('g', '.').replaceAll('J', '#'),
    ],
    id: 'ow_${d.area.id}',
    terrainGrid: d.terrain,
    areaGrid: List.generate(d.height, (_) => List.filled(d.width, 0)),
    enemySpots: const {},
    safeCells: const {},
    landmarks: [
      for (final l in d.landmarks)
        if (kinds[l.kind] case final k?)
          (at: (col: l.col, row: l.row), w: l.w, h: l.h, kind: k),
    ],
    portals: {
      if (d.find('O') case (final x, final y))
        (col: x, row: y): (target: 'gate', label: '試練の門'),
    },
    signText: d.signText,
  );
}

/// 地図の上で話しかけられるもの
enum OverworldThing { npc, sign, inn, gate, master, cave, boss }

/// 道を歩く魔物の種類（見た目・名前のもとにする敵と、問題を出すエリア）
class WildKind {
  const WildKind({required this.enemy, required this.source});
  final EnemyDef enemy;

  /// 問題を出すエリア
  final StageDef source;
}

/// ツヅリ大陸の1か所。十字キー・スティック・タップで、自由に歩き回る。
class OverworldGame extends FlameGame with KeyboardEvents {
  OverworldGame({
    required this.data,
    required this.kinds,
    required this.start,
    required this.onExit,
    required this.onEncounter,
    required this.onThing,
    this.calm = false,
    this.party = const [],
    this.takenItems = const {},
    this.onItem,
    this.allowExit,
    this.onBlockedExit,
    this.lockedExits = const {},
    this.questNpc,
    this.masterColor,
    this.doorOpen = false,
    this.bossDefeated = false,
    this.bossLook,
    this.onDoorOpened,
  });

  /// 洞くつの扉が開いている・ボスを倒した
  bool doorOpen;
  bool bossDefeated;

  /// 洞くつのボスの姿
  final ({String look, int color})? bossLook;

  /// 岩をスイッチにのせて扉が開いた
  final void Function()? onDoorOpened;
  DoorToken? _door;
  BossToken? _boss;

  /// その出口から出てよいか（バッジが足りないと出られない）
  final bool Function(OverworldExit exit)? allowExit;
  final void Function(OverworldExit exit)? onBlockedExit;

  /// まだ通れない出口（札に必要なバッジの数を出す）
  final Map<Side, int> lockedExits;

  /// 頼みごとのある住人（頭の上に「！」）
  final (int, int)? questNpc;

  /// 町の主の服の色
  final int? masterColor;

  /// 話している相手（ライバルなど、地図にいない人を一時的に立たせる）
  NpcToken? visitor;

  static const _villagerColors = [
    0xFF5C7AA8,
    0xFFB5523B,
    0xFF6A994E,
    0xFF8E6BB0,
    0xFFC49A3A,
    0xFF3FA7A0,
  ];

  /// 主人公の前に人を立たせる（ライバルが話しかけてくる場面）
  void showVisitor(int color) {
    hideVisitor();
    if (!isLoaded) return;
    final (fx, fy) = player.facingDelta;
    final c = player.cell;
    var at = (col: c.$1 + fx * 2, row: c.$2 + fy * 2);
    if (!data.walkable(at.col, at.row)) at = (col: c.$1, row: c.$2 + 1);
    final v = NpcToken(at, color: color)..quest = false;
    visitor = v;
    world.add(v);
  }

  void hideVisitor() {
    visitor?.removeFromParent();
    visitor = null;
  }

  /// もう拾った落とし物（マス）
  final Set<(int, int)> takenItems;

  /// 落とし物を拾った
  final void Function((int, int) cell)? onItem;

  final List<RockToken> rocks = [];
  final List<ItemSparkle> items = [];

  /// 岩を押しつづけている時間
  double _push = 0;

  /// 段差を飛びおりているところ
  ({Vector2 from, Vector2 to, double t})? _hop;

  /// 草むらで1マス歩くごとに、魔物が飛び出してくる確率
  double ambushChance = 0.08;

  /// 草むらから飛び出した魔物（少し間をおいて戦う）
  WildMonster? _ambush;
  double _ambushWait = 0;
  (int, int)? _lastCell;

  final OverworldMapData data;

  /// ついてくる仲間（つくも）の姿
  List<FollowerLook> party;
  final List<Follower> _followers = [];

  /// 主人公の歩いたあと（新しい順）。仲間はこれをたどってついてくる
  final List<Vector2> _trail = [];

  /// この場所に出る魔物（町では空）
  final List<WildKind> kinds;

  /// 立つ位置（マス）
  final (int, int) start;

  /// 地図のはしの切れ目から外へ出た
  final void Function(OverworldExit exit) onExit;

  /// 魔物にぶつかった
  final void Function(WildMonster monster) onEncounter;

  /// 住人・看板・宿・門に話しかけた（[npc] は住人のとき）
  final void Function(OverworldThing thing, OverworldNpc? npc) onThing;

  /// 動きをへらす（設定）
  final bool calm;

  late final FieldMap fieldMap = overworldFieldMap(data);
  late final Roamer player;
  final List<WildMonster> monsters = [];

  /// スティック・十字キーの向き（長さ 0〜1）
  Vector2 stick = Vector2.zero();
  final Set<LogicalKeyboardKey> _keys = {};

  /// 魔物にぶつかったあと、しばらくは戦わない（秒）
  double _safe = 1.5;

  /// 外へ出る・戦うなどで止めているあいだは動かない
  bool frozen = false;

  /// タップした場所までの道（マスの中心をたどる）
  final List<Vector2> _route = [];

  final Random _random = Random();

  /// その位置に、半径 [r] の体を置けるか（主人公用）
  bool canStand(Vector2 p, double r) =>
      resolve(p.clone(), r).distanceTo(p) < 0.5;

  /// 体（中心 [p]・半径 [r]）が、木の幹・岩・建物・水・地図のはしに
  /// めりこんでいたら押しもどした位置を返す。
  /// 当たり判定は見た目に合わせる：木や岩は根もとの丸、建物は壁の四角
  Vector2 resolve(Vector2 p, double r, {bool monster = false}) {
    for (var pass = 0; pass < 3; pass++) {
      final c0 = ((p.x - r) / tileSize).floor() - 1;
      final c1 = ((p.x + r) / tileSize).floor() + 1;
      final r0 = ((p.y - r) / tileSize).floor() - 1;
      final r1 = ((p.y + r) / tileSize).floor() + 2;
      for (var row = r0; row <= r1; row++) {
        for (var col = c0; col <= c1; col++) {
          final cell = ui.Rect.fromLTWH(
            col * tileSize,
            row * tileSize,
            tileSize,
            tileSize,
          );
          if (col < 0 || row < 0 || col >= data.width || row >= data.height) {
            if (monster || !_inOpening(col, row)) p = _outOfRect(p, r, cell);
            continue;
          }
          final cx = (col + 0.5) * tileSize, cy = (row + 0.5) * tileSize;
          switch (data.tileAt(col, row)) {
            case 'T':
              // 木・岩：根もとの丸だけ（葉や岩の上のほうは、後ろを通れる）
              p = _outOfCircle(
                p,
                r,
                Vector2(cx, (row + 0.74) * tileSize),
                tileSize * 0.34,
              );
            case 'L':
              p = _outOfRect(p, r, cell.deflate(1));
            case 'I':
              p = _outOfRect(
                p,
                r,
                ui.Rect.fromLTRB(
                  cx - 34,
                  (row + 1) * tileSize - 30,
                  cx + 34,
                  (row + 1) * tileSize - 2,
                ),
              );
            case 'O':
              p = _outOfRect(
                p,
                r,
                ui.Rect.fromLTRB(
                  cx - 19,
                  (row + 1) * tileSize - 22,
                  cx + 19,
                  (row + 1) * tileSize - 2,
                ),
              );
            case 'S':
              p = _outOfCircle(
                p,
                r,
                Vector2(cx, (row + 1) * tileSize - 7),
                tileSize * 0.22,
              );
            case 'C':
              p = _outOfRect(p, r, cell.deflate(2));
            case 'D' when !doorOpen:
              p = _outOfRect(p, r, cell);
            case 'K' when !bossDefeated:
              p = _outOfCircle(p, r, Vector2(cx, cy), tileSize * 0.45);
            case 'N' || 'M':
              p = _outOfCircle(p, r, Vector2(cx, cy + 4), tileSize * 0.3);
            case 'J':
              // 段差のがけ（飛びおりは別に判定する）
              p = _outOfRect(
                p,
                r,
                ui.Rect.fromLTRB(
                  cell.left,
                  cell.top + tileSize * 0.42,
                  cell.right,
                  cell.top + tileSize * 0.86,
                ),
              );
            case '~' when monster:
              p = _outOfRect(p, r, cell);
            case final t when monster && t != '.' && t != 'B' && t != 'g':
              p = _outOfRect(p, r, cell);
          }
        }
      }
      for (final rock in rocks) {
        p = _outOfCircle(p, r, rock.position, tileSize * 0.4);
      }
    }
    return p;
  }

  static Vector2 _outOfCircle(Vector2 p, double r, Vector2 c, double rc) {
    final d = p - c;
    final dist = d.length;
    final min = r + rc;
    if (dist >= min) return p;
    if (dist < 0.001) return c + Vector2(0, min);
    return c + d / dist * min;
  }

  static Vector2 _outOfRect(Vector2 p, double r, ui.Rect rect) {
    final qx = p.x.clamp(rect.left, rect.right);
    final qy = p.y.clamp(rect.top, rect.bottom);
    final d = Vector2(p.x - qx, p.y - qy);
    final dist = d.length;
    if (dist >= r) return p;
    if (dist > 0.001) return Vector2(qx, qy) + d / dist * r;
    // 中に入りこんでいる：いちばん近い辺から外へ
    final left = p.x - rect.left, right = rect.right - p.x;
    final top = p.y - rect.top, bottom = rect.bottom - p.y;
    final m = [left, right, top, bottom].reduce(min);
    if (m == left) return Vector2(rect.left - r, p.y);
    if (m == right) return Vector2(rect.right + r, p.y);
    if (m == top) return Vector2(p.x, rect.top - r);
    return Vector2(p.x, rect.bottom + r);
  }

  /// 地図の外のマスが、切れ目のすぐ外か
  bool _inOpening(int col, int row) {
    for (final e in data.exits) {
      switch (e.side) {
        case Side.north when row < 0 && col >= e.from && col <= e.to:
        case Side.south when row >= data.height && col >= e.from && col <= e.to:
        case Side.west when col < 0 && row >= e.from && row <= e.to:
        case Side.east when col >= data.width && row >= e.from && row <= e.to:
          return true;
        default:
          break;
      }
    }
    return false;
  }

  OverworldArt? _art;

  @override
  void onRemove() {
    _art?.dispose();
    super.onRemove();
  }

  @override
  ui.Color backgroundColor() => const ui.Color(0xFF2E3A2E);

  @override
  Future<void> onLoad() async {
    // 光と影のある絵で描く（地面の層と、主人公より手前に出る木や家の層）
    final art = OverworldArt(data);
    _art = art;
    await art.prepare();
    world.add(
      MapLayer(
        fieldMap,
        painter: art.paintGround,
        view: () => camera.visibleWorldRect,
        zoom: () => camera.viewfinder.zoom,
      ),
    );
    world.add(
      MapLayer(
        fieldMap,
        painter: art.paintObjects,
        layer: 350,
        view: () => camera.visibleWorldRect,
        zoom: () => camera.viewfinder.zoom,
      ),
    );
    world.add(OverworldAtmosphere(art, view: () => camera.visibleWorldRect));
    for (final n in data.npcs) {
      world.add(
        NpcToken(
          (col: n.col, row: n.row),
          color: _villagerColors[(n.col * 7 + n.row) % _villagerColors.length],
        )..quest = questNpc == (n.col, n.row),
      );
    }
    if (data.find('D') case (final x, final y)) {
      _door = DoorToken((x, y))..open = doorOpen;
      world.add(_door!);
    }
    if (data.find('K') case (final x, final y) when !bossDefeated) {
      final b = bossLook;
      if (b != null) {
        _boss = BossToken((x, y), b.look, b.color);
        world.add(_boss!);
      }
    }
    if (data.find('M') case (final x, final y)) {
      world.add(MasterToken((x, y), masterColor ?? 0xFF6D4C41));
    }
    for (final e in data.exits) {
      world.add(
        ExitMarker(e, data.width, data.height, badges: lockedExits[e.side]),
      );
    }
    player = Roamer(
      Vector2((start.$1 + 0.5) * tileSize, (start.$2 + 0.5) * tileSize),
    );
    world.add(player);
    _addFollowers();
    for (final c in data.rocks) {
      final r = RockToken(c);
      rocks.add(r);
      world.add(r);
    }
    for (final c in data.items) {
      if (takenItems.contains(c)) continue;
      final it = ItemSparkle(c);
      items.add(it);
      world.add(it);
    }
    _spawnMonsters();
    _fitZoom();
    _followCamera();
  }

  /// 主人公を画面のまん中に（なめらかに追いかける）。地図の外が映らないよう端では止める
  void _followCamera([double dt = 0]) {
    final vf = camera.viewfinder;
    final visible = camera.viewport.virtualSize / vf.zoom;
    final w = data.width * tileSize, h = data.height * tileSize;
    double clamp(double v, double view, double total) =>
        view >= total ? total / 2 : v.clamp(view / 2, total - view / 2);
    // 進む向きを少し先まで見せる
    final ahead = player.velocity * 0.18;
    final target = Vector2(
      clamp(player.position.x + ahead.x, visible.x, w),
      clamp(player.position.y + ahead.y, visible.y, h),
    );
    if (dt <= 0) {
      vf.position = target;
      return;
    }
    final k = 1 - exp(-dt * 7);
    vf.position = vf.position + (target - vf.position) * k;
  }

  void _fitZoom() {
    // スマホでも大きく見えるよう、横に 11〜15 マスほど見える拡大率にする
    final across = size.x < 500 ? 11.0 : 15.0;
    camera.viewfinder.zoom = max(0.6, size.x / (across * tileSize));
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (isLoaded) {
      _fitZoom();
      _followCamera();
    }
  }

  void _spawnMonsters() {
    if (kinds.isEmpty || data.spawnCells.isEmpty) return;
    final count = (data.spawnCells.length / 95).round().clamp(6, 12);
    final cells = [...data.spawnCells]..shuffle(_random);
    final px = start.$1, py = start.$2;
    var i = 0;
    for (final (x, y) in cells) {
      if (monsters.length >= count) break;
      // 立っている場所のすぐ近くには出さない
      if ((x - px).abs() + (y - py).abs() < 7) continue;
      final kind = kinds[i++ % kinds.length];
      final m = WildMonster(
        kind: kind,
        home: (x, y),
        // 3体に1体は、気づくと追いかけてくる
        bold: _random.nextInt(3) == 0,
        seed: _random.nextInt(1 << 20),
      );
      monsters.add(m);
      world.add(m);
    }
  }

  /// 魔物を消す（倒したとき）
  void defeat(WildMonster m) {
    monsters.remove(m);
    m.removeFromParent();
  }

  /// 負けた・にげたとき：少し下がって、しばらく戦わない
  void retreat(WildMonster m) {
    _safe = 3;
    final away = player.position - m.position;
    if (away.length2 > 0) {
      final target = player.position + away.normalized() * tileSize * 1.5;
      if (canStand(target, Roamer.radius)) player.position = target;
    }
  }

  /// 画面をタップした（マップの座標）。話しかけられるものなら、近くまで行って話す
  void tapAt(Vector2 p) {
    if (frozen) return;
    final col = (p.x / tileSize).floor(), row = (p.y / tileSize).floor();
    final me = player.cell;
    final near = (col - me.$1).abs() + (row - me.$2).abs() <= 1;
    final thing = _thingAt(col, row);
    if (thing != null && near) {
      player.faceToward(
        Vector2((col + 0.5) * tileSize, (row + 0.5) * tileSize),
      );
      _interactCell(col, row);
      return;
    }
    // 歩ける場所（話しかけられるものならとなり）まで、道をさがす
    final path = findFieldPath(
      (col: me.$1, row: me.$2),
      (col: col.clamp(0, data.width - 1), row: row.clamp(0, data.height - 1)),
      (c) => data.walkable(c.col, c.row),
    );
    _route
      ..clear()
      ..addAll([
        for (final c in path ?? const <Cell>[])
          Vector2((c.col + 0.5) * tileSize, (c.row + 0.5) * tileSize),
      ]);
    _pendingTalk = thing == null ? null : (col, row);
  }

  (int, int)? _pendingTalk;

  OverworldThing? _thingAt(int col, int row) => switch (data.tileAt(col, row)) {
    'N' => OverworldThing.npc,
    'S' => OverworldThing.sign,
    'I' => OverworldThing.inn,
    'O' => OverworldThing.gate,
    'M' => OverworldThing.master,
    'C' => OverworldThing.cave,
    'K' when !bossDefeated => OverworldThing.boss,
    _ => null,
  };

  void _interactCell(int col, int row) {
    final thing = _thingAt(col, row);
    if (thing == null) return;
    final npc = thing == OverworldThing.npc
        ? data.npcs.where((n) => n.col == col && n.row == row).firstOrNull
        : null;
    stick.setZero();
    _route.clear();
    onThing(thing, npc);
  }

  /// 「しらべる」：向いている先のマスに話しかける
  void interact() {
    if (frozen) return;
    final f = player.facingDelta;
    final c = player.cell;
    for (final d in [1, 2]) {
      final col = c.$1 + f.$1 * d, row = c.$2 + f.$2 * d;
      if (_thingAt(col, row) != null) {
        _interactCell(col, row);
        return;
      }
      if (!data.walkable(col, row)) break;
    }
    // まわり（ななめもふくむ）にあれば、それに話しかける
    for (final (dx, dy) in const [
      (0, -1),
      (1, 0),
      (0, 1),
      (-1, 0),
      (1, 1),
      (-1, 1),
      (1, -1),
      (-1, -1),
    ]) {
      if (_thingAt(c.$1 + dx, c.$2 + dy) != null) {
        player.faceToward(
          Vector2((c.$1 + dx + 0.5) * tileSize, (c.$2 + dy + 0.5) * tileSize),
        );
        _interactCell(c.$1 + dx, c.$2 + dy);
        return;
      }
    }
  }

  /// 宿・門にぶつかったときは、しらべなくても入る（何度も続けて開かない）
  double _bumpWait = 0;

  @override
  void update(double dt) {
    super.update(dt);
    if (_ambush case final m?) {
      // 草むらから飛び出した魔物：「！」を見せてから戦う
      _ambushWait -= dt;
      if (_ambushWait <= 0) {
        _ambush = null;
        onEncounter(m);
      }
      return;
    }
    if (frozen) {
      player.moving = false;
      return;
    }
    if (_hop case final h?) {
      // 段差を飛びおりる（弧をえがいて着地）
      final t = min(1.0, h.t + dt / 0.42);
      player.position = h.from + (h.to - h.from) * t;
      player.hop = sin(t * pi);
      player.moving = true;
      _hop = t >= 1 ? null : (from: h.from, to: h.to, t: t);
      if (t >= 1) {
        player.hop = 0;
        _safe = max(_safe, 0.3);
      }
      player.walked += 2;
      _leaveTrail();
      _followCamera(dt);
      return;
    }
    _safe = max(0, _safe - dt);
    _bumpWait = max(0, _bumpWait - dt);
    var dir = _keyVector();
    if (dir.length2 == 0) dir = stick.clone();
    if (dir.length2 > 0) {
      _route.clear();
      _pendingTalk = null;
    } else if (_route.isNotEmpty) {
      final to = _route.first - player.position;
      if (to.length < 3) {
        _route.removeAt(0);
        if (_route.isEmpty && _pendingTalk != null) {
          final (col, row) = _pendingTalk!;
          _pendingTalk = null;
          player.faceToward(
            Vector2((col + 0.5) * tileSize, (row + 0.5) * tileSize),
          );
          _interactCell(col, row);
        }
      } else {
        dir = to.normalized();
      }
    }
    if (dir.length > 1) dir.normalize();
    _move(dir, dt);
    _leaveTrail();
    _followCamera(dt);
    _checkExit();
    _afterStep();
    _checkMonsters();
  }

  /// 歩いたあと：泳ぐ・草むら・落とし物
  /// ボスを倒した（姿を消す）
  void defeatBoss() {
    bossDefeated = true;
    _boss?.removeFromParent();
    _boss = null;
  }

  void _checkPlate() {
    if (doorOpen) return;
    final plate = data.find('P');
    if (plate == null) return;
    if (rocks.any((r) => r.cell == plate && !r.sliding)) {
      doorOpen = true;
      _door?.open = true;
      onDoorOpened?.call();
    }
  }

  void _afterStep() {
    _checkPlate();
    final c = player.cell;
    final tile = data.tileAt(c.$1, c.$2);
    player.swimming = tile == '~';
    player.inGrass = tile == 'g';
    for (final it in [...items]) {
      if (it.position.distanceTo(player.position) < tileSize * 0.6) {
        items.remove(it);
        it.removeFromParent();
        onItem?.call(it.cell);
      }
    }
    if (c == _lastCell) return;
    _lastCell = c;
    // 草むらに入ると、ときどき魔物が飛び出してくる
    if (tile == 'g' &&
        _safe <= 0 &&
        kinds.isNotEmpty &&
        _random.nextDouble() < ambushChance) {
      final kind = kinds[_random.nextInt(kinds.length)];
      final m = WildMonster(
        kind: kind,
        home: c,
        bold: true,
        seed: _random.nextInt(1 << 20),
      );
      final (fx, fy) = player.facingDelta;
      m.position = player.position + Vector2(fx * 0.8, fy * 0.8) * tileSize;
      m.chasing = true;
      monsters.add(m);
      world.add(m);
      frozen = true;
      player.moving = false;
      _route.clear();
      stick.setZero();
      _keys.clear();
      _ambush = m;
      _ambushWait = 0.55;
    }
  }

  void _leaveTrail() {
    final p = player.position;
    if (_trail.isEmpty || _trail.first.distanceTo(p) > 4) {
      _trail.insert(0, p.clone());
      if (_trail.length > 60) _trail.removeLast();
    }
    for (var i = 0; i < _followers.length; i++) {
      final idx = min(_trail.length - 1, (i + 1) * 8);
      _followers[i].target = _trail[idx];
    }
  }

  /// 仲間を入れかえる（つくもの画面から戻ったとき）
  void setParty(List<FollowerLook> looks) {
    party = looks;
    for (final f in _followers) {
      f.removeFromParent();
    }
    _followers.clear();
    if (!isLoaded) return;
    _addFollowers();
  }

  void _addFollowers() {
    for (var i = 0; i < party.length; i++) {
      final f = Follower(party[i], player.position.clone());
      _followers.add(f);
      world.add(f);
    }
  }

  Vector2 _keyVector() {
    bool on(LogicalKeyboardKey a, LogicalKeyboardKey b) =>
        _keys.contains(a) || _keys.contains(b);
    final v = Vector2(
      (on(LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.keyD) ? 1 : 0) -
          (on(LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA) ? 1.0 : 0),
      (on(LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS) ? 1 : 0) -
          (on(LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW) ? 1.0 : 0),
    );
    return v.length2 > 0 ? v.normalized() : v;
  }

  void _move(Vector2 dir, double dt) {
    // スティックをいっぱいに倒す・Shift で走る。泳いでいるときはゆっくり
    final run =
        (stick.length2 > 0 && stick.length > 0.95) ||
        _keys.contains(LogicalKeyboardKey.shiftLeft) ||
        _keys.contains(LogicalKeyboardKey.shiftRight);
    player.running = run && !player.swimming && dir.length2 > 0.01;
    final speed =
        Roamer.speed *
        (player.running ? 1.6 : 1) *
        (player.swimming ? 0.65 : 1) *
        tileSize;
    // 加速・減速をなめらかに（急に止まったり動いたりしない）
    final want = dir.length2 < 0.01 ? Vector2.zero() : dir * speed;
    final k = 1 - exp(-dt * (want.length2 > 0 ? 14 : 18));
    player.velocity += (want - player.velocity) * k;
    if (player.velocity.length < 4 && want.length2 == 0) {
      player.velocity.setZero();
    }
    if (dir.length2 > 0.01) player.setFacing(dir);
    final vel = player.velocity;
    if (vel.length2 == 0) {
      player.moving = false;
      _push = 0;
      return;
    }
    final before = player.position.clone();
    var p = before.clone();
    var total = vel.length * dt;
    final step = vel.normalized();
    // 段差：上から下へは飛びおりられる
    if (dir.y > 0.35 && dir.y > dir.x.abs() * 0.6) {
      final col = (p.x / tileSize).floor();
      final row = ((p.y + Roamer.radius + 4) / tileSize).floor();
      if (data.tileAt(col, row) == 'J' && data.walkable(col, row + 1)) {
        _hop = (
          from: p.clone(),
          to: Vector2((col + 0.5) * tileSize, (row + 1.5) * tileSize),
          t: 0,
        );
        player.velocity.setZero();
        return;
      }
    }
    while (total > 0) {
      final d = min(total, 4.0);
      total -= d;
      p = resolve(p + step * d, Roamer.radius);
    }
    final moved = p - before;
    player.position = p;
    player.moving = moved.length > 0.05;
    player.walked += moved.length;
    // ほとんど進めなかった：目の前の岩を押す・宿や門に入る
    if (dir.length2 > 0.01 && moved.length < vel.length * dt * 0.35) {
      final f = dir.normalized();
      final at = p + f * tileSize * 0.6;
      final axis = f.x.abs() > f.y.abs()
          ? (f.x.sign.toInt(), 0)
          : (0, f.y.sign.toInt());
      if (!_tryPush(at, axis, dt)) _push = 0;
      _bump(at);
      // ぶつかって止まったら、勢いを消す
      player.velocity.scale(0.5);
    } else {
      _push = 0;
    }
  }

  /// 目の前の岩を押す（しばらく押しつづけると、1マス動く）
  bool _tryPush(Vector2 at, (int, int) d, double dt) {
    final cell = ((at.x / tileSize).floor(), (at.y / tileSize).floor());
    final rock = rocks.where((r) => r.cell == cell && !r.sliding).firstOrNull;
    if (rock == null) return false;
    _push += dt;
    if (_push < 0.3) return true;
    _push = 0;
    final dest = (cell.$1 + d.$1, cell.$2 + d.$2);
    final free =
        data.walkable(dest.$1, dest.$2) &&
        dest.$1 > 0 &&
        dest.$2 > 0 &&
        dest.$1 < data.width - 1 &&
        dest.$2 < data.height - 1 &&
        !rocks.any((r) => r.cell == dest) &&
        !items.any((i) => i.cell == dest) &&
        !monsters.any(
          (m) =>
              m.position.distanceTo(
                Vector2((dest.$1 + 0.5) * tileSize, (dest.$2 + 0.5) * tileSize),
              ) <
              tileSize,
        );
    if (free) rock.slideTo(dest);
    return true;
  }

  /// 宿・門にぶつかったら入る
  void _bump(Vector2 at) {
    if (_bumpWait > 0) return;
    final col = (at.x / tileSize).floor(), row = (at.y / tileSize).floor();
    final t = data.tileAt(col, row);
    if (t == 'I' || t == 'O' || t == 'C') {
      _bumpWait = 1.2;
      _interactCell(col, row);
    }
  }

  void _checkExit() {
    final p = player.position;
    final col = (p.x / tileSize).floor(), row = (p.y / tileSize).floor();
    Side? side;
    if (row < 0) side = Side.north;
    if (row >= data.height) side = Side.south;
    if (col < 0) side = Side.west;
    if (col >= data.width) side = Side.east;
    if (side == null) return;
    final e = data.exits.where((x) => x.side == side).firstOrNull;
    if (e == null) return;
    if (allowExit != null && !allowExit!(e)) {
      // まだ通れない：少し押しもどす
      final back = switch (side) {
        Side.north => Vector2(0, 1),
        Side.south => Vector2(0, -1),
        Side.west => Vector2(1, 0),
        Side.east => Vector2(-1, 0),
      };
      player.position = player.position + back * tileSize * 1.2;
      player.velocity.setZero();
      stick.setZero();
      _keys.clear();
      onBlockedExit?.call(e);
      return;
    }
    frozen = true;
    onExit(e);
  }

  void _checkMonsters() {
    for (final m in monsters) {
      m.playerAt = player.position;
      if (_safe > 0) continue;
      // 体どうしがふれたら（見た目の大きさに合わせた丸どうし）
      if (m.position.distanceTo(player.position) <
          Roamer.radius + tileSize * 0.36) {
        frozen = true;
        _route.clear();
        stick.setZero();
        _keys.clear();
        onEncounter(m);
        return;
      }
    }
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    _keys
      ..clear()
      ..addAll(keysPressed);
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.space ||
            event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.keyZ)) {
      interact();
    }
    return KeyEventResult.handled;
  }

  /// 戦いのあと・話のあとに、また動けるようにする
  void resume() {
    frozen = false;
    _keys.clear();
    stick.setZero();
  }
}

/// 自由に歩く主人公
class Roamer extends PositionComponent {
  Roamer(Vector2 at)
    : super(position: at, size: Vector2.all(tileSize), anchor: Anchor.center);

  /// 1秒に進むマスの数
  static const speed = 4.2;

  /// 体の大きさ（当たり判定。マスの大きさに対する割合）
  static const radius = tileSize * 0.3;

  bool moving = false;
  Facing facing = Facing.down;
  double _walk = 0;
  double _time = 0;

  /// 泳いでいる・草むらにいる・走っている
  bool swimming = false;
  bool inGrass = false;
  bool running = false;

  /// 段差を飛んでいる高さ（0〜1）
  double hop = 0;

  /// 今の速さ（マップの座標／秒）
  Vector2 velocity = Vector2.zero();

  /// 歩いた道のり（歩く絵の動きは、進んだぶんだけ進める）
  double walked = 0;

  (int, int) get cell =>
      ((position.x / tileSize).floor(), (position.y / tileSize).floor());

  (int, int) get facingDelta => switch (facing) {
    Facing.up => (0, -1),
    Facing.down => (0, 1),
    Facing.left => (-1, 0),
    Facing.right => (1, 0),
  };

  void setFacing(Vector2 d) {
    facing = d.x.abs() > d.y.abs()
        ? (d.x > 0 ? Facing.right : Facing.left)
        : (d.y > 0 ? Facing.down : Facing.up);
  }

  void faceToward(Vector2 p) => setFacing(p - position);

  @override
  void update(double dt) {
    priority = (position.y / tileSize * 10).round() + 5;
    _time += dt;
    // 足の動きは進んだ道のりに合わせる（すべるように見えない）
    _walk = walked / (tileSize * (running ? 1.25 : 0.95));
  }

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    if (swimming) {
      // 泳ぐ：体の上半分だけが水から出て、まわりに波の輪
      canvas.save();
      canvas.clipRect(ui.Rect.fromLTWH(-s, -s, s * 3, s * 1.62));
      canvas.translate(0, s * 0.22 + sin(_time * 3) * 1.2);
      paintHero(canvas, s, facing: facing, walk: _walk, moving: false);
      canvas.restore();
      for (var i = 0; i < 2; i++) {
        final k = (_time * 0.8 + i * 0.5) % 1;
        canvas.drawOval(
          ui.Rect.fromCenter(
            center: ui.Offset(s / 2, s * 0.84),
            width: s * (0.55 + k * 0.5),
            height: s * (0.2 + k * 0.16),
          ),
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = ui.Color.fromRGBO(255, 255, 255, 0.6 * (1 - k)),
        );
      }
      return;
    }
    if (hop > 0) {
      canvas.drawOval(
        ui.Rect.fromCenter(
          center: ui.Offset(s / 2, s * 0.93),
          width: s * 0.45 * (1 - hop * 0.3),
          height: s * 0.1,
        ),
        ui.Paint()..color = const ui.Color(0x33000000),
      );
      canvas.save();
      canvas.translate(0, -hop * s * 0.55);
    }
    paintHero(canvas, s, facing: facing, walk: _walk, moving: moving);
    if (hop > 0) canvas.restore();
    if (inGrass) {
      // 草むら：足もとが草にかくれる
      final blade = ui.Paint()
        ..strokeWidth = 1.6
        ..strokeCap = ui.StrokeCap.round;
      for (var i = 0; i < 9; i++) {
        final x = s * (0.12 + i * 0.095);
        final sway = sin(_time * 4 + i) * (moving ? 2.2 : 0.8);
        blade.color = i.isEven
            ? const ui.Color(0xFF3F7A2C)
            : const ui.Color(0xFF5E9A3A);
        canvas.drawLine(
          ui.Offset(x, s * 0.98),
          ui.Offset(x + sway, s * (0.66 + (i % 3) * 0.04)),
          blade,
        );
      }
    }
  }
}

/// 道を歩き回る魔物。気の強い魔物は、近づくと追いかけてくる
class WildMonster extends PositionComponent
    with HasGameReference<OverworldGame> {
  WildMonster({
    required this.kind,
    required this.home,
    required this.bold,
    required int seed,
  }) : _random = Random(seed),
       super(
         position: Vector2(
           (home.$1 + 0.5) * tileSize,
           (home.$2 + 0.5) * tileSize,
         ),
         size: Vector2.all(tileSize * 1.05),
         anchor: Anchor.center,
       );

  final WildKind kind;
  final (int, int) home;

  /// 近づくと追いかけてくる
  final bool bold;
  final Random _random;

  /// 主人公の位置（ゲームが毎フレーム入れる）
  Vector2 playerAt = Vector2.zero();

  Vector2? _target;
  double _wait = 0;
  double _t = 0;

  /// 主人公に気づいている（頭の上に「！」）
  bool chasing = false;

  static const _radius = tileSize * 0.3;

  @override
  void update(double dt) {
    _t += dt;
    priority = (position.y / tileSize * 10).round() + 4;
    final toPlayer = playerAt - position;
    final dist = toPlayer.length / tileSize;
    if (bold && dist < 4.2) {
      chasing = true;
    } else if (dist > 7) {
      chasing = false;
    }
    if (game.frozen) return;
    if (chasing) {
      _step(toPlayer, 2.3, dt);
      return;
    }
    if (_wait > 0) {
      _wait -= dt;
      return;
    }
    final t = _target;
    if (t == null || (t - position).length < 2) {
      _target = _pickTarget();
      _wait = 0.6 + _random.nextDouble() * 2.2;
      return;
    }
    if (!_step(t - position, 1.1, dt)) _target = null;
  }

  Vector2? _pickTarget() {
    for (var i = 0; i < 8; i++) {
      final c = home.$1 + _random.nextInt(9) - 4;
      final r = home.$2 + _random.nextInt(9) - 4;
      if (game.data.walkable(c, r)) {
        return Vector2((c + 0.5) * tileSize, (r + 0.5) * tileSize);
      }
    }
    return null;
  }

  /// [dir] の向きへ進む。進めなければ false
  bool _step(Vector2 dir, double speed, double dt) {
    if (dir.length2 == 0) return false;
    final before = position.clone();
    final next = game.resolve(
      position + dir.normalized() * speed * tileSize * dt,
      _radius,
      monster: true,
    );
    position = next;
    return next.distanceTo(before) > speed * tileSize * dt * 0.3;
  }

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(s / 2, s * 0.9),
        width: s * 0.62,
        height: s * 0.16,
      ),
      ui.Paint()..color = const ui.Color(0x33000000),
    );
    final hop = sin(_t * (chasing ? 12 : 5)).abs() * s * 0.05;
    canvas.save();
    canvas.translate(0, -hop);
    paintEnemy(canvas, s, kind.enemy.look, _t, color: kind.enemy.color);
    canvas.restore();
    if (chasing) {
      // 気づいた：「！」の吹き出し
      final bubble = ui.Rect.fromCenter(
        center: ui.Offset(s * 0.78, -s * 0.12),
        width: s * 0.34,
        height: s * 0.36,
      );
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(bubble, ui.Radius.circular(s * 0.1)),
        ui.Paint()..color = const ui.Color(0xFFFFFFFF),
      );
      canvas.drawRRect(
        ui.RRect.fromRectAndRadius(bubble, ui.Radius.circular(s * 0.1)),
        ui.Paint()
          ..color = const ui.Color(0xFFC62828)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      final mark = ui.Paint()..color = const ui.Color(0xFFC62828);
      canvas.drawRect(
        ui.Rect.fromLTWH(
          bubble.center.dx - 1.5,
          bubble.top + 3,
          3,
          bubble.height * 0.45,
        ),
        mark,
      );
      canvas.drawCircle(
        ui.Offset(bubble.center.dx, bubble.bottom - 4),
        1.8,
        mark,
      );
    }
  }
}

/// 出口のしるし：矢印と行き先の名前。木のすき間だけだと出口が分かりにくいため
class ExitMarker extends PositionComponent {
  ExitMarker(this.exit, int width, int height, {int? badges})
    : super(anchor: Anchor.center, priority: 400) {
    final mid = (exit.from + exit.to + 1) / 2;
    position = switch (exit.side) {
      Side.north => Vector2(mid * tileSize, 1.5 * tileSize),
      Side.south => Vector2(mid * tileSize, (height - 1.5) * tileSize),
      Side.west => Vector2(1.5 * tileSize, mid * tileSize),
      Side.east => Vector2((width - 1.5) * tileSize, mid * tileSize),
    };
    final area = Overworld.areaOrNull(exit.target);
    final name = area == null
        ? ''
        : area.kind == AreaKind.town
        ? area.name
        : '${area.name} Lv${area.level}';
    final label = badges == null ? name : '$name（バッジ$badges個）';
    _label = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontFamily: bodyFontFamily,
          fontSize: 11,
          color: const ui.Color(0xFF4A3B2C),
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
  }

  final OverworldExit exit;
  late final TextPainter _label;
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(ui.Canvas canvas) {
    // 出口の向きへ、ゆっくり前後に動く矢印
    final (dx, dy) = switch (exit.side) {
      Side.north => (0.0, -1.0),
      Side.south => (0.0, 1.0),
      Side.west => (-1.0, 0.0),
      Side.east => (1.0, 0.0),
    };
    final bob = sin(_t * 3) * 3;
    final c = ui.Offset(dx * (6 + bob), dy * (6 + bob));
    const a = 7.0;
    final path = ui.Path()
      ..moveTo(c.dx + dx * a, c.dy + dy * a)
      ..lineTo(c.dx - dx * a * 0.6 - dy * a, c.dy - dy * a * 0.6 + dx * a)
      ..lineTo(c.dx - dx * a * 0.6 + dy * a, c.dy - dy * a * 0.6 - dx * a)
      ..close();
    canvas.drawPath(path, ui.Paint()..color = const ui.Color(0xE6FFF8E7));
    canvas.drawPath(
      path,
      ui.Paint()
        ..color = const ui.Color(0xFF4A3B2C)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    if (_label.width == 0) return;
    // 名前は矢印の内側（地図の中寄り）に出す
    // 東西の出口では、地図の端で切れないよう、矢印の上の内側に寄せる
    final lc = dy != 0
        ? ui.Offset(0, -dy * 16)
        : ui.Offset(-dx * (_label.width / 2 - 2), -16);
    final box = ui.Rect.fromCenter(
      center: lc,
      width: _label.width + 10,
      height: _label.height + 4,
    );
    canvas.drawRRect(
      ui.RRect.fromRectAndRadius(box, const ui.Radius.circular(6)),
      ui.Paint()..color = const ui.Color(0xD9FFF8E7),
    );
    _label.paint(canvas, box.topLeft + const ui.Offset(5, 2));
  }
}

/// ついてくる仲間の姿
typedef FollowerLook = ({String look, int? color, int form});

/// 主人公のあとをついて歩く仲間（つくも）
class Follower extends PositionComponent {
  Follower(this.look, Vector2 at)
    : super(
        position: at,
        size: Vector2.all(tileSize * 0.9),
        anchor: const Anchor(0.5, 0.85),
      ) {
    target = at.clone();
  }

  final FollowerLook look;
  late Vector2 target;
  double _t = Random().nextDouble() * 10;
  double _hop = 0;

  @override
  void update(double dt) {
    _t += dt;
    final to = target - position;
    final d = to.length;
    if (d > 0.5) {
      // 離れるほど速く追いかける
      final step = min(d, (60 + d * 3) * dt);
      position += to.normalized() * step;
      _hop += dt * 9;
    } else {
      _hop = 0;
    }
    priority = (position.y / tileSize * 10).round() + 4;
  }

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(s / 2, s * 0.88),
        width: s * 0.55,
        height: s * 0.14,
      ),
      ui.Paint()..color = const ui.Color(0x38000000),
    );
    // 仲間のしるし：足もとの金色の輪（道の魔物と見分ける）
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(s / 2, s * 0.88),
        width: s * 0.62,
        height: s * 0.18,
      ),
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const ui.Color(0xCCF2C94C),
    );
    canvas.save();
    canvas.translate(0, -sin(_hop).abs() * s * 0.08);
    paintTsukumo(canvas, s, look.look, look.color, look.form, _t);
    canvas.restore();
  }
}

/// 押して動かせる岩
class RockToken extends PositionComponent {
  RockToken(this.cell)
    : super(
        position: Vector2(
          (cell.$1 + 0.5) * tileSize,
          (cell.$2 + 0.5) * tileSize,
        ),
        size: Vector2.all(tileSize),
        anchor: Anchor.center,
      );

  (int, int) cell;
  Vector2? _to;
  bool get sliding => _to != null;

  void slideTo((int, int) c) {
    cell = c;
    _to = Vector2((c.$1 + 0.5) * tileSize, (c.$2 + 0.5) * tileSize);
  }

  @override
  void update(double dt) {
    if (_to case final to?) {
      final d = to - position;
      final step = tileSize * 4 * dt;
      if (d.length <= step) {
        position = to;
        _to = null;
      } else {
        position += d.normalized() * step;
      }
    }
    priority = (position.y / tileSize * 10).round() + 3;
  }

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(s * 0.56, s * 0.86),
        width: s * 0.9,
        height: s * 0.26,
      ),
      ui.Paint()
        ..color = const ui.Color(0x47000000)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 2),
    );
    final body = ui.Path()
      ..moveTo(s * 0.1, s * 0.82)
      ..quadraticBezierTo(s * 0.04, s * 0.42, s * 0.34, s * 0.2)
      ..quadraticBezierTo(s * 0.62, s * 0.06, s * 0.84, s * 0.3)
      ..quadraticBezierTo(s * 1.0, s * 0.56, s * 0.9, s * 0.84)
      ..close();
    canvas.drawPath(
      body,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          ui.Offset(s * 0.36, s * 0.3),
          s * 0.8,
          const [
            ui.Color(0xFFD9D4CA),
            ui.Color(0xFF9A9286),
            ui.Color(0xFF5E574E),
          ],
          const [0, 0.5, 1],
        ),
    );
    canvas.drawLine(
      ui.Offset(s * 0.42, s * 0.36),
      ui.Offset(s * 0.56, s * 0.58),
      ui.Paint()
        ..color = const ui.Color(0x664A443C)
        ..strokeWidth = 1,
    );
  }
}

/// 地面できらきら光る落とし物
class ItemSparkle extends PositionComponent {
  ItemSparkle(this.cell)
    : super(
        position: Vector2(
          (cell.$1 + 0.5) * tileSize,
          (cell.$2 + 0.5) * tileSize,
        ),
        size: Vector2.all(tileSize),
        anchor: Anchor.center,
        priority: 2,
      );

  final (int, int) cell;
  double _t = Random().nextDouble() * 5;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    final c = ui.Offset(s / 2, s * 0.6);
    final tw = (sin(_t * 3) + 1) / 2;
    canvas.drawCircle(
      c,
      s * 0.28,
      ui.Paint()..color = ui.Color.fromRGBO(255, 240, 170, 0.18 + tw * 0.2),
    );
    final r = s * (0.12 + tw * 0.08);
    final star = ui.Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r * 0.25, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r * 0.25, c.dy)
      ..close()
      ..moveTo(c.dx - r, c.dy)
      ..lineTo(c.dx, c.dy + r * 0.25)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx, c.dy - r * 0.25)
      ..close();
    canvas.drawPath(star, ui.Paint()..color = const ui.Color(0xFFFFF6C8));
  }
}

/// 町の主（金色の飾りをつけた人）
class MasterToken extends PositionComponent {
  MasterToken((int, int) cell, this.color)
    : super(
        position: Vector2(cell.$1 * tileSize, cell.$2 * tileSize),
        size: Vector2.all(tileSize),
        priority: cell.$2 * 10 + 4,
      );

  final int color;
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    // 足もとの光る輪
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(s / 2, s * 0.92),
        width: s * 0.9,
        height: s * 0.26,
      ),
      ui.Paint()
        ..color = ui.Color.fromRGBO(242, 201, 76, 0.25 + sin(_t * 2) * 0.1),
    );
    canvas.save();
    canvas.translate(-s * 0.08, -s * 0.2);
    paintHero(canvas, s * 1.16, look: HeroLook.villager(color));
    canvas.restore();
    // 頭の上の金の星（町の主のしるし）
    final c = ui.Offset(s / 2, -s * 0.32 + sin(_t * 2.5) * 1.5);
    final r = s * 0.13;
    final star = ui.Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final pt = c + ui.Offset(cos(a) * rr, sin(a) * rr);
      i == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
    }
    star.close();
    canvas.drawPath(star, ui.Paint()..color = const ui.Color(0xFFF2C94C));
    canvas.drawPath(
      star,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const ui.Color(0xFF8A6A1E),
    );
  }
}

/// 洞くつの石の扉（スイッチで開く）
class DoorToken extends PositionComponent {
  DoorToken((int, int) cell)
    : super(
        position: Vector2(cell.$1 * tileSize, cell.$2 * tileSize),
        size: Vector2.all(tileSize),
        priority: cell.$2 * 10 + 3,
      );

  bool open = false;
  double _lift = 0;

  @override
  void update(double dt) {
    if (open) _lift = min(1, _lift + dt * 1.2);
  }

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    if (_lift >= 1) {
      // 開いたあとは、床に溝だけがのこる
      canvas.drawRect(
        ui.Rect.fromLTWH(2, s * 0.42, s - 4, s * 0.16),
        ui.Paint()..color = const ui.Color(0x55000000),
      );
      return;
    }
    canvas.save();
    canvas.clipRect(ui.Rect.fromLTWH(0, -s, s, s * 2));
    final h = s * 1.3 * (1 - _lift);
    final r = ui.Rect.fromLTWH(1, s - h, s - 2, h);
    canvas.drawRect(
      r,
      ui.Paint()
        ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, const [
          ui.Color(0xFF8E96A6),
          ui.Color(0xFF4E5566),
        ]),
    );
    final line = ui.Paint()
      ..color = const ui.Color(0x88262A33)
      ..strokeWidth = 1;
    for (var y = r.top + 8; y < r.bottom; y += 8) {
      canvas.drawLine(ui.Offset(r.left, y), ui.Offset(r.right, y), line);
    }
    // スイッチとつながっている青い紋様
    canvas.drawCircle(
      ui.Offset(s / 2, r.top + h * 0.45),
      s * 0.14,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const ui.Color(0xCC7FF6FF),
    );
    canvas.restore();
  }
}

/// 洞くつのボス（大きな魔物）
class BossToken extends PositionComponent {
  BossToken((int, int) cell, this.look, this.color)
    : super(
        position: Vector2(
          (cell.$1 + 0.5) * tileSize,
          (cell.$2 + 0.5) * tileSize,
        ),
        size: Vector2.all(tileSize * 1.9),
        anchor: const Anchor(0.5, 0.75),
        priority: cell.$2 * 10 + 6,
      );

  final String look;
  final int color;
  double _t = 0;

  @override
  void update(double dt) => _t += dt;

  @override
  void render(ui.Canvas canvas) {
    final s = size.x;
    canvas.drawCircle(
      ui.Offset(s / 2, s * 0.55),
      s * 0.5,
      ui.Paint()
        ..shader = ui.Gradient.radial(ui.Offset(s / 2, s * 0.55), s * 0.5, [
          ui.Color.fromRGBO(255, 80, 120, 0.25 + sin(_t * 2) * 0.08),
          const ui.Color(0x00FF5078),
        ]),
    );
    canvas.drawOval(
      ui.Rect.fromCenter(
        center: ui.Offset(s / 2, s * 0.9),
        width: s * 0.7,
        height: s * 0.16,
      ),
      ui.Paint()..color = const ui.Color(0x55000000),
    );
    canvas.save();
    canvas.translate(0, -sin(_t * 1.6).abs() * s * 0.03);
    paintEnemy(canvas, s, look, _t, color: color);
    canvas.restore();
  }
}
