part of 'word_city_screens.dart';

// ─────────────────────────────────────────────────────────────
// 街のくらし：家から出て、道を通ってお店や学校・公園へ行き、
// しばらくすると別の場所へ向かう人。行き先へ走る車、川を進む船。
// ─────────────────────────────────────────────────────────────

enum _AgentKind { walker, car, boat }

/// 区画の単位の位置（列, 行）
typedef _P = (double, double);

/// 街の中を動くもの1つ
class _Agent {
  _Agent({
    required this.kind,
    required this.speed,
    required this.side,
    required this.phase,
    required this.color,
    required this.home,
    this.color2 = Colors.white,
  }) : at = home;

  final _AgentKind kind;

  /// 1秒に進む区画の数
  final double speed;

  /// 道のどちら側を通るか（−1 か 1）
  final double side;
  final double phase;
  final Color color;
  final Color color2;

  /// 住んでいる区画（人）。車・船は使わない
  final int home;

  /// いまいる区画（行き先に着いたらそこになる）
  int at;

  /// 通る点と、そこまでの道のり
  List<_P> route = const [];
  List<double> _len = const [];
  double _along = 0;

  /// 止まっている残りの時間（建物の中・立ち止まり）
  double wait = 0;

  /// 建物の中にいる（見えない）
  bool inside = false;

  /// 公園などで、あと何回うろうろするか
  int linger = 0;

  _P pos = (0, 0);
  _P dir = (1, 0);
  bool moving = false;

  void go(List<_P> r) {
    route = r;
    _along = 0;
    final l = <double>[0];
    for (var i = 1; i < r.length; i++) {
      final dx = r[i].$1 - r[i - 1].$1, dy = r[i].$2 - r[i - 1].$2;
      l.add(l.last + sqrt(dx * dx + dy * dy));
    }
    _len = l;
    if (r.isNotEmpty) pos = r.first;
  }

  /// [dt] 秒だけ進む。道の終わりに着いたら true
  bool step(double dt) {
    if (route.length < 2) return true;
    _along += speed * dt;
    final total = _len.last;
    if (_along >= total) {
      pos = route.last;
      moving = false;
      return true;
    }
    var i = 1;
    while (i < _len.length - 1 && _len[i] < _along) {
      i++;
    }
    final a = route[i - 1], b = route[i];
    final seg = _len[i] - _len[i - 1];
    final f = seg == 0 ? 1.0 : (_along - _len[i - 1]) / seg;
    pos = (a.$1 + (b.$1 - a.$1) * f, a.$2 + (b.$2 - a.$2) * f);
    if (seg > 0) dir = ((b.$1 - a.$1) / seg, (b.$2 - a.$2) / seg);
    moving = true;
    return false;
  }
}

/// 街の人や車を動かし、区画ごとに分けて描くための入れもの
class _Crowd extends ChangeNotifier {
  _Crowd(this.city, this.agents, this._rng);

  final WordCity city;
  final List<_Agent> agents;
  final Random _rng;

  /// いまの時間の、区画ごとの（もの, 位置, 向き）
  var byCell = <int, List<(_Agent, _P, _P)>>{};
  var time = 0.0;
  double? _last;

  static const _st = WordCity.stride;

  CityBuildingType? _type(int cell) => city.tiles[cell]?.type;
  _P _c(int cell) => ((cell % _st).toDouble(), (cell ~/ _st).toDouble());

  List<int> _near(int cell, bool Function(int) ok) {
    final c = cell % _st, r = cell ~/ _st;
    return [
      for (final (dc, dr) in [(0, -1), (1, 0), (0, 1), (-1, 0)])
        if (c + dc >= 0 &&
            r + dr >= 0 &&
            c + dc < city.size &&
            r + dr < city.size &&
            ok((r + dr) * _st + c + dc))
          (r + dr) * _st + c + dc,
    ];
  }

  bool _isRoad(int c) => _type(c) == CityBuildingType.road;
  bool _isWater(int c) => _type(c) == CityBuildingType.water;

  /// 道（川）を通る、いちばん近い道すじ（見つからなければ null）
  List<int>? _path(int from, int to, bool Function(int) ok) {
    if (from == to) return [from];
    final prev = <int, int>{from: -1};
    final q = [from];
    for (var h = 0; h < q.length; h++) {
      final x = q[h];
      for (final y in _near(x, ok)..shuffle(_rng)) {
        if (prev.containsKey(y)) continue;
        prev[y] = x;
        if (y == to) {
          final out = [to];
          var z = x;
          while (z != -1) {
            out.add(z);
            z = prev[z]!;
          }
          return out.reversed.toList();
        }
        q.add(y);
      }
    }
    return null;
  }

