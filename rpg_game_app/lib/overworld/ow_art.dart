import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show Rect, Offset, RRect, Radius;
import 'package:rpg_game/rpg_game.dart';

import '../field/field_game.dart' show tileSize;

const double _t = tileSize;

/// 0〜1 の決まった乱数（同じ場所ならいつも同じ値）
double _h(num x, num y, num s) {
  final v = sin(x * 12.9898 + y * 78.233 + s * 37.719) * 43758.5453;
  return v - v.floorToDouble();
}

double _smooth(double e0, double e1, double x) {
  final t = ((x - e0) / (e1 - e0)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// なめらかなノイズ（値ノイズ）
double _vn(double x, double y, int s) {
  final xi = x.floorToDouble(), yi = y.floorToDouble();
  final fx = x - xi, fy = y - yi;
  final u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy);
  final a = _h(xi, yi, s), b = _h(xi + 1, yi, s);
  final c = _h(xi, yi + 1, s), d = _h(xi + 1, yi + 1, s);
  return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v;
}

double _fbm(double x, double y, int s) =>
    _vn(x, y, s) * 0.5 +
    _vn(x * 2.03, y * 2.03, s + 1) * 0.3 +
    _vn(x * 4.11, y * 4.11, s + 2) * 0.2;

ui.Color _c(int rgb, [double a = 1]) =>
    ui.Color((rgb & 0xFFFFFF) | ((a * 255).round().clamp(0, 255) << 24));

ui.Color _mix(int a, int b, double t) => ui.Color.lerp(_c(a), _c(b), t)!;

/// 地面の種類ごとの色
class _Biome {
  const _Biome(this.dark, this.light, this.road, this.roadDark, this.kind);
  final int dark, light, road, roadDark;
  final _Ground kind;
}

enum _Ground { grass, forest, sand, rock, lawn }

_Biome _biomeOf(Terrain t) => switch (t) {
  Terrain.forest => const _Biome(
    0x2F5E2A,
    0x5E8F3A,
    0x9C7E58,
    0x7A5F40,
    _Ground.forest,
  ),
  Terrain.desert => const _Biome(
    0xCFA463,
    0xEDD29C,
    0xBF9558,
    0xA67C45,
    _Ground.sand,
  ),
  Terrain.cave => const _Biome(
    0x2A2F3C,
    0x4A5266,
    0x5E6478,
    0x464B5C,
    _Ground.rock,
  ),
  Terrain.crystal => const _Biome(
    0x3F4D63,
    0x6E7F99,
    0x8E95A8,
    0x6E7488,
    _Ground.rock,
  ),
  Terrain.hill => const _Biome(
    0x67893A,
    0xA9BE5C,
    0xC9AC7C,
    0xA88A5C,
    _Ground.grass,
  ),
  Terrain.flower => const _Biome(
    0x4F8F3A,
    0x95C95A,
    0xC9AC7C,
    0xA88A5C,
    _Ground.grass,
  ),
  Terrain.town || Terrain.workshop => const _Biome(
    0x5A9640,
    0x98C866,
    0x8F877A,
    0x7C7468,
    _Ground.lawn,
  ),
  _ => const _Biome(0x4E8A34, 0x8DBF4F, 0xC9AC7C, 0xA88A5C, _Ground.grass),
};

enum _ObjKind { tree, landmark, inn, gate, sign, cave }

class _Obj {
  _Obj(this.kind, this.col, this.row, {this.w = 1, this.h = 1, this.name});
  final _ObjKind kind;
  final int col, row, w, h;
  final String? name;
  int get baseRow => row + h - 1;
  Rect get bounds => Rect.fromLTWH(
    (col - 1) * _t,
    (row - 2) * _t,
    (w + 2) * _t,
    (h + 2.6) * _t,
  );
}

/// ツヅリ大陸の地図を、光と影のある絵で描く。
///
/// 地面（色のゆらぎ・道・砂浜・水）は小さな画像にしてなめらかに引きのばし、
/// 草・花・石畳・木・家などは図形で描く。地面の層と、主人公より手前に出る「物」の層に分ける。
class OverworldArt {
  OverworldArt(this.data) {
    _scan();
    _roads();
  }

  final OverworldMapData data;

  /// 1マスあたりの地面の画像の点の数
  static const per = 8;

  int get w => data.width;
  int get h => data.height;
  late final int fw = w * per, fh = h * per;

  ui.Image? ground;

  late final Float32List _waterT = Float32List(w * h);
  late final Float32List _treeT = Float32List(w * h);
  late final Float32List _pal = Float32List(w * h * 12);
  late final List<_Biome> _biomes = List.filled(
    w * h,
    _biomeOf(Terrain.meadow),
  );
  late final List<bool> _townT = List.filled(w * h, false);

  /// 点ごとの道・石畳・水の強さ（草などを置く場所を決める）
  late final Float32List roadA = Float32List(fw * fh);
  late final Float32List paveA = Float32List(fw * fh);
  late final Float32List waterA = Float32List(fw * fh);

  final List<_Obj> _objects = [];

  /// 水のマス（きらめきを出す）
  final List<(int, int)> waterCells = [];

  /// 道（マスの単位の折れ線）
  final List<List<Offset>> roads = [];
  final Map<int, List<(Offset, Offset)>> _segBuckets = {};

  bool get _isCrystal => data.area.terrain == Terrain.crystal;
  bool get _workshop => data.area.terrain == Terrain.workshop;

  String _tile(int x, int y) =>
      (x < 0 || y < 0 || x >= w || y >= h) ? 'T' : data.rows[y][x];

  void _scan() {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        final ch = data.rows[y][x];
        if (ch == '~' || ch == 'B') {
          _waterT[i] = 1;
          if (ch == '~') waterCells.add((x, y));
        }
        if (ch == 'T') {
          _treeT[i] = 1;
          _objects.add(_Obj(_ObjKind.tree, x, y));
        }
        if (ch == 'I') _objects.add(_Obj(_ObjKind.inn, x, y));
        if (ch == 'O') _objects.add(_Obj(_ObjKind.gate, x, y));
        if (ch == 'S') _objects.add(_Obj(_ObjKind.sign, x, y));
        if (ch == 'C') _objects.add(_Obj(_ObjKind.cave, x, y));
        final terrain = data.terrain[y][x];
        final town = terrain == Terrain.town || terrain == Terrain.workshop;
        // 砂漠や地底の町は、芝生ではなく、まわりと同じ地面にする
        final outer = data.terrain[0][0];
        final b = town && (outer == Terrain.desert || outer == Terrain.crystal)
            ? _biomeOf(outer)
            : _biomeOf(terrain);
        _biomes[i] = b;
        _townT[i] = terrain == Terrain.town || terrain == Terrain.workshop;
        var k = i * 12;
        for (final rgb in [b.dark, b.light, b.road, b.roadDark]) {
          _pal[k++] = ((rgb >> 16) & 0xFF).toDouble();
          _pal[k++] = ((rgb >> 8) & 0xFF).toDouble();
          _pal[k++] = (rgb & 0xFF).toDouble();
        }
      }
    }
    for (final l in data.landmarks) {
      _objects.add(
        _Obj(_ObjKind.landmark, l.col, l.row, w: l.w, h: l.h, name: l.kind),
      );
    }
    _objects.sort((a, b) {
      final r = a.baseRow.compareTo(b.baseRow);
      return r != 0 ? r : a.col.compareTo(b.col);
    });
  }

  bool _pass(int x, int y) {
    final c = _tile(x, y);
    return c == '.' || c == 'B' || c == 'N' || c == 'g';
  }

  /// 広場から出口・宿・門へ、くねった道をつなぐ
  void _roads() {
    if (data.area.kind == AreaKind.cave) return;
    (int, int)? start;
    final (cx, cy) = data.center;
    for (var r = 0; r < 8 && start == null; r++) {
      for (var dy = -r; dy <= r && start == null; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          if (_pass(cx + dx, cy + dy)) {
            start = (cx + dx, cy + dy);
            break;
          }
        }
      }
    }
    if (start == null) return;
    final goals = <((int, int), (int, int)?)>[];
    for (final e in data.exits) {
      final m = e.middle;
      final (gx, gy, ox, oy) = switch (e.side) {
        Side.north => (m, 0, m, -1),
        Side.south => (m, h - 1, m, h),
        Side.west => (0, m, -1, m),
        Side.east => (w - 1, m, w, m),
      };
      goals.add(((gx, gy), (ox, oy)));
    }
    for (final ch in ['I', 'O']) {
      if (data.find(ch) case (final x, final y)) {
        if (_pass(x, y + 1)) goals.add(((x, y + 1), (x, y)));
      }
    }
    // 町の外では、出口どうしを道でつなぐ（まん中から行き止まりの道が出ないように）
    var from = start;
    (int, int)? lead;
    if (!data.area.kind.isTown && goals.length > 1) {
      final (g0, b0) = goals.removeAt(0);
      from = g0;
      lead = b0;
    }
    final onRoad = List.filled(w * h, false);
    for (final (goal, beyond) in goals) {
      final path = _cheapest(from, goal, onRoad);
      if (path == null || path.length < 2) continue;
      for (final (x, y) in path) {
        onRoad[y * w + x] = true;
      }
      var pts = [
        if (lead case (final lx, final ly)) Offset(lx + 0.5, ly + 0.5),
        for (final (x, y) in path) Offset(x + 0.5, y + 0.5),
        if (beyond case (final bx, final by)) Offset(bx + 0.5, by + 0.5),
      ];
      // 角を丸める（チャイキン法）
      for (var k = 0; k < 3; k++) {
        final next = <Offset>[pts.first];
        for (var i = 0; i < pts.length - 1; i++) {
          final a = pts[i], b = pts[i + 1];
          next
            ..add(Offset.lerp(a, b, 0.25)!)
            ..add(Offset.lerp(a, b, 0.75)!);
        }
        next.add(pts.last);
        pts = next;
      }
      roads.add(pts);
      for (var i = 0; i < pts.length - 1; i++) {
        final a = pts[i], b = pts[i + 1];
        final x0 = (min(a.dx, b.dx) - 1).floor(),
            x1 = (max(a.dx, b.dx) + 1).floor();
        final y0 = (min(a.dy, b.dy) - 1).floor(),
            y1 = (max(a.dy, b.dy) + 1).floor();
        for (var y = y0; y <= y1; y++) {
          for (var x = x0; x <= x1; x++) {
            (_segBuckets[y * 4096 + x] ??= []).add((a, b));
          }
        }
      }
    }
  }

  List<(int, int)>? _cheapest(
    (int, int) from,
    (int, int) to,
    List<bool> onRoad,
  ) {
    final n = w * h;
    final dist = List.filled(n, double.infinity);
    final prev = List.filled(n, -1);
    final done = List.filled(n, false);
    final open = <int>{};
    final s = from.$2 * w + from.$1, g = to.$2 * w + to.$1;
    dist[s] = 0;
    open.add(s);
    while (open.isNotEmpty) {
      var best = -1;
      var bd = double.infinity;
      for (final i in open) {
        if (dist[i] < bd) {
          bd = dist[i];
          best = i;
        }
      }
      open.remove(best);
      if (best == g) break;
      done[best] = true;
      final bx = best % w, by = best ~/ w;
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final x = bx + dx, y = by + dy;
        if (!_pass(x, y)) continue;
        final j = y * w + x;
        if (done[j]) continue;
        // 木や水のすぐ横はさけ、すでにある道には合流しやすくする
        var near = 0;
        for (final (ex, ey) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final c = _tile(x + ex, y + ey);
          if (c == 'T' || c == '~' || c == 'L') near++;
        }
        final cost = onRoad[j]
            ? 0.35
            : 1 + _vn(x * 0.35, y * 0.35, 91) * 1.6 + near * 0.9;
        final nd = bd + cost;
        if (nd < dist[j]) {
          dist[j] = nd;
          prev[j] = best;
          open.add(j);
        }
      }
    }
    if (prev[g] < 0 && g != s) return null;
    final out = <(int, int)>[];
    for (var i = g; i >= 0; i = prev[i]) {
      out.add((i % w, i ~/ w));
      if (i == s) break;
    }
    return out.reversed.toList();
  }

  double _roadDist(double x, double y) {
    final b = _segBuckets[y.floor() * 4096 + x.floor()];
    if (b == null) return 9;
    var best = 9.0;
    for (final (a, c) in b) {
      final dx = c.dx - a.dx, dy = c.dy - a.dy;
      final l2 = dx * dx + dy * dy;
      var t = l2 == 0 ? 0.0 : ((x - a.dx) * dx + (y - a.dy) * dy) / l2;
      t = t.clamp(0.0, 1.0);
      final px = a.dx + dx * t - x, py = a.dy + dy * t - y;
      final d = sqrt(px * px + py * py);
      if (d < best) best = d;
    }
    return best;
  }

  /// マスの中心を格子点として、なめらかに補間する（x, y はマスの単位）
  double _bil(Float32List a, double x, double y) {
    final x0 = x.floor(), y0 = y.floor();
    var fx = x - x0, fy = y - y0;
    // なめらかな重み（ひし形にならず、丸い形になる）
    fx = fx * fx * (3 - 2 * fx);
    fy = fy * fy * (3 - 2 * fy);
    double v(int xx, int yy) => a[yy.clamp(0, h - 1) * w + xx.clamp(0, w - 1)];
    final top = v(x0, y0) + (v(x0 + 1, y0) - v(x0, y0)) * fx;
    final bot = v(x0, y0 + 1) + (v(x0 + 1, y0 + 1) - v(x0, y0 + 1)) * fx;
    return top + (bot - top) * fy;
  }

  double _palAt(int k, double x, double y) {
    final x0 = x.floor(), y0 = y.floor();
    final fx = x - x0, fy = y - y0;
    double v(int xx, int yy) =>
        _pal[(yy.clamp(0, h - 1) * w + xx.clamp(0, w - 1)) * 12 + k];
    final top = v(x0, y0) + (v(x0 + 1, y0) - v(x0, y0)) * fx;
    final bot = v(x0, y0 + 1) + (v(x0 + 1, y0 + 1) - v(x0, y0 + 1)) * fx;
    return top + (bot - top) * fy;
  }

  bool _isTown(double x, double y) {
    final xi = x.floor().clamp(0, w - 1), yi = y.floor().clamp(0, h - 1);
    return _townT[yi * w + xi];
  }

  /// 地面の画像を作る（場所に入るときに1度だけ）
  Future<void> prepare() async {
    final px = Uint8List(fw * fh * 4);
    final (ccx, ccy) = data.center;
    final plazaR = _workshop ? 5.6 : 4.3;
    final waterDeep = _isCrystal ? 0x1C5C82 : 0x2B6F9E;
    final waterShallow = _isCrystal ? 0x56E0D8 : 0x6CC4D6;
    final sand = switch (data.area.terrain) {
      Terrain.desert => 0xF0DDB0,
      Terrain.crystal => 0x9AA7BA,
      _ => 0xE8D5A4,
    };
    for (var sy = 0; sy < fh; sy++) {
      for (var sx = 0; sx < fw; sx++) {
        final wx = (sx + 0.5) / per, wy = (sy + 0.5) / per;
        final n1 = _fbm(wx * 0.22, wy * 0.22, 11);
        final n2 = _vn(wx * 1.7, wy * 1.7, 23);
        final n3 = _h(sx, sy, 5);
        final t = (n1 * 0.78 + n2 * 0.22 + (n3 - 0.5) * 0.07).clamp(0.0, 1.0);
        final bx = wx - 0.5, by = wy - 0.5;
        var r = _palAt(0, bx, by) + (_palAt(3, bx, by) - _palAt(0, bx, by)) * t;
        var g = _palAt(1, bx, by) + (_palAt(4, bx, by) - _palAt(1, bx, by)) * t;
        var b = _palAt(2, bx, by) + (_palAt(5, bx, by) - _palAt(2, bx, by)) * t;
        // 木のまわりは少し暗く（木かげ・足もと）
        final ao = _bil(_treeT, bx, by);
        final dark = 1 - 0.2 * ao;
        r *= dark;
        g *= dark;
        b *= dark;
        // 道（町の中は石畳）
        final d = _roadDist(wx, wy) + (n2 - 0.5) * 0.2;
        final town = _isTown(wx, wy);
        var road = 1 - _smooth(0.38, 0.58, d);
        var pave = 0.0;
        if (town) {
          final pd =
              sqrt(pow(wx - ccx, 2) + pow(wy - ccy, 2)) + (n2 - 0.5) * 0.4;
          pave = max(
            1 - _smooth(0.5, 0.75, d),
            1 - _smooth(plazaR - 0.3, plazaR, pd),
          );
          road = 0;
        }
        if (road > 0) {
          final rt = (n2 * 0.6 + n3 * 0.4);
          final rr =
              _palAt(9, bx, by) + (_palAt(6, bx, by) - _palAt(9, bx, by)) * rt;
          final rg =
              _palAt(10, bx, by) +
              (_palAt(7, bx, by) - _palAt(10, bx, by)) * rt;
          final rb =
              _palAt(11, bx, by) +
              (_palAt(8, bx, by) - _palAt(11, bx, by)) * rt;
          // 道のふちは少し踏みかためられて暗い
          final edge = road < 0.6 ? 0.9 : 1.0;
          r = r + (rr * edge - r) * road;
          g = g + (rg * edge - g) * road;
          b = b + (rb * edge - b) * road;
        }
        if (pave > 0) {
          final m = _workshop ? 0x7C8088 : 0x8A8174;
          final f = 0.92 + n3 * 0.1;
          r = r + (((m >> 16) & 0xFF) * f - r) * pave;
          g = g + (((m >> 8) & 0xFF) * f - g) * pave;
          b = b + ((m & 0xFF) * f - b) * pave;
        }
        // 水辺：砂浜・水・波打ちぎわ
        final qx = bx + (_fbm(wx * 0.4, wy * 0.4, 7) - 0.5) * 0.75;
        final qy = by + (_fbm(wx * 0.4, wy * 0.4, 8) - 0.5) * 0.75;
        final m = _bil(_waterT, qx, qy);
        if (m > 0.2) {
          final s = _smooth(0.22, 0.42, m);
          r += (((sand >> 16) & 0xFF) * (0.95 + n3 * 0.08) - r) * s;
          g += (((sand >> 8) & 0xFF) * (0.95 + n3 * 0.08) - g) * s;
          b += ((sand & 0xFF) * (0.95 + n3 * 0.08) - b) * s;
          final wv = _smooth(0.47, 0.52, m);
          if (wv > 0) {
            final depth = (_smooth(0.52, 1.0, m) * (0.92 + n2 * 0.1)).clamp(
              0.0,
              1.0,
            );
            final wr =
                ((waterShallow >> 16) & 0xFF) +
                ((((waterDeep >> 16) & 0xFF) - ((waterShallow >> 16) & 0xFF)) *
                    depth);
            final wg =
                ((waterShallow >> 8) & 0xFF) +
                ((((waterDeep >> 8) & 0xFF) - ((waterShallow >> 8) & 0xFF)) *
                    depth);
            final wb =
                (waterShallow & 0xFF) +
                (((waterDeep & 0xFF) - (waterShallow & 0xFF)) * depth);
            r += (wr - r) * wv;
            g += (wg - g) * wv;
            b += (wb - b) * wv;
            // 波打ちぎわの白い泡
            final foam = (1 - (m - 0.535).abs() / 0.03).clamp(0.0, 1.0) * 0.55;
            r += (236 - r) * foam;
            g += (247 - g) * foam;
            b += (244 - b) * foam;
          }
        }
        final i = (sy * fw + sx) * 4;
        px[i] = r.round().clamp(0, 255);
        px[i + 1] = g.round().clamp(0, 255);
        px[i + 2] = b.round().clamp(0, 255);
        px[i + 3] = 255;
        final j = sy * fw + sx;
        roadA[j] = road;
        paveA[j] = pave;
        waterA[j] = m;
      }
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      px,
      fw,
      fh,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    ground = await done.future;
  }

  double _sampleOf(Float32List a, double wx, double wy) {
    final sx = (wx * per).floor().clamp(0, fw - 1);
    final sy = (wy * per).floor().clamp(0, fh - 1);
    return a[sy * fw + sx];
  }

  void dispose() {
    ground?.dispose();
    ground = null;
  }

  // ---------------------------------------------------------------- 地面の層

  void paintGround(ui.Canvas c, Rect? area) {
    final full = Rect.fromLTWH(0, 0, w * _t, h * _t);
    final view = area ?? full;
    final img = ground;
    if (img != null) {
      c.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, fw.toDouble(), fh.toDouble()),
        full,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
    } else {
      c.drawRect(view, ui.Paint()..color = _c(0x6FA046));
    }
    final x0 = max(0, (view.left / _t).floor() - 1);
    final x1 = min(w - 1, (view.right / _t).ceil());
    final y0 = max(0, (view.top / _t).floor() - 1);
    final y1 = min(h - 1, (view.bottom / _t).ceil());
    _details(c, x0, x1, y0, y1);
    _bridges(c, x0, x1, y0, y1);
    _ledges(c, x0, x1, y0, y1);
    final near = view.inflate(_t * 3);
    for (final o in _objects) {
      if (o.bounds.overlaps(near)) _shadowOf(c, o);
    }
  }

  void _details(ui.Canvas c, int x0, int x1, int y0, int y1) {
    final blades = <int, ui.Path>{};
    final flowers = <(Offset, int)>[];
    final pebbles = <(Offset, double, int)>[];
    final misc = <void Function()>[];
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final ch = data.rows[y][x];
        if (ch == 'T') continue;
        // 石畳（噴水などの足もとにも敷く）
        if (_townT[y * w + x]) _stones(c, x, y);
        if (ch == 'L') continue;
        final b = _biomes[y * w + x];
        final s = y * 977 + x * 131;
        if (ch == 'g') {
          misc.add(() => _tallGrass(c, x, y, b));
          continue;
        }
        if (ch == 'J') continue;
        if (ch == 'P') {
          misc.add(() => _plate(c, x, y));
          continue;
        }
        // 道の小石
        for (var k = 0; k < 3; k++) {
          final px = x + _h(s, k, 3), py = y + _h(s, k, 4);
          if (_sampleOf(roadA, px, py) > 0.7 && _h(s, k, 5) < 0.6) {
            pebbles.add((
              Offset(px * _t, py * _t),
              0.9 + _h(s, k, 6) * 1.3,
              0x8C7A62,
            ));
          }
        }
        switch (b.kind) {
          case _Ground.grass || _Ground.forest || _Ground.lawn:
            final n = b.kind == _Ground.forest
                ? 7
                : (b.kind == _Ground.lawn ? 6 : 10);
            for (var k = 0; k < n; k++) {
              final px = x + _h(s, k, 11), py = y + _h(s, k, 12);
              if (_sampleOf(roadA, px, py) > 0.25) continue;
              if (_sampleOf(paveA, px, py) > 0.3) continue;
              if (_sampleOf(waterA, px, py) > 0.3) continue;
              final shade = (_h(s, k, 13) * 3).floor();
              final col = switch (shade) {
                0 => _mixInt(b.dark, 0x000000, 0.18),
                1 => _mixInt(b.dark, b.light, 0.45),
                _ => _mixInt(b.light, 0xFFFFE0, 0.18),
              };
              final hgt = 3.2 + _h(s, k, 14) * 3.6;
              final lean = (_h(s, k, 15) - 0.5) * 4;
              final rx = px * _t, ry = py * _t;
              (blades[col] ??= ui.Path())
                ..moveTo(rx, ry)
                ..quadraticBezierTo(
                  rx + lean * 0.2,
                  ry - hgt * 0.6,
                  rx + lean,
                  ry - hgt,
                )
                ..moveTo(rx + 1.6, ry)
                ..quadraticBezierTo(
                  rx + 1.6 + lean * 0.1,
                  ry - hgt * 0.4,
                  rx + 1.6 + lean * 0.6,
                  ry - hgt * 0.7,
                );
            }
            final chance = switch (data.terrain[y][x]) {
              Terrain.flower => 0.42,
              Terrain.town || Terrain.workshop => 0.08,
              Terrain.forest => 0.0,
              _ => 0.09,
            };
            if (_h(s, 0, 21) < chance &&
                _sampleOf(roadA, x + 0.5, y + 0.5) < 0.2 &&
                _sampleOf(paveA, x + 0.5, y + 0.5) < 0.2 &&
                _sampleOf(waterA, x + 0.5, y + 0.5) < 0.2) {
              final col = const [
                0xFFFFFF,
                0xFFE066,
                0xFF9EC4,
                0xB79CFF,
                0xFF7A7A,
              ][(_h(s, 0, 22) * 5).floor()];
              final count = 2 + (_h(s, 0, 23) * 4).floor();
              for (var k = 0; k < count; k++) {
                flowers.add((
                  Offset(
                    (x + 0.15 + _h(s, k, 24) * 0.7) * _t,
                    (y + 0.15 + _h(s, k, 25) * 0.7) * _t,
                  ),
                  col,
                ));
              }
            }
            if (b.kind == _Ground.forest && _h(s, 0, 31) < 0.3) {
              for (var k = 0; k < 3; k++) {
                final o = Offset(
                  (x + _h(s, k, 32)) * _t,
                  (y + _h(s, k, 33)) * _t,
                );
                final col = [0xC9782E, 0xA35A26, 0xD9A441][k];
                misc.add(() => _leaf(c, o, _h(s, k, 34) * pi, col));
              }
            }
            if (b.kind == _Ground.forest && _h(s, 0, 35) < 0.04) {
              misc.add(
                () => _mushroom(c, Offset((x + 0.5) * _t, (y + 0.7) * _t)),
              );
            }
          case _Ground.sand:
            if (_h(s, 0, 41) < 0.35) {
              final o = Offset(
                (x + _h(s, 0, 42)) * _t,
                (y + _h(s, 0, 43)) * _t,
              );
              misc.add(() => _ripple(c, o, 10 + _h(s, 0, 44) * 10));
            }
            if (_h(s, 0, 45) < 0.45) {
              pebbles.add((
                Offset((x + _h(s, 0, 46)) * _t, (y + _h(s, 0, 47)) * _t),
                1.2 + _h(s, 0, 48) * 1.8,
                0xA9844F,
              ));
            }
            if (_h(s, 0, 49) < 0.05) {
              misc.add(() => _shrub(c, Offset((x + 0.5) * _t, (y + 0.6) * _t)));
            }
          case _Ground.rock:
            if (_h(s, 0, 51) < 0.35) {
              pebbles.add((
                Offset((x + _h(s, 0, 52)) * _t, (y + _h(s, 0, 53)) * _t),
                1.5 + _h(s, 0, 54) * 2.5,
                0x4A566A,
              ));
            }
            if (_h(s, 0, 55) < 0.16) {
              final o = Offset(
                (x + _h(s, 0, 56)) * _t,
                (y + _h(s, 0, 57)) * _t,
              );
              misc.add(() => _fleck(c, o));
            }
        }
        if (ch == '~' && _h(s, 0, 61) < 0.6) {
          final o = Offset((x + _h(s, 0, 62)) * _t, (y + _h(s, 0, 63)) * _t);
          c.drawLine(
            o,
            o.translate(6 + _h(s, 0, 64) * 6, 0),
            ui.Paint()
              ..color = _c(0xFFFFFF, 0.16)
              ..strokeWidth = 1.2
              ..strokeCap = ui.StrokeCap.round,
          );
        }
      }
    }
    for (final (o, r, col) in pebbles) {
      c.drawOval(
        Rect.fromCenter(
          center: o.translate(0.5, 0.8),
          width: r * 2.2,
          height: r * 1.4,
        ),
        ui.Paint()..color = _c(0x000000, 0.18),
      );
      c.drawOval(
        Rect.fromCenter(center: o, width: r * 2.2, height: r * 1.5),
        ui.Paint()..color = _c(col),
      );
      c.drawCircle(
        o.translate(-r * 0.35, -r * 0.3),
        r * 0.4,
        ui.Paint()..color = _c(0xFFFFFF, 0.35),
      );
    }
    final stroke = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..strokeCap = ui.StrokeCap.round;
    for (final e in blades.entries) {
      c.drawPath(e.value, stroke..color = _c(e.key));
    }
    for (final f in misc) {
      f();
    }
    for (final (o, col) in flowers) {
      _flower(c, o, col);
    }
  }

  int _mixInt(int a, int b, double t) => _mix(a, b, t).toARGB32() & 0xFFFFFF;

  void _stones(ui.Canvas c, int x, int y) {
    const sh = 8.0, sw = 12.0;
    final light = _workshop ? 0xC9CDD3 : 0xD9CFBE;
    final dark = _workshop ? 0xA2A8B1 : 0xB7AA95;
    final top = y * _t, left = x * _t;
    for (var row = 0; row < 4; row++) {
      final yy = top + row * sh;
      final gy = (yy / sh).round();
      final off = gy.isOdd ? sw / 2 : 0.0;
      for (var xx = left - off; xx < left + _t; xx += sw) {
        final r = Rect.fromLTWH(
          max(xx, left),
          yy,
          min(xx + sw, left + _t) - max(xx, left),
          sh,
        );
        if (r.width < 1) continue;
        final cxp = (xx + sw / 2) / _t, cyp = (yy + sh / 2) / _t;
        // ふちの石はうすく小さくして、石畳の輪郭をなめらかにする
        final a = _smooth(0.42, 0.72, _sampleOf(paveA, cxp, cyp));
        if (a <= 0.02) continue;
        final k = _h((xx / sw).round(), gy, 71);
        final stone = r.deflate(0.7 + (1 - a) * 2.2);
        c.drawRRect(
          RRect.fromRectAndRadius(
            stone.translate(0, 0.8),
            const Radius.circular(1.6),
          ),
          ui.Paint()..color = _c(0x000000, 0.16 * a),
        );
        c.drawRRect(
          RRect.fromRectAndRadius(stone, const Radius.circular(1.6)),
          ui.Paint()..color = _mix(dark, light, k).withValues(alpha: a),
        );
        c.drawLine(
          stone.topLeft.translate(1.4, 0.7),
          stone.topRight.translate(-1.4, 0.7),
          ui.Paint()
            ..color = _c(0xFFFFFF, 0.25)
            ..strokeWidth = 0.8,
        );
      }
    }
  }

  void _flower(ui.Canvas c, Offset o, int col) {
    c.drawCircle(
      o.translate(0.6, 1),
      2.6,
      ui.Paint()..color = _c(0x000000, 0.14),
    );
    final petal = ui.Paint()..color = _c(col);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * pi / 5;
      c.drawCircle(o.translate(cos(a) * 1.6, sin(a) * 1.6), 1.3, petal);
    }
    c.drawCircle(
      o,
      0.9,
      ui.Paint()..color = _c(col == 0xFFE066 ? 0xE08A1E : 0xFFD54A),
    );
  }

  void _leaf(ui.Canvas c, Offset o, double a, int col) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(a);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 4.4, height: 2.2),
      ui.Paint()..color = _c(col, 0.85),
    );
    c.restore();
  }

  void _mushroom(ui.Canvas c, Offset o) {
    c.drawOval(
      Rect.fromCenter(center: o.translate(1, 1), width: 8, height: 3),
      ui.Paint()..color = _c(0x000000, 0.2),
    );
    c.drawRect(
      Rect.fromCenter(center: o.translate(0, -2), width: 2.2, height: 4),
      ui.Paint()..color = _c(0xF3EAD8),
    );
    final cap = Rect.fromCenter(
      center: o.translate(0, -4.5),
      width: 7,
      height: 5,
    );
    c.drawArc(
      cap,
      pi,
      pi,
      true,
      ui.Paint()
        ..shader = ui.Gradient.radial(cap.center.translate(-1, -2), 5, [
          _c(0xF0584A),
          _c(0xA82A22),
        ]),
    );
    c.drawCircle(
      o.translate(-1.3, -5.2),
      0.7,
      ui.Paint()..color = _c(0xFFFFFF),
    );
    c.drawCircle(o.translate(1.2, -4.6), 0.6, ui.Paint()..color = _c(0xFFFFFF));
  }

  void _ripple(ui.Canvas c, Offset o, double len) {
    final p = ui.Path()
      ..moveTo(o.dx - len / 2, o.dy)
      ..quadraticBezierTo(o.dx, o.dy - 3, o.dx + len / 2, o.dy);
    c.drawPath(
      p.shift(const Offset(0, 1)),
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _c(0xB98B4E, 0.35),
    );
    c.drawPath(
      p,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _c(0xFFF4D6, 0.7),
    );
  }

  void _shrub(ui.Canvas c, Offset o) {
    final p = ui.Paint()
      ..color = _c(0x7A5A34)
      ..strokeWidth = 1
      ..strokeCap = ui.StrokeCap.round;
    for (var i = 0; i < 7; i++) {
      final a = -pi / 2 + (i - 3) * 0.32;
      c.drawLine(o, o.translate(cos(a) * 6, sin(a) * 6), p);
    }
  }

  void _fleck(ui.Canvas c, Offset o) {
    c.drawCircle(o, 5, ui.Paint()..color = _c(0x7FF6FF, 0.18));
    final p = ui.Path()
      ..moveTo(o.dx, o.dy - 3)
      ..lineTo(o.dx + 1.6, o.dy)
      ..lineTo(o.dx, o.dy + 3)
      ..lineTo(o.dx - 1.6, o.dy)
      ..close();
    c.drawPath(p, ui.Paint()..color = _c(0xB8FBFF));
  }

  void _bridges(ui.Canvas c, int x0, int x1, int y0, int y1) {
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        if (data.rows[y][x] != 'B') continue;
        // 上下に歩けるなら縦の橋（板は横向き）
        final vertical = _pass(x, y - 1) || _pass(x, y + 1);
        final r = Rect.fromLTWH(x * _t, y * _t, _t, _t);
        final deck = vertical
            ? Rect.fromLTRB(r.left + 4, r.top - 3, r.right - 4, r.bottom + 3)
            : Rect.fromLTRB(r.left - 3, r.top + 5, r.right + 3, r.bottom - 5);
        c.drawRect(
          deck.translate(3, 4),
          ui.Paint()..color = _c(0x0A2A3A, 0.35),
        );
        c.drawRect(deck, ui.Paint()..color = _c(0x8B5E3C));
        final plank = ui.Paint()
          ..color = _c(0x5E3B22, 0.6)
          ..strokeWidth = 0.9;
        if (vertical) {
          for (var yy = deck.top + 4; yy < deck.bottom; yy += 4.5) {
            c.drawLine(Offset(deck.left, yy), Offset(deck.right, yy), plank);
          }
          for (final xx in [deck.left + 1, deck.right - 1]) {
            c.drawLine(
              Offset(xx, deck.top),
              Offset(xx, deck.bottom),
              ui.Paint()
                ..color = _c(0x4A2E1A)
                ..strokeWidth = 2,
            );
          }
        } else {
          for (var xx = deck.left + 4; xx < deck.right; xx += 4.5) {
            c.drawLine(Offset(xx, deck.top), Offset(xx, deck.bottom), plank);
          }
          for (final yy in [deck.top + 1, deck.bottom - 1]) {
            c.drawLine(
              Offset(deck.left, yy),
              Offset(deck.right, yy),
              ui.Paint()
                ..color = _c(0x4A2E1A)
                ..strokeWidth = 2,
            );
          }
        }
        c.drawRect(
          Rect.fromLTWH(deck.left, deck.top, deck.width, 1.2),
          ui.Paint()..color = _c(0xFFFFFF, 0.2),
        );
      }
    }
  }

  /// 洞くつの岩のかべ（すきまなくつながる）
  void _caveWall(ui.Canvas c, int x, int y) {
    final r = Rect.fromLTWH(x * _t - 1, y * _t - 10, _t + 2, _t + 10);
    c.drawRect(
      r,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          [_c(0x5A6072), _c(0x3A3F4E), _c(0x262A36)],
          [0, 0.55, 1],
        ),
    );
    // 下が地面なら、かべの正面（明るい岩肌）を見せる
    if (_tile(x, y + 1) != 'T') {
      final face = Rect.fromLTWH(x * _t, y * _t + _t * 0.45, _t, _t * 0.55);
      c.drawRect(
        face,
        ui.Paint()
          ..shader = ui.Gradient.linear(face.topCenter, face.bottomCenter, [
            _c(0x7A8296),
            _c(0x4E5466),
          ]),
      );
      c.drawLine(
        face.topLeft,
        face.topRight,
        ui.Paint()
          ..color = _c(0xB8C0D0, 0.5)
          ..strokeWidth = 1.2,
      );
    }
    final s = x * 31.0 + y * 17;
    if (_h(s, 1, 1) < 0.18) {
      _crystal(c, (x + 0.5) * _t, y * _t + _t * 0.5, 0.45, s);
    }
  }

  /// 洞くつの入口：岩山にあいた暗い穴
  void _caveMouth(ui.Canvas c, double cx, double base) {
    final hill = ui.Path()
      ..moveTo(cx - 26, base)
      ..quadraticBezierTo(cx - 24, base - 34, cx, base - 40)
      ..quadraticBezierTo(cx + 24, base - 34, cx + 26, base)
      ..close();
    c.drawPath(
      hill,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - 26, base - 40),
          Offset(cx + 26, base),
          [_c(0x9A9286), _c(0x6A645A), _c(0x3E3A34)],
          [0, 0.5, 1],
        ),
    );
    final hole = ui.Path()
      ..moveTo(cx - 12, base)
      ..lineTo(cx - 12, base - 14)
      ..quadraticBezierTo(cx, base - 28, cx + 12, base - 14)
      ..lineTo(cx + 12, base)
      ..close();
    c.drawPath(
      hole,
      ui.Paint()
        ..shader = ui.Gradient.radial(Offset(cx, base - 4), 22, [
          _c(0x000000),
          _c(0x1A1612),
        ]),
    );
    c.drawLine(
      Offset(cx - 18, base - 26),
      Offset(cx - 8, base - 33),
      ui.Paint()
        ..color = _c(0xFFFFFF, 0.25)
        ..strokeWidth = 1.2,
    );
  }

  /// 床のスイッチ（岩をのせると扉が開く）
  void _plate(ui.Canvas c, int x, int y) {
    final r = Rect.fromLTWH(x * _t + 4, y * _t + 6, _t - 8, _t - 12);
    c.drawOval(r.translate(0, 2), ui.Paint()..color = _c(0x000000, 0.35));
    c.drawOval(
      r,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          r.center.translate(-3, -3),
          r.width * 0.7,
          [_c(0xB8C4D8), _c(0x6A7890)],
        ),
    );
    c.drawOval(
      r.deflate(5),
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _c(0x7FF6FF, 0.8),
    );
  }

  /// 草むら：背の高い草のかたまり
  void _tallGrass(ui.Canvas c, int x, int y, _Biome b) {
    final dry = b.kind == _Ground.sand;
    final cool = b.kind == _Ground.rock;
    final dark = dry ? 0x8A7A3A : (cool ? 0x2E5A6A : 0x2C5A22);
    final mid = dry ? 0xB8A050 : (cool ? 0x4A8A9A : 0x4C8A30);
    final light = dry ? 0xE0CC7A : (cool ? 0x8AD0D8 : 0x8CC456);
    final s = y * 389 + x * 71;
    // 下の暗いかげ
    c.drawOval(
      Rect.fromLTWH(x * _t, y * _t, _t, _t).inflate(5),
      ui.Paint()
        ..color = _c(dark, 0.22)
        ..maskFilter = _blur,
    );
    final paths = [ui.Path(), ui.Path(), ui.Path()];
    for (var k = 0; k < 14; k++) {
      final rx = (x + _h(s, k, 1)) * _t;
      final ry = (y + 0.35 + _h(s, k, 2) * 0.65) * _t;
      final hgt = 9 + _h(s, k, 3) * 8;
      final lean = (_h(s, k, 4) - 0.5) * 6;
      final p = paths[(_h(s, k, 5) * 3).floor()];
      for (final off in const [-2.0, 0.0, 2.0]) {
        p
          ..moveTo(rx + off, ry)
          ..quadraticBezierTo(
            rx + off + lean * 0.3,
            ry - hgt * 0.6,
            rx + off * 1.6 + lean,
            ry - hgt + off.abs(),
          );
      }
    }
    final st = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = ui.StrokeCap.round;
    for (final (i, col) in [dark, mid, light].indexed) {
      c.drawPath(paths[i], st..color = _c(col));
    }
  }

  /// 段差：北から南へ飛びおりられるがけ
  void _ledges(ui.Canvas c, int x0, int x1, int y0, int y1) {
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        if (data.rows[y][x] != 'J') continue;
        final b = _biomes[y * w + x];
        final (top, face) = switch (b.kind) {
          _Ground.sand => (0xD9B06A, 0x9C7444),
          _Ground.rock => (0x6E7A90, 0x3A4252),
          _ => (0x8A6A44, 0x5A4230),
        };
        final left = x * _t, lip = y * _t + _t * 0.5;
        final leftOpen = x == 0 || data.rows[y][x - 1] != 'J';
        final rightOpen = x == w - 1 || data.rows[y][x + 1] != 'J';
        final faceRect = Rect.fromLTRB(
          left + (leftOpen ? 3 : 0),
          lip,
          left + _t - (rightOpen ? 3 : 0),
          lip + _t * 0.34,
        );
        // がけの影
        c.drawRect(
          Rect.fromLTWH(faceRect.left, faceRect.bottom, faceRect.width, 6),
          ui.Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, faceRect.bottom),
              Offset(0, faceRect.bottom + 6),
              [_c(0x000000, 0.28), _c(0x000000, 0)],
            ),
        );
        c.drawRRect(
          RRect.fromRectAndRadius(faceRect, const Radius.circular(3)),
          ui.Paint()
            ..shader = ui.Gradient.linear(
              faceRect.topCenter,
              faceRect.bottomCenter,
              [_c(top), _c(face)],
            ),
        );
        // 地層の線
        for (final f in const [0.4, 0.72]) {
          final yy = faceRect.top + faceRect.height * f;
          c.drawLine(
            Offset(faceRect.left + 2, yy),
            Offset(faceRect.right - 2, yy),
            ui.Paint()
              ..color = _c(face, 0.7)
              ..strokeWidth = 0.8,
          );
        }
        // 上のふち（草のへり）
        final rim = ui.Path()..moveTo(faceRect.left, lip + 1);
        for (var k = 0; k <= 6; k++) {
          final xx = faceRect.left + faceRect.width * k / 6;
          rim.lineTo(xx, lip + (k.isEven ? -1.5 : 2));
        }
        c.drawPath(
          rim,
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..strokeCap = ui.StrokeCap.round
            ..color = _c(_mixInt(b.dark, 0x000000, 0.1)),
        );
      }
    }
  }

  // ---------------------------------------------------------------- 影

  static final _blur = ui.MaskFilter.blur(ui.BlurStyle.normal, 3);

  void _softShadow(ui.Canvas c, Rect r, [double a = 0.34]) {
    c.drawOval(
      r,
      ui.Paint()
        ..color = _c(0x10200C, a)
        ..maskFilter = _blur,
    );
  }

  void _shadowOf(ui.Canvas c, _Obj o) {
    final cx = (o.col + o.w / 2) * _t;
    final base = (o.row + o.h) * _t;
    switch (o.kind) {
      case _ObjKind.tree:
        final b = _biomes[o.row * w + o.col];
        final s = b.kind == _Ground.sand || b.kind == _Ground.rock ? 0.75 : 1.0;
        _softShadow(
          c,
          Rect.fromCenter(
            center: Offset(cx + 7 * s, base - 5),
            width: 36 * s,
            height: 15 * s,
          ),
        );
      case _ObjKind.inn:
        _softShadow(
          c,
          Rect.fromCenter(
            center: Offset(cx + 8, base - 2),
            width: 80,
            height: 22,
          ),
          0.4,
        );
      case _ObjKind.gate:
        _softShadow(
          c,
          Rect.fromCenter(
            center: Offset(cx + 6, base - 3),
            width: 52,
            height: 16,
          ),
        );
      case _ObjKind.cave:
        break;
      case _ObjKind.sign:
        _softShadow(
          c,
          Rect.fromCenter(
            center: Offset(cx + 5, base - 6),
            width: 22,
            height: 7,
          ),
        );
      case _ObjKind.landmark:
        final wd = o.w * _t;
        _softShadow(
          c,
          Rect.fromCenter(
            center: Offset(cx + 10, base - 6),
            width: wd * 1.15,
            height: _t * 0.9,
          ),
          0.38,
        );
        if (o.name == 'blossomTree') {
          for (var k = 0; k < 18; k++) {
            final p = Offset(
              cx + (_h(o.col, k, 81) - 0.5) * _t * 3,
              base + (_h(o.row, k, 82) - 0.7) * _t * 1.6,
            );
            _leaf(c, p, _h(k, o.col, 83) * pi, 0xFFB7CF);
          }
        }
    }
  }

  // ---------------------------------------------------------------- 物の層

  void paintObjects(ui.Canvas c, Rect? area) {
    for (final o in _objects) {
      if (area != null && !o.bounds.overlaps(area)) continue;
      final cx = (o.col + o.w / 2) * _t;
      final base = (o.row + o.h) * _t;
      final seed = o.col * 31.0 + o.row * 17.0;
      switch (o.kind) {
        case _ObjKind.tree:
          _treeFor(c, o, cx, base, seed);
        case _ObjKind.inn:
          _house(
            c,
            Rect.fromLTRB(cx - 36, base - 40, cx + 36, base - 2),
            0xB5523B,
            0x8E3B2B,
            seed,
            inn: true,
          );
        case _ObjKind.gate:
          _gate(c, cx, base - 2);
        case _ObjKind.sign:
          _sign(c, cx, base - 4);
        case _ObjKind.cave:
          _caveMouth(c, cx, base);
        case _ObjKind.landmark:
          _landmark(c, o, cx, base, seed);
      }
    }
  }

  void _treeFor(ui.Canvas c, _Obj o, double cx, double base, double seed) {
    final b = _biomes[o.row * w + o.col];
    if (data.area.kind == AreaKind.cave) {
      _caveWall(c, o.col, o.row);
      return;
    }
    // 森の奥（まわりがみな木）は、位置と大きさをばらつかせて、並木に見えないようにする
    var inner = true;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      if (_tile(o.col + dx, o.row + dy) != 'T') inner = false;
    }
    final jx = (_h(seed, 1, 2) - 0.5) * (inner ? 16 : 5);
    base += inner ? (_h(seed, 2, 7) - 0.5) * 12 : 0;
    final grow = inner ? 0.85 + _h(seed, 4, 9) * 0.5 : 1.0;
    if (inner && _h(seed, 6, 1) < 0.12) return; // ところどころ木のない地面
    c.save();
    c.translate(cx + jx, base);
    c.scale(grow);
    c.translate(-(cx + jx), -base);
    _treeKind(c, o, b, cx, base, seed, jx);
    c.restore();
  }

  void _treeKind(
    ui.Canvas c,
    _Obj o,
    _Biome b,
    double cx,
    double base,
    double seed,
    double jx,
  ) {
    switch (b.kind) {
      case _Ground.sand:
        if (_h(seed, 3, 4) < 0.35) {
          _cactus(c, cx + jx, base - 4, seed);
        } else {
          _boulder(
            c,
            cx + jx,
            base - 4,
            0.8 + _h(seed, 5, 6) * 0.3,
            seed,
            0xD9B47A,
            0x9C7444,
          );
        }
      case _Ground.rock:
        _boulder(
          c,
          cx + jx,
          base - 4,
          0.85 + _h(seed, 5, 6) * 0.3,
          seed,
          0x7B879C,
          0x3E475A,
        );
        if (_h(seed, 7, 8) < 0.55) {
          _crystal(c, cx + jx + 2, base - 12, 0.7, seed);
        }
      case _Ground.forest:
        if (_h(seed, 3, 4) < 0.55) {
          _pine(c, cx + jx, base - 3, 1.05 + _h(seed, 5, 6) * 0.25, seed);
        } else {
          _broadleaf(c, cx + jx, base - 4, 1.05, seed, _darkLeaves);
        }
      case _Ground.grass || _Ground.lawn:
        final pal =
            data.terrain[o.row][o.col] == Terrain.flower && _h(seed, 9, 9) < 0.3
            ? _pinkLeaves
            : _h(seed, 8, 8) < 0.5
            ? _leaves
            : _leaves2;
        _broadleaf(
          c,
          cx + jx,
          base - 4,
          0.95 + _h(seed, 5, 6) * 0.15,
          seed,
          pal,
        );
    }
  }

  static const _leaves = [0x1F3D1C, 0x2E5A26, 0x4C8A35, 0x8CC456, 0xC5E58A];
  static const _leaves2 = [0x22401A, 0x35602A, 0x5B9538, 0x9DCB5E, 0xD6EC97];
  static const _darkLeaves = [0x142A15, 0x1F4220, 0x346B33, 0x5E9A4C, 0x9CCB7E];
  static const _pinkLeaves = [0x7A3B52, 0xB45A7A, 0xE68CAB, 0xFFC4D8, 0xFFE8F0];

  void _trunk(ui.Canvas c, double cx, double by, double s) {
    final tw = 6.0 * s, th = 16.0 * s;
    final r = Rect.fromLTWH(cx - tw / 2, by - th, tw, th);
    c.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(tw * 0.35)),
      ui.Paint()
        ..shader = ui.Gradient.linear(r.centerLeft, r.centerRight, [
          _c(0x8A6440),
          _c(0x4B3220),
        ]),
    );
    // 根元のふくらみ
    c.drawOval(
      Rect.fromCenter(
        center: Offset(cx, by - 1),
        width: tw * 1.8,
        height: 3.5 * s,
      ),
      ui.Paint()..color = _c(0x4B3220),
    );
  }

  void _broadleaf(
    ui.Canvas c,
    double cx,
    double by,
    double s,
    double seed,
    List<int> pal,
  ) {
    _trunk(c, cx, by, s);
    final rr = 19.0 * s;
    final ccy = by - 26 * s;
    final blobs = <(Offset, double)>[];
    for (var i = 0; i < 9; i++) {
      final a = _h(seed, i, 1) * 2 * pi;
      final d = rr * 0.48 * sqrt(_h(seed, i, 2));
      final r = rr * (0.44 + 0.2 * _h(seed, i, 3));
      blobs.add((Offset(cx + cos(a) * d * 1.1, ccy + sin(a) * d * 0.85), r));
    }
    // 影がわの暗いかたまり
    final deep = ui.Paint()..color = _c(pal[0]);
    for (final (o, r) in blobs) {
      c.drawCircle(o.translate(r * 0.14, r * 0.2), r, deep);
    }
    blobs.sort((a, b) => b.$1.dy.compareTo(a.$1.dy));
    for (final (o, r) in blobs) {
      c.drawCircle(
        o,
        r * 0.94,
        ui.Paint()
          ..shader = ui.Gradient.radial(
            o.translate(-r * 0.38, -r * 0.48),
            r * 1.3,
            [_c(pal[3]), _c(pal[2]), _c(pal[1])],
            [0, 0.5, 1],
          ),
      );
    }
    // 葉の細かい光と影
    for (var i = 0; i < 26; i++) {
      final a = _h(seed, i, 7) * 2 * pi;
      final d = rr * 0.95 * sqrt(_h(seed, i, 8));
      final p = Offset(cx + cos(a) * d, ccy + sin(a) * d * 0.85);
      final lit = (p.dx - cx) + (p.dy - ccy) < -rr * 0.15;
      c.drawCircle(
        p,
        1.3 + _h(seed, i, 9) * 1.4,
        ui.Paint()..color = _c(lit ? pal[4] : pal[0], lit ? 0.55 : 0.4),
      );
    }
  }

  void _pine(ui.Canvas c, double cx, double by, double s, double seed) {
    _trunk(c, cx, by, s * 0.8);
    const pal = [0x10301F, 0x1E4D36, 0x34704F, 0x6BA27A];
    for (var k = 0; k < 4; k++) {
      final wd = 34.0 * s * (1 - k * 0.2);
      final bottom = by - 8 * s - k * 10 * s;
      final top = bottom - 17 * s;
      final p = ui.Path()..moveTo(cx, top);
      const teeth = 5;
      p.lineTo(cx + wd / 2, bottom);
      for (var i = teeth; i >= 0; i--) {
        final x = cx - wd / 2 + wd * i / teeth;
        p.lineTo(x, bottom + (i.isEven ? 2.5 : -1.5) * s);
      }
      p.lineTo(cx - wd / 2, bottom);
      p.close();
      c.drawPath(
        p.shift(Offset(1.5 * s, 2 * s)),
        ui.Paint()..color = _c(pal[0]),
      );
      c.drawPath(
        p,
        ui.Paint()
          ..shader = ui.Gradient.linear(
            Offset(cx - wd / 2, top),
            Offset(cx + wd / 2, bottom),
            [_c(pal[3]), _c(pal[2]), _c(pal[1])],
            [0, 0.45, 1],
          ),
      );
      // 枝先の明るい線
      c.drawLine(
        Offset(cx, top + 2),
        Offset(cx - wd * 0.3, bottom - 2),
        ui.Paint()
          ..color = _c(0xA8D7A8, 0.3)
          ..strokeWidth = 1,
      );
    }
  }

  void _boulder(
    ui.Canvas c,
    double cx,
    double by,
    double s,
    double seed,
    int light,
    int dark,
  ) {
    final p = ui.Path();
    const n = 9;
    for (var i = 0; i < n; i++) {
      final a = pi + i * pi / (n - 1);
      final r = (14 + _h(seed, i, 11) * 4) * s;
      final pt = Offset(cx + cos(a) * r * 1.15, by - 2 + sin(a) * r * 1.05);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    final b = p.getBounds();
    c.drawPath(
      p,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          Offset(b.left + b.width * 0.32, b.top + b.height * 0.25),
          b.width * 0.9,
          [_c(_mixInt(light, 0xFFFFFF, 0.25)), _c(light), _c(dark)],
          [0, 0.45, 1],
        ),
    );
    // ひび
    c.drawLine(
      Offset(cx - 2 * s, b.top + 5 * s),
      Offset(cx + 3 * s, b.top + 12 * s),
      ui.Paint()
        ..color = _c(dark, 0.6)
        ..strokeWidth = 1,
    );
    c.drawPath(
      p,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _c(dark, 0.5),
    );
  }

  void _cactus(ui.Canvas c, double cx, double by, double seed) {
    void capsule(Rect r) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(r.width / 2)),
        ui.Paint()
          ..shader = ui.Gradient.linear(
            r.centerLeft,
            r.centerRight,
            [_c(0x7FB35A), _c(0x4D8A3A), _c(0x2E5E26)],
            [0, 0.45, 1],
          ),
      );
      for (final f in [0.35, 0.65]) {
        c.drawLine(
          Offset(r.left + r.width * f, r.top + 3),
          Offset(r.left + r.width * f, r.bottom - 3),
          ui.Paint()
            ..color = _c(0x1F4A1C, 0.35)
            ..strokeWidth = 0.8,
        );
      }
    }

    capsule(Rect.fromLTWH(cx - 5, by - 30, 10, 30));
    capsule(Rect.fromLTWH(cx - 14, by - 22, 7, 13));
    c.drawRect(
      Rect.fromLTWH(cx - 10, by - 12, 6, 4),
      ui.Paint()..color = _c(0x4D8A3A),
    );
    capsule(Rect.fromLTWH(cx + 7, by - 26, 7, 12));
    c.drawRect(
      Rect.fromLTWH(cx + 4, by - 17, 6, 4),
      ui.Paint()..color = _c(0x3F7A32),
    );
    if (_h(seed, 2, 2) < 0.4) {
      c.drawCircle(Offset(cx, by - 31), 2.4, ui.Paint()..color = _c(0xFF7AA8));
    }
  }

  void _crystal(ui.Canvas c, double cx, double by, double s, double seed) {
    c.drawCircle(
      Offset(cx, by - 8 * s),
      16 * s,
      ui.Paint()
        ..color = _c(0x7FF6FF, 0.22)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 6),
    );
    for (var i = 0; i < 4; i++) {
      final ang = (-0.5 + i * 0.33 + (_h(seed, i, 3) - 0.5) * 0.2);
      final len = (16 + _h(seed, i, 4) * 12) * s;
      final wd = (5 + _h(seed, i, 5) * 3) * s;
      final base = Offset(cx + (i - 1.5) * 4 * s, by);
      final dir = Offset(sin(ang), -cos(ang));
      final nrm = Offset(dir.dy, -dir.dx);
      final tip = base + dir * len;
      final p = ui.Path()
        ..moveTo(base.dx + nrm.dx * wd / 2, base.dy + nrm.dy * wd / 2)
        ..lineTo(
          tip.dx - dir.dx * wd * 0.6 + nrm.dx * wd / 2,
          tip.dy - dir.dy * wd * 0.6 + nrm.dy * wd / 2,
        )
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(
          tip.dx - dir.dx * wd * 0.6 - nrm.dx * wd / 2,
          tip.dy - dir.dy * wd * 0.6 - nrm.dy * wd / 2,
        )
        ..lineTo(base.dx - nrm.dx * wd / 2, base.dy - nrm.dy * wd / 2)
        ..close();
      final violet = i.isOdd;
      c.drawPath(
        p,
        ui.Paint()
          ..shader = ui.Gradient.linear(
            base - nrm * wd,
            base + nrm * wd,
            violet
                ? [_c(0xF0D8FF), _c(0xA77BE8), _c(0x5A3B9C)]
                : [_c(0xE6FFFF), _c(0x5FD8E8), _c(0x1E6E8A)],
            [0, 0.5, 1],
          ),
      );
      c.drawLine(
        base,
        tip,
        ui.Paint()
          ..color = _c(0xFFFFFF, 0.55)
          ..strokeWidth = 0.8,
      );
    }
  }

  // ---------------------------------------------------------------- 建物など

  void _house(
    ui.Canvas c,
    Rect wall,
    int roof,
    int roofDark,
    double seed, {
    bool inn = false,
  }) {
    // 壁
    c.drawRect(
      wall,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          wall.topLeft,
          wall.bottomRight,
          [_c(0xF6EBD3), _c(0xE3D2AE), _c(0xC9B48A)],
          [0, 0.6, 1],
        ),
    );
    // 柱
    for (final x in [wall.left, wall.right - 3.5]) {
      c.drawRect(
        Rect.fromLTWH(x, wall.top, 3.5, wall.height),
        ui.Paint()..color = _c(0x7A5236),
      );
    }
    // 土台の石
    final plinth = Rect.fromLTWH(wall.left, wall.bottom - 5, wall.width, 5);
    c.drawRect(plinth, ui.Paint()..color = _c(0x9A8E7D));
    for (var x = plinth.left + 5; x < plinth.right; x += 7) {
      c.drawLine(
        Offset(x, plinth.top),
        Offset(x, plinth.bottom),
        ui.Paint()
          ..color = _c(0x6F6556)
          ..strokeWidth = 0.7,
      );
    }
    // 窓（中の明かり）
    final wy = wall.top + wall.height * 0.38;
    for (final fx in [0.2, 0.8]) {
      final r = Rect.fromCenter(
        center: Offset(wall.left + wall.width * fx, wy),
        width: wall.width * 0.17,
        height: wall.height * 0.32,
      );
      c.drawRect(r.inflate(1.6), ui.Paint()..color = _c(0xF8F4EA));
      c.drawRect(
        r,
        ui.Paint()
          ..shader = ui.Gradient.radial(
            r.center.translate(0, 2),
            r.height,
            [_c(0xFFE6A6), _c(0xE9A54E), _c(0x6B4A3A)],
            [0, 0.55, 1],
          ),
      );
      final frame = ui.Paint()
        ..color = _c(0x6B4A2E)
        ..strokeWidth = 1;
      c.drawLine(r.topCenter, r.bottomCenter, frame);
      c.drawLine(r.centerLeft, r.centerRight, frame);
      // 窓の下の花箱
      final box = Rect.fromLTWH(r.left - 1.5, r.bottom + 1.6, r.width + 3, 3.2);
      c.drawRect(box, ui.Paint()..color = _c(0x8A5A36));
      for (var i = 0; i < 4; i++) {
        c.drawCircle(
          Offset(box.left + 2 + i * (box.width - 4) / 3, box.top - 0.6),
          1.5,
          ui.Paint()
            ..color = _c(
              const [
                0xFF6B7A,
                0xFFD166,
                0xFF9EC4,
                0xFFFFFF,
              ][(i + seed.toInt()) % 4],
            ),
        );
      }
    }
    // とびら
    final door = Rect.fromCenter(
      center: Offset(wall.center.dx, wall.bottom - wall.height * 0.3),
      width: wall.width * 0.17,
      height: wall.height * 0.6,
    );
    final dp = ui.Path()
      ..moveTo(door.left, door.bottom)
      ..lineTo(door.left, door.top + door.width / 2)
      ..arcToPoint(
        Offset(door.right, door.top + door.width / 2),
        radius: Radius.circular(door.width / 2),
      )
      ..lineTo(door.right, door.bottom)
      ..close();
    c.drawPath(
      dp,
      ui.Paint()
        ..shader = ui.Gradient.linear(door.centerLeft, door.centerRight, [
          _c(0x8C5A34),
          _c(0x5A361E),
        ]),
    );
    c.drawCircle(
      Offset(door.right - 2.2, door.center.dy + 2),
      0.9,
      ui.Paint()..color = _c(0xF2C14E),
    );
    c.drawRect(
      Rect.fromLTWH(door.left - 2, door.bottom, door.width + 4, 2.5),
      ui.Paint()..color = _c(0xA89C8A),
    );
    // 屋根
    final eave = wall.top + 4;
    final ridge = wall.top - wall.height * 1.05;
    final roofPath = ui.Path()
      ..moveTo(wall.left - 5, eave)
      ..lineTo(wall.right + 5, eave)
      ..lineTo(wall.right - 2, ridge)
      ..lineTo(wall.left + 2, ridge)
      ..close();
    // 軒の下の影
    c.drawRect(
      Rect.fromLTWH(wall.left, wall.top, wall.width, 7),
      ui.Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, wall.top),
          Offset(0, wall.top + 7),
          [_c(0x000000, 0.35), _c(0x000000, 0)],
        ),
    );
    c.drawPath(
      roofPath,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, ridge),
          Offset(0, eave),
          [_c(_mixInt(roof, 0xFFFFFF, 0.18)), _c(roof), _c(roofDark)],
          [0, 0.55, 1],
        ),
    );
    c.save();
    c.clipPath(roofPath);
    final tileLine = ui.Paint()
      ..color = _c(roofDark, 0.75)
      ..strokeWidth = 1;
    var row = 0;
    for (var y = ridge + 5; y < eave; y += 5.5, row++) {
      c.drawLine(Offset(wall.left - 6, y), Offset(wall.right + 6, y), tileLine);
      for (
        var x = wall.left - 6 + (row.isOdd ? 3.5 : 0);
        x < wall.right + 6;
        x += 7
      ) {
        c.drawLine(
          Offset(x, y - 5.5),
          Offset(x, y),
          tileLine..strokeWidth = 0.6,
        );
      }
      c.drawLine(
        Offset(wall.left - 6, y - 4.6),
        Offset(wall.right + 6, y - 4.6),
        ui.Paint()
          ..color = _c(0xFFFFFF, 0.12)
          ..strokeWidth = 0.8,
      );
    }
    c.restore();
    // 棟
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(wall.left + 1, ridge - 2.5, wall.right - 1, ridge + 2.5),
        const Radius.circular(2),
      ),
      ui.Paint()..color = _c(_mixInt(roofDark, 0x000000, 0.2)),
    );
    c.drawLine(
      Offset(wall.left + 2, ridge - 1.4),
      Offset(wall.right - 2, ridge - 1.4),
      ui.Paint()
        ..color = _c(0xFFFFFF, 0.25)
        ..strokeWidth = 1,
    );
    c.drawLine(
      Offset(wall.left - 5, eave),
      Offset(wall.right + 5, eave),
      ui.Paint()
        ..color = _c(_mixInt(roofDark, 0x000000, 0.3))
        ..strokeWidth = 2,
    );
    if (!inn) {
      // えんとつ
      final ch = Rect.fromLTWH(
        wall.right - wall.width * 0.28,
        ridge - 6,
        7,
        14,
      );
      c.drawRect(
        ch,
        ui.Paint()
          ..shader = ui.Gradient.linear(ch.centerLeft, ch.centerRight, [
            _c(0xB0705A),
            _c(0x6E3E30),
          ]),
      );
      c.drawRect(
        Rect.fromLTWH(ch.left - 1, ch.top - 2, ch.width + 2, 3),
        ui.Paint()..color = _c(0x5A3226),
      );
    } else {
      // 宿の看板（ベッドの絵）
      final s = Rect.fromCenter(
        center: Offset(wall.right + 1, wall.top + 12),
        width: 16,
        height: 12,
      );
      c.drawLine(
        Offset(wall.right - 4, wall.top + 4),
        Offset(wall.right + 8, wall.top + 4),
        ui.Paint()
          ..color = _c(0x3E2A1A)
          ..strokeWidth = 1.5,
      );
      c.drawRRect(
        RRect.fromRectAndRadius(s, const Radius.circular(2)),
        ui.Paint()..color = _c(0x2F5E8A),
      );
      c.drawRRect(
        RRect.fromRectAndRadius(s, const Radius.circular(2)),
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..color = _c(0xF2C14E)
          ..strokeWidth = 1,
      );
      c.drawRect(
        Rect.fromLTWH(s.left + 3, s.center.dy, s.width - 6, 3),
        ui.Paint()..color = _c(0xFFFFFF),
      );
      c.drawCircle(
        Offset(s.left + 5, s.center.dy - 1),
        1.8,
        ui.Paint()..color = _c(0xFFFFFF),
      );
    }
  }

  void _gate(ui.Canvas c, double cx, double by) {
    final l = cx - 20, r = cx + 20, top = by - 52;
    // 中のうず
    final inner = Rect.fromLTRB(l + 8, top + 8, r - 8, by);
    final arch = ui.Path()
      ..moveTo(inner.left, inner.bottom)
      ..lineTo(inner.left, inner.top + inner.width / 2)
      ..arcToPoint(
        Offset(inner.right, inner.top + inner.width / 2),
        radius: Radius.circular(inner.width / 2),
      )
      ..lineTo(inner.right, inner.bottom)
      ..close();
    c.drawPath(
      arch,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          inner.center,
          inner.height * 0.7,
          [_c(0xE6F4FF), _c(0x7A8CFF), _c(0x3A2A8A)],
          [0, 0.4, 1],
        ),
    );
    for (var i = 0; i < 3; i++) {
      c.drawArc(
        Rect.fromCenter(
          center: inner.center,
          width: 8.0 + i * 6,
          height: 12.0 + i * 8,
        ),
        i * 1.3,
        pi * 1.2,
        false,
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _c(0xFFFFFF, 0.5 - i * 0.12),
      );
    }
    // 石の柱とアーチ
    final stone = ui.Paint()
      ..shader = ui.Gradient.linear(
        Offset(l, top),
        Offset(r, by),
        [_c(0xD8D2C6), _c(0xA59C8C), _c(0x6F675B)],
        [0, 0.5, 1],
      );
    final frame = ui.Path()
      ..moveTo(l, by)
      ..lineTo(l, top + 20)
      ..arcToPoint(Offset(r, top + 20), radius: const Radius.circular(20))
      ..lineTo(r, by)
      ..lineTo(inner.right, by)
      ..lineTo(inner.right, inner.top + inner.width / 2)
      ..arcToPoint(
        Offset(inner.left, inner.top + inner.width / 2),
        radius: Radius.circular(inner.width / 2),
        clockwise: false,
      )
      ..lineTo(inner.left, by)
      ..close();
    c.drawPath(frame, stone);
    final joint = ui.Paint()
      ..color = _c(0x5A5348, 0.55)
      ..strokeWidth = 0.8;
    for (var y = by - 8; y > top + 20; y -= 8) {
      c.drawLine(Offset(l, y), Offset(inner.left, y), joint);
      c.drawLine(Offset(inner.right, y), Offset(r, y), joint);
    }
    c.drawCircle(Offset(cx, top + 4), 3, ui.Paint()..color = _c(0x9CE7FF));
    c.drawCircle(
      Offset(cx, top + 4),
      7,
      ui.Paint()
        ..color = _c(0x9CE7FF, 0.3)
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, 4),
    );
  }

  void _sign(ui.Canvas c, double cx, double by) {
    final post = Rect.fromLTWH(cx - 2, by - 20, 4, 20);
    c.drawRect(
      post,
      ui.Paint()
        ..shader = ui.Gradient.linear(post.centerLeft, post.centerRight, [
          _c(0x8A6440),
          _c(0x4E3420),
        ]),
    );
    final board = Rect.fromCenter(
      center: Offset(cx, by - 20),
      width: 26,
      height: 15,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        board.translate(1.5, 2),
        const Radius.circular(2),
      ),
      ui.Paint()..color = _c(0x000000, 0.25),
    );
    c.drawRRect(
      RRect.fromRectAndRadius(board, const Radius.circular(2)),
      ui.Paint()
        ..shader = ui.Gradient.linear(board.topLeft, board.bottomRight, [
          _c(0xD9AE76),
          _c(0xA87A48),
        ]),
    );
    for (final dy in [-3.0, 1.0, 4.5]) {
      c.drawLine(
        Offset(board.left + 4, board.center.dy + dy),
        Offset(board.right - 4, board.center.dy + dy),
        ui.Paint()
          ..color = _c(0x5E3B22, 0.6)
          ..strokeWidth = 0.9,
      );
    }
    c.drawLine(
      board.topLeft.translate(2, 1.2),
      board.topRight.translate(-2, 1.2),
      ui.Paint()
        ..color = _c(0xFFFFFF, 0.3)
        ..strokeWidth = 0.8,
    );
  }

  void _landmark(ui.Canvas c, _Obj o, double cx, double base, double seed) {
    final fp = Rect.fromLTWH(o.col * _t, o.row * _t, o.w * _t, o.h * _t);
    switch (o.name) {
      case 'house':
        const roofs = [
          (0xB5523B, 0x8E3B2B),
          (0x5B6E8C, 0x3E4D66),
          (0x5E7F4E, 0x3F5A35),
          (0x8A5A3C, 0x5F3D28),
        ];
        final (roof, dark) =
            roofs[(_h(o.col * 7 + o.row * 13, 3, 9) * roofs.length).floor()];
        _house(
          c,
          Rect.fromLTRB(
            fp.left + 4,
            fp.bottom - 40,
            fp.right - 4,
            fp.bottom - 2,
          ),
          roof,
          dark,
          seed,
        );
      case 'fountain':
        _fountain(c, fp.center.translate(0, 4));
      case 'bigTree':
        _broadleaf(c, cx, base - 8, 1.9, seed, _leaves);
      case 'ancientTree':
        _broadleaf(c, cx, base - 8, 2.1, seed, _darkLeaves);
      case 'blossomTree':
        _broadleaf(c, cx, base - 8, 1.8, seed, _pinkLeaves);
      case 'windmill':
        _windmill(c, cx, base - 4);
      case 'pyramid':
        _pyramid(c, fp);
      case 'crystals':
        _crystal(c, cx, base - 8, 1.7, seed);
      default:
        _broadleaf(c, cx, base - 8, 1.6, seed, _leaves);
    }
  }

  void _fountain(ui.Canvas c, Offset o) {
    final rim = Rect.fromCenter(center: o, width: 58, height: 40);
    c.drawOval(rim.translate(0, 4), ui.Paint()..color = _c(0x6F675B));
    c.drawOval(
      rim,
      ui.Paint()
        ..shader = ui.Gradient.linear(rim.topLeft, rim.bottomRight, [
          _c(0xEDE7DB),
          _c(0xB9B0A0),
        ]),
    );
    final pool = rim.deflate(5);
    c.drawOval(
      pool,
      ui.Paint()
        ..shader = ui.Gradient.radial(
          pool.center.translate(-6, -5),
          pool.width * 0.7,
          [_c(0x9FE3EE), _c(0x4FA9C7), _c(0x2A6F96)],
          [0, 0.5, 1],
        ),
    );
    for (var i = 0; i < 3; i++) {
      c.drawOval(
        Rect.fromCenter(
          center: o.translate(0, 2),
          width: 18.0 + i * 10,
          height: 10.0 + i * 6,
        ),
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = _c(0xFFFFFF, 0.35 - i * 0.08),
      );
    }
    // 柱と上の皿
    final col = Rect.fromCenter(
      center: o.translate(0, -8),
      width: 7,
      height: 18,
    );
    c.drawRect(
      col,
      ui.Paint()
        ..shader = ui.Gradient.linear(col.centerLeft, col.centerRight, [
          _c(0xF2EDE3),
          _c(0xA49A89),
        ]),
    );
    final bowl = Rect.fromCenter(
      center: o.translate(0, -17),
      width: 24,
      height: 9,
    );
    c.drawOval(
      bowl,
      ui.Paint()
        ..shader = ui.Gradient.linear(bowl.topLeft, bowl.bottomRight, [
          _c(0xF2EDE3),
          _c(0xA49A89),
        ]),
    );
    c.drawOval(bowl.deflate(2.5), ui.Paint()..color = _c(0x6FC6DA));
    // 水しぶき
    final water = ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = ui.StrokeCap.round
      ..color = _c(0xE8FBFF, 0.8);
    for (final s in [-1.0, 1.0]) {
      final p = ui.Path()
        ..moveTo(o.dx + s * 10, o.dy - 17)
        ..quadraticBezierTo(o.dx + s * 18, o.dy - 18, o.dx + s * 20, o.dy - 4);
      c.drawPath(p, water);
    }
    c.drawLine(o.translate(0, -20), o.translate(0, -29), water);
    c.drawCircle(
      o.translate(0, -30),
      1.8,
      ui.Paint()..color = _c(0xFFFFFF, 0.85),
    );
  }

  void _windmill(ui.Canvas c, double cx, double by) {
    final tower = ui.Path()
      ..moveTo(cx - 16, by)
      ..lineTo(cx - 10, by - 48)
      ..lineTo(cx + 10, by - 48)
      ..lineTo(cx + 16, by)
      ..close();
    c.drawPath(
      tower,
      ui.Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - 16, 0),
          Offset(cx + 16, 0),
          [_c(0xF4ECDC), _c(0xD8CBB0), _c(0x9E8F74)],
          [0, 0.5, 1],
        ),
    );
    final door = Rect.fromLTWH(cx - 4, by - 13, 8, 13);
    c.drawRRect(
      RRect.fromRectAndCorners(
        door,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      ),
      ui.Paint()..color = _c(0x6B4426),
    );
    c.drawRect(
      Rect.fromLTWH(cx - 3, by - 34, 6, 7),
      ui.Paint()..color = _c(0x5C4632),
    );
    final cap = ui.Path()
      ..moveTo(cx - 13, by - 47)
      ..lineTo(cx, by - 62)
      ..lineTo(cx + 13, by - 47)
      ..close();
    c.drawPath(
      cap,
      ui.Paint()
        ..shader = ui.Gradient.linear(Offset(cx - 13, 0), Offset(cx + 13, 0), [
          _c(0xC2614A),
          _c(0x7E3527),
        ]),
    );
    final hub = Offset(cx, by - 50);
    for (var i = 0; i < 4; i++) {
      final a = pi / 4 + i * pi / 2;
      final d = Offset(cos(a), sin(a));
      final n = Offset(-d.dy, d.dx);
      final tip = hub + d * 30;
      final sail = ui.Path()
        ..moveTo(hub.dx + d.dx * 6, hub.dy + d.dy * 6)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx + n.dx * 7, tip.dy + n.dy * 7)
        ..lineTo(hub.dx + d.dx * 6 + n.dx * 7, hub.dy + d.dy * 6 + n.dy * 7)
        ..close();
      c.drawPath(sail, ui.Paint()..color = _c(0xF7F1E3, 0.92));
      c.drawPath(
        sail,
        ui.Paint()
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _c(0x6B4A2E),
      );
      c.drawLine(
        hub,
        tip,
        ui.Paint()
          ..color = _c(0x5A3B22)
          ..strokeWidth = 1.6,
      );
    }
    c.drawCircle(hub, 3, ui.Paint()..color = _c(0x3E2A1A));
  }

  void _pyramid(ui.Canvas c, Rect fp) {
    final apex = Offset(fp.center.dx - 4, fp.top - 30);
    final bl = fp.bottomLeft.translate(2, -4),
        br = fp.bottomRight.translate(-2, -4);
    final mid = Offset(fp.center.dx + 10, fp.bottom - 2);
    final left = ui.Path()
      ..moveTo(apex.dx, apex.dy)
      ..lineTo(bl.dx, bl.dy)
      ..lineTo(mid.dx, mid.dy)
      ..close();
    final right = ui.Path()
      ..moveTo(apex.dx, apex.dy)
      ..lineTo(mid.dx, mid.dy)
      ..lineTo(br.dx, br.dy)
      ..close();
    c.drawPath(
      left,
      ui.Paint()
        ..shader = ui.Gradient.linear(apex, bl, [_c(0xF7E2B0), _c(0xDDB77A)]),
    );
    c.drawPath(
      right,
      ui.Paint()
        ..shader = ui.Gradient.linear(apex, br, [_c(0xC79B5E), _c(0x8E6A3C)]),
    );
    final line = ui.Paint()
      ..color = _c(0x7A5A30, 0.45)
      ..strokeWidth = 0.8;
    for (var k = 1; k < 9; k++) {
      final f = k / 9;
      final a = Offset.lerp(apex, bl, f)!,
          m = Offset.lerp(apex, mid, f)!,
          b = Offset.lerp(apex, br, f)!;
      c.drawLine(a, m, line);
      c.drawLine(m, b, line);
    }
  }
}

