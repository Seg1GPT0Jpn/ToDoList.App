/// 保存した場所（リスト・自宅・職場/学校・駐車位置）、自分の地図（線・メモ）、移動の記録（タイムライン）。
/// どれも端末の中だけに置く（ネットがなくても使える）
library;

import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'places.dart';

/// 場所のリスト
class PlaceList {
  PlaceList(this.id, this.name, this.pins, {this.builtIn = false});
  final String id;
  String name;
  final List<MapPin> pins;
  final bool builtIn;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'pins': [for (final p in pins) p.toJson()],
    if (builtIn) 'b': true,
  };

  static PlaceList fromJson(Map<String, dynamic> j) => PlaceList(
    j['id'] as String,
    j['name'] as String,
    [for (final p in (j['pins'] as List? ?? const [])) ?MapPin.fromJson(p)],
    builtIn: j['b'] == true,
  );
}

/// 自分で引いた線・囲んだ範囲
class MapShape {
  MapShape(
    this.id,
    this.name,
    this.points, {
    this.closed = false,
    this.note = '',
  });
  final String id;
  String name;
  final List<LatLng> points;
  final bool closed;
  String note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'p': [
      for (final p in points) [p.latitude, p.longitude],
    ],
    if (closed) 'c': true,
    if (note.isNotEmpty) 'm': note,
  };

  static MapShape? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return MapShape(
        j['id'] as String,
        j['name'] as String,
        [
          for (final p in j['p'] as List)
            LatLng(
              ((p as List)[0] as num).toDouble(),
              (p[1] as num).toDouble(),
            ),
        ],
        closed: j['c'] == true,
        note: j['m'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

/// 移動の記録の1点
class TrackPoint {
  const TrackPoint(this.time, this.point);
  final DateTime time;
  final LatLng point;
}

class MapLibrary {
  MapLibrary._(this._p);
  final SharedPreferences _p;

  static const _listsKey = 'tools_map_lists';
  static const _homeKey = 'tools_map_home';
  static const _workKey = 'tools_map_work';
  static const _parkKey = 'tools_map_parking';
  static const _shapesKey = 'tools_map_shapes';
  static const _trackKey = 'tools_map_track';
  static const _trackOnKey = 'tools_map_track_on';
  static const _trackDaysKey = 'tools_map_track_days';
  static const _legacyPins = 'tools_map_pins';

  static Future<MapLibrary> open() async {
    final lib = MapLibrary._(await SharedPreferences.getInstance());
    lib._load();
    return lib;
  }

  final List<PlaceList> lists = [];
  final List<MapShape> shapes = [];

  void _load() {
    final raw = _p.getString(_listsKey);
    if (raw != null) {
      try {
        lists.addAll([
          for (final l in jsonDecode(raw) as List)
            PlaceList.fromJson(Map<String, dynamic>.from(l as Map)),
        ]);
      } catch (_) {}
    }
    if (lists.isEmpty) {
      lists.addAll([
        PlaceList('fav', 'お気に入り', [], builtIn: true),
        PlaceList('want', '行きたい場所', [], builtIn: true),
      ]);
      // 以前の版で保存した場所は「お気に入り」に入れる
      for (final s in _p.getStringList(_legacyPins) ?? const <String>[]) {
        final p = MapPin.decodeLegacy(s);
        if (p != null) lists.first.pins.add(p);
      }
    }
    final sh = _p.getString(_shapesKey);
    if (sh != null) {
      try {
        shapes.addAll([
          for (final s in jsonDecode(sh) as List) ?MapShape.fromJson(s),
        ]);
      } catch (_) {}
    }
  }

  Future<void> saveLists() =>
      _p.setString(_listsKey, jsonEncode([for (final l in lists) l.toJson()]));
  Future<void> saveShapes() => _p.setString(
    _shapesKey,
    jsonEncode([for (final s in shapes) s.toJson()]),
  );

  /// どれかのリストに入っている場所
  List<MapPin> get allPins => [for (final l in lists) ...l.pins];

  /// [p] が入っているリスト
  List<PlaceList> listsOf(MapPin p) => [
    for (final l in lists)
      if (l.pins.any((x) => x.samePlace(p))) l,
  ];

  Future<void> addTo(PlaceList l, MapPin p) async {
    if (!l.pins.any((x) => x.samePlace(p))) l.pins.add(p);
    await saveLists();
  }

  Future<void> removeFrom(PlaceList l, MapPin p) async {
    l.pins.removeWhere((x) => x.samePlace(p));
    await saveLists();
  }

  Future<PlaceList> newList(String name) async {
    final l = PlaceList(
      DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      name,
      [],
    );
    lists.add(l);
    await saveLists();
    return l;
  }

  // ---- 自宅・学校/職場・駐車位置

  MapPin? _pin(String k) {
    final s = _p.getString(k);
    return s == null ? null : MapPin.fromJson(jsonDecode(s));
  }

  Future<void> _setPin(String k, MapPin? p) =>
      p == null ? _p.remove(k) : _p.setString(k, jsonEncode(p.toJson()));

  MapPin? get home => _pin(_homeKey);
  MapPin? get work => _pin(_workKey);
  MapPin? get parking => _pin(_parkKey);
  Future<void> setHome(MapPin? p) => _setPin(_homeKey, p?.copyWith(name: '自宅'));
  Future<void> setWork(MapPin? p) =>
      _setPin(_workKey, p?.copyWith(name: '学校・職場'));
  Future<void> setParking(MapPin? p) => _setPin(_parkKey, p);

  // ---- 移動の記録（タイムライン）

  bool get trackingOn => _p.getBool(_trackOnKey) ?? false;
  Future<void> setTracking(bool on) => _p.setBool(_trackOnKey, on);

  /// 記録を自動で消すまでの日数（0 は消さない）
  int get keepDays => _p.getInt(_trackDaysKey) ?? 90;
  Future<void> setKeepDays(int d) async {
    await _p.setInt(_trackDaysKey, d);
    await _pruneTrack();
  }

  List<TrackPoint> get track {
    final out = <TrackPoint>[];
    for (final s in _p.getStringList(_trackKey) ?? const <String>[]) {
      final f = s.split(',');
      if (f.length != 3) continue;
      final t = int.tryParse(f[0]);
      final lat = double.tryParse(f[1]), lon = double.tryParse(f[2]);
      if (t == null || lat == null || lon == null) continue;
      out.add(
        TrackPoint(DateTime.fromMillisecondsSinceEpoch(t), LatLng(lat, lon)),
      );
    }
    return out;
  }

  /// 記録する（前の点から [minMeters] m 以上動いたときだけ）
  Future<bool> record(LatLng p, {DateTime? at, double minMeters = 30}) async {
    if (!trackingOn) return false;
    final list = _p.getStringList(_trackKey) ?? const <String>[];
    if (list.isNotEmpty) {
      final f = list.last.split(',');
      final last = LatLng(double.parse(f[1]), double.parse(f[2]));
      if (const Distance()(last, p) < minMeters) return false;
    }
    final t = (at ?? DateTime.now()).millisecondsSinceEpoch;
    await _p.setStringList(_trackKey, [
      ...list,
      '$t,${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}',
    ]);
    await _pruneTrack();
    return true;
  }

  Future<void> _pruneTrack() async {
    final list = _p.getStringList(_trackKey) ?? const <String>[];
    final d = keepDays;
    var keep = list;
    if (d > 0) {
      final cut = DateTime.now()
          .subtract(Duration(days: d))
          .millisecondsSinceEpoch;
      keep = [
        for (final s in list)
          if ((int.tryParse(s.split(',').first) ?? 0) >= cut) s,
      ];
    }
    // 多くなりすぎないように（約2万点まで）
    if (keep.length > 20000) keep = keep.sublist(keep.length - 20000);
    if (keep.length != list.length) await _p.setStringList(_trackKey, keep);
  }

  /// [day] の記録を消す（null ならすべて）
  Future<void> deleteTrack({DateTime? day}) async {
    if (day == null) {
      await _p.remove(_trackKey);
      return;
    }
    final list = _p.getStringList(_trackKey) ?? const <String>[];
    await _p.setStringList(_trackKey, [
      for (final s in list)
        if (!_sameDay(
          DateTime.fromMillisecondsSinceEpoch(
            int.tryParse(s.split(',').first) ?? 0,
          ),
          day,
        ))
          s,
    ]);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

String _x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// GPX（多くの地図アプリで読める形）にする
String toGpx(
  String name, {
  List<MapPin> pins = const [],
  List<MapShape> shapes = const [],
  List<TrackPoint> track = const [],
}) {
  final b = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<gpx version="1.1" creator="Tsuzuri" xmlns="http://www.topografix.com/GPX/1/1">'
    '<metadata><name>${_x(name)}</name></metadata>',
  );
  for (final p in pins) {
    b.write(
      '<wpt lat="${p.point.latitude}" lon="${p.point.longitude}"><name>${_x(p.name)}</name>'
      '${p.note.isEmpty ? '' : '<desc>${_x(p.note)}</desc>'}</wpt>',
    );
  }
  for (final s in shapes) {
    b.write('<rte><name>${_x(s.name)}</name>');
    for (final p in [
      ...s.points,
      if (s.closed && s.points.isNotEmpty) s.points.first,
    ]) {
      b.write('<rtept lat="${p.latitude}" lon="${p.longitude}"/>');
    }
    b.write('</rte>');
  }
  if (track.isNotEmpty) {
    b.write('<trk><name>${_x(name)}</name><trkseg>');
    for (final t in track) {
      b.write(
        '<trkpt lat="${t.point.latitude}" lon="${t.point.longitude}"><time>${t.time.toUtc().toIso8601String()}</time></trkpt>',
      );
    }
    b.write('</trkseg></trk>');
  }
  b.write('</gpx>');
  return b.toString();
}

/// KML（Google マイマップ・Google Earth で読める形）にする
String toKml(
  String name, {
  List<MapPin> pins = const [],
  List<MapShape> shapes = const [],
}) {
  final b = StringBuffer(
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>${_x(name)}</name>',
  );
  for (final p in pins) {
    b.write(
      '<Placemark><name>${_x(p.name)}</name>'
      '${p.note.isEmpty ? '' : '<description>${_x(p.note)}</description>'}'
      '<Point><coordinates>${p.point.longitude},${p.point.latitude}</coordinates></Point></Placemark>',
    );
  }
  for (final s in shapes) {
    final pts = [
      ...s.points,
      if (s.closed && s.points.isNotEmpty) s.points.first,
    ].map((p) => '${p.longitude},${p.latitude}').join(' ');
    b.write(
      '<Placemark><name>${_x(s.name)}</name>'
      '${s.note.isEmpty ? '' : '<description>${_x(s.note)}</description>'}',
    );
    b.write(
      s.closed
          ? '<Polygon><outerBoundaryIs><LinearRing><coordinates>$pts</coordinates></LinearRing></outerBoundaryIs></Polygon>'
          : '<LineString><coordinates>$pts</coordinates></LineString>',
    );
    b.write('</Placemark>');
  }
  b.write('</Document></kml>');
  return b.toString();
}
