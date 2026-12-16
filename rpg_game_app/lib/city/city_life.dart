part of 'word_city_screens.dart';

// ─────────────────────────────────────────────────────────────
// 街のくらし：歩く人・走る車・川の船・公園でくつろぐ人
// ─────────────────────────────────────────────────────────────

enum _AgentKind { walker, car, boat, stroller }

/// 街の中を動くもの1つ。動きは時間だけで決まる（同じ時間なら同じ場所）
class _Agent {
  _Agent({
    required this.kind,
    required this.path,
    required this.speed,
    required this.side,
    required this.phase,
    required this.color,
    this.color2 = Colors.white,
    this.center,
    this.radius = 0,
  });

  final _AgentKind kind;

  /// 通る区画の中心（列, 行）。行って戻ってをくり返す
  final List<(double, double)> path;

  /// 1秒に進む区画の数
  final double speed;

  /// 道のどちら側を通るか（−1 か 1）
  final double side;
  final double phase;
  final Color color;
  final Color color2;

  /// その場でぐるぐる歩く人（公園など）の中心と半径（区画の単位）
  final (double, double)? center;
  final double radius;

  /// 時間 [t] 秒の位置（列, 行）と、進む向き（列, 行）
  ((double, double), (double, double)) at(double t) {
    final c = center;
    if (c != null) {
      final a = phase + t * speed / max(0.05, radius);
      final p = (c.$1 + cos(a) * radius, c.$2 + sin(a) * radius * 0.8);
      return (p, (-sin(a), cos(a)));
    }
    if (path.length < 2) return (path.first, (1, 0));
    final n = path.length - 1;
    var x = (t * speed + phase) % (2 * n);
    var back = false;
    if (x > n) {
      x = 2 * n - x;
      back = true;
    }
    final i = min(n - 1, x.floor());
    final f = x - i;
    final a = path[i], b = path[i + 1];
    var d = (b.$1 - a.$1, b.$2 - a.$2);
    if (back) d = (-d.$1, -d.$2);
    // 進む向きの右側へずらす（車は車線、人は歩道）
    final o = side * (kind == _AgentKind.car ? 0.1 : 0.26);
    final px = a.$1 + (b.$1 - a.$1) * f - d.$2 * o;
    final py = a.$2 + (b.$2 - a.$2) * f + d.$1 * o;
    return ((px, py), d);
  }
}

/// 街の人や車を、区画ごとに分けて描くための入れもの
class _Crowd extends ChangeNotifier {
  _Crowd(this.agents);

  final List<_Agent> agents;

  /// いまの時間の、区画ごとの（もの, 位置, 向き）
  var byCell = <int, List<(_Agent, (double, double), (double, double))>>{};
  var time = 0.0;

  void tick(double t) {
    time = t;
    final m = <int, List<(_Agent, (double, double), (double, double))>>{};
    for (final a in agents) {
      final (p, d) = a.at(t);
      final cell = p.$2.round() * WordCity.stride + p.$1.round();
      (m[cell] ??= []).add((a, p, d));
    }
    // 同じ区画の中では、奥（列+行が小さい）から
    for (final l in m.values) {
      l.sort((x, y) => (x.$2.$1 + x.$2.$2).compareTo(y.$2.$1 + y.$2.$2));
    }
    byCell = m;
    notifyListeners();
  }

  static const _shirts = [
    Color(0xFFFF5C7A),
    Color(0xFF3FB6FF),
    Color(0xFFFFC93C),
    Color(0xFF2ECC71),
    Color(0xFF9B6BFF),
    Color(0xFFFF8A3D),
    Color(0xFFFFFFFF),
  ];
  static const _cars = [
    Color(0xFFF0504A),
    Color(0xFF3F8CFF),
    Color(0xFFFFD43B),
    Color(0xFFF7F5F0),
    Color(0xFF2ECC71),
  ];