  /// 道の区画をたどる点。進む向きの右側（歩道・車線）へずらす。曲がり角は角を通る
  List<_P> _lane(List<int> cells, double side) {
    final out = <_P>[];
    for (var k = 0; k < cells.length; k++) {
      final p = _c(cells[k]);
      _P d(int a, int b) {
        final x = _c(cells[a]), y = _c(cells[b]);
        return (y.$1 - x.$1, y.$2 - x.$2);
      }

      final din = k > 0
          ? d(k - 1, k)
          : (cells.length > 1 ? d(0, 1) : (1.0, 0.0));
      final dout = k + 1 < cells.length ? d(k, k + 1) : din;
      var ox = -din.$2, oy = din.$1;
      if (din != dout) {
        ox += -dout.$2;
        oy += dout.$1;
      }
      out.add((p.$1 + ox * side, p.$2 + oy * side));
    }
    return out;
  }

  /// 建物の入り口（となりの道路の方へ少し出たところ）と、その道路
  (_P, int?) _door(int cell) {
    final roads = _near(cell, _isRoad);
    final c = _c(cell);
    if (roads.isEmpty) return ((c.$1 + 0.3, c.$2 + 0.3), null);
    final r = roads[cell % roads.length];
    final rc = _c(r);
    return ((c.$1 + (rc.$1 - c.$1) * 0.3, c.$2 + (rc.$2 - c.$2) * 0.3), r);
  }

  static bool _outdoor(CityBuildingType? t) => switch (t) {
    CityBuildingType.park ||
    CityBuildingType.plaza ||
    CityBuildingType.fountain ||
    CityBuildingType.statue ||
    CityBuildingType.flowers ||
    CityBuildingType.forest ||
    CityBuildingType.farm => true,
    _ => false,
  };

  /// 人が行く場所（家・道路・川いがい）
  late final List<int> _places = [
    for (final e in city.tiles.entries)
      if (city.inside(e.key) &&
          e.value.type != CityBuildingType.road &&
          e.value.type != CityBuildingType.water &&
          e.value.type != CityBuildingType.house &&
          e.value.type != CityBuildingType.apartment)
        e.key,
  ]..sort();

  /// 人に次の行き先を決める
  void _nextTrip(_Agent a) {
    final here = a.at;
    // 外の場所（公園など）に着いたら、しばらくうろうろする
    final candidates = [
      if (here != a.home) a.home,
      for (final p in _places)
        if (p != here) p,
    ];
    if (candidates.isEmpty) {
      a.inside = true;
      a.wait = 3 + _rng.nextDouble() * 6;
      return;
    }
    // 道でつながっている行き先を選ぶ（なければ、建物の前を少し歩いてもどる）
    final (d0, r0) = _door(here);
    for (var tries = 0; tries < 6; tries++) {
      final to = candidates[_rng.nextInt(candidates.length)];
      final (d1, r1) = _door(to);
      if (r0 == null || r1 == null) continue;
      final cells = _path(r0, r1, _isRoad);
      if (cells == null) continue;
      a.go([d0, ..._lane(cells, a.side * 0.26), d1]);
      a.at = to;
      a.inside = false;
      return;
    }
    // 道がない：入り口の前をひとまわりして、中へもどる
    final c = _c(here);
    a.go([
      d0,
      (c.$1 + 0.45, c.$2 + 0.1 + _rng.nextDouble() * 0.3),
      (c.$1 + 0.15 + _rng.nextDouble() * 0.3, c.$2 + 0.45),
      d0,
    ]);
    a.inside = false;
  }

  /// 公園などの中の、どこか1点
  _P _spot(int cell) {
    final c = _c(cell);
    return (
      c.$1 + (_rng.nextDouble() - 0.5) * 0.7,
      c.$2 + (_rng.nextDouble() - 0.5) * 0.7,
    );
  }

  void _walker(_Agent a, double dt) {
    if (a.wait > 0) {
      a.wait -= dt;
      a.moving = false;
      if (a.wait > 0) return;
      if (a.inside) {
        a.inside = false;
        _nextTrip(a);
        return;
      }
    }
    if (!a.step(dt) && a.route.length >= 2) return;
    // 道のりの終わり
    final t = _type(a.at);
    if (_outdoor(t)) {
      if (a.linger == 0 && a.route.length > 2) {
        a.linger = 2 + _rng.nextInt(4);
      }
      if (a.linger > 0) {
        a.linger--;
        a.go([a.pos, _spot(a.at)]);
        // 立ち止まってから歩きだす
        a.wait = 0.6 + _rng.nextDouble() * 2.2;
        return;
      }
      _nextTrip(a);
      return;
    }
    // 建物に入る
    a.inside = true;
    a.wait = 2.5 + _rng.nextDouble() * 6;
  }

  void _car(_Agent a, double dt) {
    if (!a.step(dt) && a.route.length >= 2) return;
    final roads = city.tiles.keys.where((c) => city.inside(c) && _isRoad(c));
    final net = [
      for (final c in roads)
        if (_path(a.at, c, _isRoad) != null && c != a.at) c,
    ];
    if (net.isEmpty) {
      a.inside = true;
      return;
    }
    final to = net[_rng.nextInt(net.length)];
    final cells = _path(a.at, to, _isRoad)!;
    a.go(_lane(cells, 0.1));
    a.at = to;
  }