/// 雲の影と、水面のきらめき（毎フレーム動く）
class OverworldAtmosphere extends Component {
  OverworldAtmosphere(this.art, {required this.view}) : super(priority: 360);

  final OverworldArt art;
  final ui.Rect Function() view;
  double _time = 0;

  @override
  void update(double dt) => _time += dt;

  @override
  void render(ui.Canvas canvas) {
    final v = view();
    final mw = art.w * _t, mh = art.h * _t;
    // 雲の影：大きくてやわらかい影が、ゆっくり流れていく
    for (var i = 0; i < 3; i++) {
      final speed = 9.0 + i * 3;
      final x = ((_time * speed + i * mw / 3) % (mw + 400)) - 200;
      final y = (mh * (0.2 + i * 0.3) + sin(_time * 0.05 + i) * 40) % mh;
      for (var k = 0; k < 4; k++) {
        final c = Offset(
          x + (k - 1.5) * 55 + _h(i, k, 1) * 20,
          y + (_h(i, k, 2) - 0.5) * 50,
        );
        final r = 70.0 + _h(i, k, 3) * 40;
        final rect = Rect.fromCircle(center: c, radius: r);
        if (!rect.overlaps(v)) continue;
        canvas.drawCircle(
          c,
          r,
          ui.Paint()
            ..shader = ui.Gradient.radial(c, r, [
              _c(0x0A1A10, 0.13),
              _c(0x0A1A10, 0),
            ]),
        );
      }
    }
    // 水面のきらめき
    final star = ui.Paint()..color = _c(0xFFFFFF);
    for (final (x, y) in art.waterCells) {
      final r = Rect.fromLTWH(x * _t, y * _t, _t, _t);
      if (!r.overlaps(v)) continue;
      for (var k = 0; k < 2; k++) {
        final ph = _h(x, y, k + 3) * 2 * pi;
        final a = pow(max(0.0, sin(_time * 1.7 + ph)), 10).toDouble();
        if (a < 0.03) continue;
        final p = Offset(
          r.left + _h(x, y, k + 5) * _t,
          r.top + _h(x, y, k + 7) * _t,
        );
        final s = 2.6 * a + 0.6;
        star.color = _c(0xFFFFFF, a * 0.9);
        canvas.drawPath(
          ui.Path()
            ..moveTo(p.dx, p.dy - s)
            ..lineTo(p.dx + s * 0.28, p.dy)
            ..lineTo(p.dx, p.dy + s)
            ..lineTo(p.dx - s * 0.28, p.dy)
            ..close()
            ..moveTo(p.dx - s, p.dy)
            ..lineTo(p.dx, p.dy + s * 0.28)
            ..lineTo(p.dx + s, p.dy)
            ..lineTo(p.dx, p.dy - s * 0.28)
            ..close(),
          star,
        );
      }
    }
  }
}