  /// 街の形から、人・車・船を決める（同じ街なら毎回同じ）
  static _Crowd of(WordCity city) {
    final rng = Random(7);
    final st = WordCity.stride;
    final agents = <_Agent>[];
    (double, double) pos(int cell) =>
        ((cell % st).toDouble(), (cell ~/ st).toDouble());
    List<int> nearby(int cell, CityBuildingType t) {
      final c = cell % st, r = cell ~/ st;
      return [
        for (final (dc, dr) in [(0, -1), (1, 0), (0, 1), (-1, 0)])
          if (c + dc >= 0 &&
              r + dr >= 0 &&
              c + dc < city.size &&
              r + dr < city.size &&
              city.tiles[(r + dr) * st + c + dc]?.type == t)
            (r + dr) * st + c + dc,
      ];
    }

    /// つながった道（川）をたどる道すじ
    List<(double, double)> route(int start, CityBuildingType t, int steps) {
      final out = [start];
      var prev = -1;
      for (var k = 0; k < steps; k++) {
        final n = nearby(out.last, t);
        if (n.isEmpty) break;
        final next = n.length > 1 ? (n..remove(prev)) : n;
        prev = out.last;
        out.add(next[rng.nextInt(next.length)]);
      }
      return [for (final c in out) pos(c)];
    }

    final cells = city.tiles.keys.where(city.inside).toList()..sort();
    final roads = [
      for (final c in cells)
        if (city.tiles[c]!.type == CityBuildingType.road) c,
    ];
    final water = [
      for (final c in cells)
        if (city.tiles[c]!.type == CityBuildingType.water) c,
    ];
    final pop = city.population;

    // 歩く人（人口が多いほどふえる）
    final walkers = roads.isEmpty ? 0 : min(36, 2 + pop ~/ 40);
    for (var k = 0; k < walkers; k++) {
      final start = roads[rng.nextInt(roads.length)];
      final p = route(start, CityBuildingType.road, 24);
      agents.add(
        _Agent(
          kind: _AgentKind.walker,
          path: p,
          speed: 0.28 + rng.nextDouble() * 0.15,
          side: rng.nextBool() ? 1 : -1,
          phase: rng.nextDouble() * 40,
          color: _shirts[rng.nextInt(_shirts.length)],
          color2: const [
            Color(0xFF2A2350),
            Color(0xFF5B3A1E),
            Color(0xFF3D5A80),
          ][rng.nextInt(3)],
          center: p.length < 2 ? p.first : null,
          radius: p.length < 2 ? 0.3 : 0,
        ),
      );
    }
    // 車（道路の数で）
    final linked = [
      for (final c in roads)
        if (city.connections(c) != 0) c,
    ];
    final cars = linked.isEmpty ? 0 : min(14, 1 + linked.length ~/ 3);
    for (var k = 0; k < cars; k++) {
      final p = route(
        linked[rng.nextInt(linked.length)],
        CityBuildingType.road,
        30,
      );
      if (p.length < 2) continue;
      agents.add(
        _Agent(
          kind: _AgentKind.car,
          path: p,
          speed: 0.7 + rng.nextDouble() * 0.4,
          side: 1,
          phase: rng.nextDouble() * 40,
          color: _cars[rng.nextInt(_cars.length)],
        ),
      );
    }
    // 船（川・池）
    final boats = water.isEmpty ? 0 : min(6, 1 + water.length ~/ 4);
    for (var k = 0; k < boats; k++) {
      final p = route(
        water[rng.nextInt(water.length)],
        CityBuildingType.water,
        20,
      );
      agents.add(
        _Agent(
          kind: _AgentKind.boat,
          path: p,
          speed: 0.25,
          side: 0,
          phase: rng.nextDouble() * 30,
          color: _cars[rng.nextInt(_cars.length)],
          center: p.length < 2 ? p.first : null,
          radius: p.length < 2 ? 0.3 : 0,
        ),
      );
    }
    // 公園・広場などでくつろぐ人、建物の前を歩く人
    for (final c in cells) {
      final t = city.tiles[c]!.type;
      final relax = switch (t) {
        CityBuildingType.park ||
        CityBuildingType.plaza ||
        CityBuildingType.fountain ||
        CityBuildingType.statue => 2,
        CityBuildingType.flowers ||
        CityBuildingType.forest ||
        CityBuildingType.farm => 1,
        CityBuildingType.road || CityBuildingType.water => 0,
        _ => agents.length < 60 ? 1 : 0,
      };
      for (var k = 0; k < relax; k++) {
        final (x, y) = pos(c);
        // 建物の人は、建物の手前（列+行の大きい側）を歩く
        final front = !t.decor;
        agents.add(
          _Agent(
            kind: _AgentKind.stroller,
            path: [(x, y)],
            speed: 0.12 + rng.nextDouble() * 0.08,
            side: 0,
            phase: rng.nextDouble() * 2 * pi,
            color: _shirts[rng.nextInt(_shirts.length)],
            color2: const Color(0xFF2A2350),
            center: front ? (x + 0.32, y + 0.32) : (x, y),
            radius: front ? 0.12 : 0.28 + rng.nextDouble() * 0.1,
          ),
        );
      }
    }
    return _Crowd(agents);
  }
}