  void _boat(_Agent a, double dt) {
    if (!a.step(dt) && a.route.length >= 2) return;
    final next = _near(a.at, _isWater);
    if (next.isEmpty) {
      // 池：池の中をゆっくり
      a.go([a.pos, _spot(a.at)]);
      return;
    }
    // 来た方へはなるべくもどらない
    final prev = a.route.length >= 2 ? a.route[a.route.length - 2] : null;
    final choices = [
      for (final n in next)
        if (prev == null || _c(n) != prev) n,
    ];
    final to = (choices.isEmpty
        ? next
        : choices)[_rng.nextInt((choices.isEmpty ? next : choices).length)];
    a.go([a.pos, _c(a.at), _c(to)]..removeAt(0));
    a.at = to;
  }

  void tick(double t) {
    final last = _last;
    final dt = last == null || t < last ? 0.0 : min(0.1, t - last);
    _last = t;
    time += dt;
    for (final a in agents) {
      switch (a.kind) {
        case _AgentKind.walker:
          _walker(a, dt);
        case _AgentKind.car:
          _car(a, dt);
        case _AgentKind.boat:
          _boat(a, dt);
      }
    }
    final m = <int, List<(_Agent, _P, _P)>>{};
    for (final a in agents) {
      if (a.inside) continue;
      final p = a.pos;
      final cell = p.$2.round() * _st + p.$1.round();
      (m[cell] ??= []).add((a, p, a.dir));
    }
    // 同じ区画の中では、奥（列+行が小さい）から
    for (final l in m.values) {
      l.sort((x, y) => (x.$2.$1 + x.$2.$2).compareTo(y.$2.$1 + y.$2.$2));
    }
    byCell = m;
    notifyListeners();
  }

  /// 時間を進めておく（開いたときに、もう街が動いているように）
  void warmUp(double seconds) {
    for (var k = 0; k < seconds * 10; k++) {
      tick(k / 10);
    }
    _last = null;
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
    final agents = <_Agent>[];
    final crowd = _Crowd(city, agents, rng);
    final cells = city.tiles.keys.where(city.inside).toList()..sort();
    final homes = [
      for (final c in cells)
        if (const {
          CityBuildingType.house,
          CityBuildingType.apartment,
          CityBuildingType.custom,
        }.contains(city.tiles[c]!.type))
          c,
    ];
    final buildings = [
      for (final c in cells)
        if (!city.tiles[c]!.type.decor) c,
    ];
    final from = homes.isNotEmpty ? homes : buildings;
    // 人（人口が多いほどふえる）。はじめはみんな建物の中で、少しずつ出てくる
    final people = from.isEmpty ? 0 : min(40, 3 + city.population ~/ 30);
    for (var k = 0; k < people; k++) {
      final home = from[rng.nextInt(from.length)];
      agents.add(
        _Agent(
            kind: _AgentKind.walker,
            speed: 0.38 + rng.nextDouble() * 0.14,
            side: rng.nextBool() ? 1 : -1,
            phase: rng.nextDouble() * 40,
            color: _shirts[rng.nextInt(_shirts.length)],
            color2: const [
              Color(0xFF2A2350),
              Color(0xFF5B3A1E),
              Color(0xFF3D5A80),
            ][rng.nextInt(3)],
            home: home,
          )
          ..inside = true
          ..wait = rng.nextDouble() * 8,
      );
    }
    // 車（つながった道路の数で）
    final linked = [
      for (final c in cells)
        if (city.tiles[c]!.type == CityBuildingType.road &&
            city.connections(c) != 0)
          c,
    ];
    final cars = linked.isEmpty ? 0 : min(14, 1 + linked.length ~/ 3);
    for (var k = 0; k < cars; k++) {
      final at = linked[rng.nextInt(linked.length)];
      agents.add(
        _Agent(
          kind: _AgentKind.car,
          speed: 0.8 + rng.nextDouble() * 0.4,
          side: 1,
          phase: rng.nextDouble() * 40,
          color: _cars[rng.nextInt(_cars.length)],
          home: at,
        )..pos = crowd._c(at),
      );
    }
    // 船（川・池）
    final water = [
      for (final c in cells)
        if (city.tiles[c]!.type == CityBuildingType.water) c,
    ];
    final boats = water.isEmpty ? 0 : min(6, 1 + water.length ~/ 4);
    for (var k = 0; k < boats; k++) {
      final at = water[rng.nextInt(water.length)];
      agents.add(
        _Agent(
          kind: _AgentKind.boat,
          speed: 0.25,
          side: 0,
          phase: rng.nextDouble() * 30,
          color: _cars[rng.nextInt(_cars.length)],
          home: at,
        )..pos = crowd._c(at),
      );
    }
    return crowd..warmUp(12);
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
    final step = a.moving ? sin(crowd.time * 9 + a.phase * 3) : 0.0;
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
      _crowd.dispose();
      _crowd = _Crowd.of(widget.city);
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
