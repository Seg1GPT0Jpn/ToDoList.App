/// 道順（車・自転車・徒歩）。OpenStreetMap ドイツ協会（FOSSGIS）の OSRM サーバーを使う（無料・キー不要）
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum TravelMode {
  car('車', Icons.directions_car, 'routed-car'),
  bike('自転車', Icons.directions_bike, 'routed-bike'),
  walk('徒歩', Icons.directions_walk, 'routed-foot');

  const TravelMode(this.label, this.icon, this.server);
  final String label;
  final IconData icon;
  final String server;
}

/// 曲がるところ1つ
class RouteStep {
  const RouteStep({
    required this.text,
    required this.distance,
    required this.at,
    required this.icon,
    this.arrive = false,
  });

  /// 「右に曲がって 国道1号へ」など
  final String text;

  /// この先の道のりの長さ（m）
  final double distance;

  /// 曲がる場所
  final LatLng at;
  final IconData icon;
  final bool arrive;
}

class MapRoute {
  const MapRoute({
    required this.line,
    required this.distance,
    required this.duration,
    required this.steps,
  });

  final List<LatLng> line;

  /// m
  final double distance;

  /// 秒
  final double duration;
  final List<RouteStep> steps;
}

/// 道のりを読みやすく（850 m、1.2 km）
String formatDistance(double m) => m < 1000
    ? '${(m / 10).round() * 10} m'
    : m < 10000
    ? '${(m / 1000).toStringAsFixed(1)} km'
    : '${(m / 1000).round()} km';

/// 時間を読みやすく（5分、1時間20分）
String formatDuration(double s) {
  final min = (s / 60).round();
  if (min < 60) return '${math.max(1, min)}分';
  return '${min ~/ 60}時間${min % 60 == 0 ? '' : '${min % 60}分'}';
}

class RouteOptions {
  const RouteOptions({
    this.avoidToll = false,
    this.avoidMotorway = false,
    this.avoidFerry = false,
  });
  final bool avoidToll;
  final bool avoidMotorway;
  final bool avoidFerry;

  List<String> get exclude => [
    if (avoidToll) 'toll',
    if (avoidMotorway) 'motorway',
    if (avoidFerry) 'ferry',
  ];
}