/// 1つの区画にいる人・車・船を描く（区画の画像と同じ位置・大きさ）
class _LifePainter extends CustomPainter {
  _LifePainter(this.crowd, this.cell, this.origin, this.s, this.n)
    : super(repaint: crowd);

  final _Crowd crowd;
  final int cell;

  /// 盤の広さ
  final int n;

  /// 区画の画像の左上（盤の上の位置）
  final Offset origin;
  final double s;

  /// 区画の位置（列, 行）→ 盤の上の点（地面の高さ）
  Offset _board(double c, double r) =>
      Offset((c - r + n - 1) * 120.7 * s + 128 * s, (c + r) * 64 * s + 173 * s);

  @override
  void paint(Canvas canvas, Size size) {
    final list = crowd.byCell[cell];
    if (list == null) return;
    for (final (a, p, d) in list) {
      final at = _board(p.$1, p.$2) - origin;
      // 画面の上での向き（列は右下、行は左下）
      final dir = Offset((d.$1 - d.$2) * 120.7, (d.$1 + d.$2) * 64);
      switch (a.kind) {
        case _AgentKind.walker:
        case _AgentKind.stroller:
          _person(canvas, at, a, dir);
        case _AgentKind.car:
          _car(canvas, at, a, dir);
        case _AgentKind.boat:
          _boat(canvas, at, a, dir);
      }
    }
  }

  void _person(Canvas canvas, Offset at, _Agent a, Offset dir) {
    final u = s * 1.15;
    final step = sin(crowd.time * 9 + a.phase * 3);
    // かげ
    canvas.drawOval(
      Rect.fromCenter(center: at, width: 12 * u, height: 5 * u),
      Paint()..color = const Color(0x33000000),
    );
    final leg = Paint()
      ..color = a.color2
      ..strokeWidth = 3.2 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      at + Offset(-1.8 * u, -7 * u),
      at + Offset(-1.8 * u + step * 2 * u, -0.8 * u),
      leg,
    );
    canvas.drawLine(
      at + Offset(1.8 * u, -7 * u),
      at + Offset(1.8 * u - step * 2 * u, -0.8 * u),
      leg,
    );
    // からだ
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: at + Offset(0, -12 * u),
        width: 8 * u,
        height: 10 * u,
      ),
      Radius.circular(3.5 * u),
    );
    canvas.drawRRect(body, Paint()..color = a.color);
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 * u
        ..color = const Color(0x40000000),
    );
    // 腕
    final arm = Paint()
      ..color = a.color
      ..strokeWidth = 2.4 * u
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      at + Offset(-4 * u, -14 * u),
      at + Offset(-4.6 * u - step * 1.5 * u, -9 * u),
      arm,
    );
    canvas.drawLine(
      at + Offset(4 * u, -14 * u),
      at + Offset(4.6 * u + step * 1.5 * u, -9 * u),
      arm,
    );
    // 頭と髪
    final head = at + Offset(0, -20.5 * u);
    canvas.drawCircle(head, 4.2 * u, Paint()..color = const Color(0xFFFFD9B8));
    canvas.drawArc(
      Rect.fromCircle(center: head, radius: 4.4 * u),
      pi,
      pi,
      true,
      Paint()..color = a.color2,
    );
  }

  void _car(Canvas canvas, Offset at, _Agent a, Offset dir) {
    final u = s * 1.1;
    final len = dir.distance == 0 ? 1.0 : dir.distance;
    final f = dir / len; // 進む向き（画面の上）
    final r = Offset(-f.dy, f.dx);
    // 平行四辺形の車体（地面の上の長方形を、ななめに見た形）
    Path box(double l, double w, double lift) {
      Offset q(double x, double y) =>
          at + f * (x * u) + r * (y * u * 0.55) + Offset(0, -lift * u);
      return Path()..addPolygon([q(-l, -w), q(l, -w), q(l, w), q(-l, w)], true);
    }

    canvas.drawPath(box(15, 9, -1), Paint()..color = const Color(0x40000000));
    // 側面（下の厚み）
    for (var k = 0; k < 4; k++) {
      canvas.drawPath(
        box(14, 8, k * 1.6),
        Paint()..color = Color.lerp(Colors.black, a.color, 0.62)!,
      );
    }
    canvas.drawPath(box(14, 8, 7), Paint()..color = a.color);
    // 屋根と窓
    canvas.drawPath(box(7, 6.2, 13), Paint()..color = const Color(0xFF9ED8FF));
    canvas.drawPath(box(5.5, 5.4, 14.5), Paint()..color = a.color);
    canvas.drawPath(
      box(14, 8, 7),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 * u
        ..color = const Color(0x40000000),
    );
  }

  void _boat(Canvas canvas, Offset at, _Agent a, Offset dir) {
    final u = s * 1.2;
    final bob = sin(crowd.time * 2 + a.phase) * 1.2 * u;
    final p = at + Offset(0, bob - 3 * u);
    final hull = Path()
      ..moveTo(p.dx - 14 * u, p.dy - 3 * u)
      ..lineTo(p.dx + 14 * u, p.dy - 3 * u)
      ..lineTo(p.dx + 9 * u, p.dy + 4 * u)
      ..lineTo(p.dx - 9 * u, p.dy + 4 * u)
      ..close();
    canvas.drawOval(
      Rect.fromCenter(
        center: at + Offset(0, 3 * u),
        width: 34 * u,
        height: 8 * u,
      ),
      Paint()..color = const Color(0x55FFFFFF),
    );
    canvas.drawPath(hull, Paint()..color = a.color);
    canvas.drawRect(
      Rect.fromLTWH(p.dx - 5 * u, p.dy - 10 * u, 9 * u, 7 * u),
      Paint()..color = Colors.white,
    );
    canvas.drawRect(
      Rect.fromLTWH(p.dx - 3.5 * u, p.dy - 8.5 * u, 6 * u, 3 * u),
      Paint()..color = const Color(0xFF9ED8FF),
    );
  }

  @override
  bool shouldRepaint(_LifePainter old) =>
      old.crowd != crowd || old.origin != origin || old.s != s || old.n != n;
}

/// 盤の時計：動きを止める設定のときは止まる
class _CityClock extends StatefulWidget {
  const _CityClock({required this.city, required this.builder});
  final WordCity city;
  final Widget Function(_Crowd crowd) builder;

  @override
  State<_CityClock> createState() => _CityClockState();
}

class _CityClockState extends State<_CityClock>
    with SingleTickerProviderStateMixin {
  late _Crowd _crowd = _Crowd.of(widget.city);
  late final Ticker _ticker = createTicker(
    (d) => _crowd.tick(d.inMicroseconds / 1e6),
  );
  String _shape = '';

  String _shapeOf(WordCity c) => [
    c.size,
    c.population ~/ 40,
    for (final e in c.tiles.entries) '${e.key}${e.value.type.index}',
  ].join(',');

  @override
  void initState() {
    super.initState();
    _shape = _shapeOf(widget.city);
    _crowd.tick(0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) unawaited(_ticker.start());
  }

  @override
  void didUpdateWidget(_CityClock old) {
    super.didUpdateWidget(old);
    final shape = _shapeOf(widget.city);
    if (shape != _shape) {
      // 街の形が変わったら、人や車を決めなおす（時間はそのまま）
      _shape = shape;
      final t = _crowd.time;
      _crowd.dispose();
      _crowd = _Crowd.of(widget.city)..tick(t);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _crowd.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_crowd);
}