class RouteFinder {
  RouteFinder({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  /// [points] を順にまわる道順（候補がいくつかあれば、いくつか返す）
  Future<List<MapRoute>> route(
    List<LatLng> points,
    TravelMode mode, {
    RouteOptions options = const RouteOptions(),
  }) async {
    final coords = points.map((p) => '${p.longitude},${p.latitude}').join(';');
    final q = {
      'overview': 'full',
      'geometries': 'geojson',
      'steps': 'true',
      'alternatives': points.length == 2 ? 'true' : 'false',
      if (mode == TravelMode.car && options.exclude.isNotEmpty)
        'exclude': options.exclude.join(','),
    };
    final uri = Uri.https(
      'routing.openstreetmap.de',
      '/${mode.server}/route/v1/driving/$coords',
      q,
    );
    final r = await _client
        .get(uri, headers: const {'User-Agent': 'TsuzuriTools/1.0'})
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw StateError('route ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (j['code'] != 'Ok') throw StateError('route ${j['code']}');
    return [
      for (final x in j['routes'] as List)
        parseRoute(x as Map<String, dynamic>),
    ];
  }

  static MapRoute parseRoute(Map<String, dynamic> r) {
    final line = [
      for (final c in (r['geometry']['coordinates'] as List))
        LatLng(((c as List)[1] as num).toDouble(), (c[0] as num).toDouble()),
    ];
    final steps = <RouteStep>[];
    final legs = r['legs'] as List;
    for (var li = 0; li < legs.length; li++) {
      for (final s in (legs[li]['steps'] as List)) {
        final m = s['maneuver'] as Map;
        final loc = m['location'] as List;
        final type = m['type'] as String? ?? '';
        final mod = m['modifier'] as String? ?? '';
        final name = (s['name'] as String? ?? '').trim();
        final isLast = li == legs.length - 1;
        if (type == 'arrive' && !isLast) {
          steps.add(
            RouteStep(
              text: '経由地 ${li + 1} に着きます',
              distance: 0,
              at: LatLng(
                (loc[1] as num).toDouble(),
                (loc[0] as num).toDouble(),
              ),
              icon: Icons.flag_outlined,
            ),
          );
          continue;
        }
        steps.add(
          RouteStep(
            text: instruction(type, mod, name, exit: m['exit'] as int?),
            distance: (s['distance'] as num).toDouble(),
            at: LatLng((loc[1] as num).toDouble(), (loc[0] as num).toDouble()),
            icon: turnIcon(type, mod),
            arrive: type == 'arrive',
          ),
        );
      }
    }
    return MapRoute(
      line: line,
      distance: (r['distance'] as num).toDouble(),
      duration: (r['duration'] as num).toDouble(),
      steps: steps,
    );
  }

  static const _dir = {
    'left': '左に曲がる',
    'right': '右に曲がる',
    'slight left': '左方向に進む',
    'slight right': '右方向に進む',
    'sharp left': '左に大きく曲がる',
    'sharp right': '右に大きく曲がる',
    'straight': 'まっすぐ進む',
    'uturn': 'Uターンする',
  };

  /// 曲がり方を日本語の文に
  static String instruction(String type, String mod, String name, {int? exit}) {
    final to = name.isEmpty ? '' : '（$name）';
    switch (type) {
      case 'depart':
        return name.isEmpty ? '出発します' : '$name を進みます';
      case 'arrive':
        return '目的地に着きます';
      case 'roundabout' || 'rotary' || 'roundabout turn':
        return exit == null ? 'ロータリーに入ります$to' : 'ロータリーの $exit 番目の出口で出ます$to';
      case 'exit roundabout' || 'exit rotary':
        return 'ロータリーを出ます$to';
      case 'merge':
        return '合流します$to';
      case 'on ramp':
        return '入口から入ります$to';
      case 'off ramp':
        return '出口で出ます$to';
      case 'fork':
        return '分かれ道で${mod.contains('left') ? '左' : '右'}に進みます$to';
      case 'end of road':
        return '突き当たりで${_dir[mod] ?? '曲がる'}$to'
            .replaceFirst('曲がる', '曲がります')
            .replaceFirst('進む', '進みます');
      case 'continue' || 'new name':
        if (mod == 'straight' || mod.isEmpty) return 'そのまま進みます$to';
    }
    final d = _dir[mod];
    if (d == null) return name.isEmpty ? '進みます' : '$name に進みます';
    return '${d.replaceFirst('曲がる', '曲がります').replaceFirst('進む', '進みます').replaceFirst('する', 'します')}$to';
  }

  static IconData turnIcon(String type, String mod) {
    if (type == 'arrive') return Icons.flag;
    if (type == 'depart') return Icons.navigation;
    if (type.contains('roundabout') || type.contains('rotary')) {
      return Icons.roundabout_right;
    }
    if (type == 'merge') return Icons.merge;
    if (type == 'fork') {
      return mod.contains('left') ? Icons.fork_left : Icons.fork_right;
    }
    return switch (mod) {
      'left' => Icons.turn_left,
      'right' => Icons.turn_right,
      'slight left' => Icons.turn_slight_left,
      'slight right' => Icons.turn_slight_right,
      'sharp left' => Icons.turn_sharp_left,
      'sharp right' => Icons.turn_sharp_right,
      'uturn' => Icons.u_turn_left,
      _ => Icons.straight,
    };
  }
}

/// 点から線までのいちばん近い距離（m）。道順から外れたかを見る
double distanceToLine(LatLng p, List<LatLng> line) {
  if (line.isEmpty) return double.infinity;
  const d = Distance();
  var best = double.infinity;
  for (var i = 0; i + 1 < line.length; i++) {
    final a = line[i], b = line[i + 1];
    // 平面とみなして、線分上のいちばん近い点を求める（短い区間なので十分）
    final kx = math.cos(p.latitude * math.pi / 180);
    final ax = a.longitude * kx, ay = a.latitude;
    final bx = b.longitude * kx, by = b.latitude;
    final px = p.longitude * kx, py = p.latitude;
    final dx = bx - ax, dy = by - ay;
    final len = dx * dx + dy * dy;
    var t = len == 0 ? 0.0 : ((px - ax) * dx + (py - ay) * dy) / len;
    t = t.clamp(0.0, 1.0);
    final q = LatLng(ay + t * dy, (ax + t * dx) / kx);
    final m = d(p, q);
    if (m < best) best = m;
  }
  return best;
}

/// 何点かを結んだ長さ（m）
double pathLength(List<LatLng> pts) {
  const d = Distance();
  var sum = 0.0;
  for (var i = 0; i + 1 < pts.length; i++) {
    sum += d(pts[i], pts[i + 1]);
  }
  return sum;
}

/// 囲んだ面積（㎡）。3点以上のとき
double polygonArea(List<LatLng> pts) {
  if (pts.length < 3) return 0;
  const r = 6378137.0;
  var s = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final a = pts[i], b = pts[(i + 1) % pts.length];
    s +=
        (b.longitude - a.longitude) *
        math.pi /
        180 *
        (2 +
            math.sin(a.latitude * math.pi / 180) +
            math.sin(b.latitude * math.pi / 180));
  }
  return (s * r * r / 2).abs();
}
