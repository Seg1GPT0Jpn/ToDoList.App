/// 地図の種類・重ねる情報・タイルの読みこみ（見た場所はためておき、オフラインでも出す）・範囲の保存
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tile_store.dart';

/// 地図の種類
enum MapStyle {
  osm(
    '標準',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    '© OpenStreetMap contributors',
    19,
  ),
  gsi(
    '地理院地図',
    'https://cyberjapandata.gsi.go.jp/xyz/std/{z}/{x}/{y}.png',
    '国土地理院',
    18,
    saveable: true,
  ),
  pale(
    '淡色',
    'https://cyberjapandata.gsi.go.jp/xyz/pale/{z}/{x}/{y}.png',
    '国土地理院',
    18,
    saveable: true,
  ),
  photo(
    '航空写真',
    'https://cyberjapandata.gsi.go.jp/xyz/seamlessphoto/{z}/{x}/{y}.jpg',
    '国土地理院（全国最新写真）',
    18,
    saveable: true,
  ),
  topo(
    '地形',
    'https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png',
    '© OpenStreetMap contributors, SRTM | © OpenTopoMap (CC-BY-SA)',
    17,
  ),
  dark(
    'ダーク',
    'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
    '© OpenStreetMap contributors © CARTO',
    20,
  );

  const MapStyle(
    this.label,
    this.url,
    this.credit,
    this.maxZoom, {
    this.saveable = false,
  });
  final String label;
  final String url;
  final String credit;
  final int maxZoom;

  /// 範囲をまとめて保存してよい地図（国土地理院のタイル）。
  /// OpenStreetMap などは、まとめてダウンロードすることが利用規則で禁じられている
  final bool saveable;
}

/// 地図に重ねる情報
enum MapOverlay {
  rail(
    '鉄道の路線',
    'https://{s}.tiles.openrailwaymap.org/standard/{z}/{x}/{y}.png',
    '© OpenRailwayMap',
    19,
  ),
  relief(
    '起伏（陰影）',
    'https://cyberjapandata.gsi.go.jp/xyz/hillshademap/{z}/{x}/{y}.png',
    '国土地理院',
    16,
  );

  const MapOverlay(this.label, this.url, this.credit, this.maxZoom);
  final String label;
  final String url;
  final String credit;
  final int maxZoom;
}

const _subdomains = ['a', 'b', 'c'];

String tileUrl(String template, int z, int x, int y) => template
    .replaceAll('{s}', _subdomains[(x + y) % 3])
    .replaceAll('{z}', '$z')
    .replaceAll('{x}', '$x')
    .replaceAll('{y}', '$y');

/// 緯度経度 → タイルの番号
(int, int) tileOf(LatLng p, int z) {
  final n = 1 << z;
  final lat = p.latitude.clamp(-85.0511, 85.0511) * math.pi / 180;
  final x = ((p.longitude + 180) / 360 * n).floor().clamp(0, n - 1);
  final y =
      ((1 - math.log(math.tan(lat) + 1 / math.cos(lat)) / math.pi) / 2 * n)
          .floor()
          .clamp(0, n - 1);
  return (x, y);
}

/// 範囲と拡大率の範囲に入るタイル
Iterable<(int, int, int)> tilesIn(LatLngBounds b, int minZ, int maxZ) sync* {
  for (var z = minZ; z <= maxZ; z++) {
    final (x1, y1) = tileOf(b.northWest, z);
    final (x2, y2) = tileOf(b.southEast, z);
    for (var x = math.min(x1, x2); x <= math.max(x1, x2); x++) {
      for (var y = math.min(y1, y2); y <= math.max(y1, y2); y++) {
        yield (z, x, y);
      }
    }
  }
}

int tileCount(LatLngBounds b, int minZ, int maxZ) {
  var n = 0;
  for (var z = minZ; z <= maxZ; z++) {
    final (x1, y1) = tileOf(b.northWest, z);
    final (x2, y2) = tileOf(b.southEast, z);
    n += ((x2 - x1).abs() + 1) * ((y2 - y1).abs() + 1);
  }
  return n;
}

/// ネットにつながっているか（タイルの読みこみの成否から推しはかる）
class MapNetwork {
  MapNetwork._();

  /// 最後に読みこみに失敗してからの時刻（成功したら null）
  static final ValueNotifier<bool> offline = ValueNotifier(false);
}

/// 見た地図はためておき、ネットがなければためたものを出す
class CachedTileProvider extends TileProvider {
  CachedTileProvider(
    this.name,
    this.template, {
    TileStore? store,
    http.Client? client,
  }) : store = store ?? TileStore.shared,
       client = client ?? _client;

  static final _client = http.Client();

  /// ためる場所の名前（地図の種類ごと）
  final String name;
  final String template;
  final TileStore store;
  final http.Client client;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final c = coordinates;
    return _TileImage(
      key: '$name/${c.z}/${c.x}/${c.y}',
      url: tileUrl(template, c.z, c.x, c.y),
      provider: this,
    );
  }

  /// ためた数（多くなりすぎたら消す）
  static int _seenWrites = 0;

  Future<Uint8List> load(String key, String url) async {
    final hit = await store.get(key);
    if (hit != null) return hit;
    final http.Response r;
    try {
      r = await client
          .get(
            Uri.parse(url),
            headers: const {'User-Agent': 'TsuzuriTools/1.0'},
          )
          .timeout(const Duration(seconds: 12));
    } catch (_) {
      MapNetwork.offline.value = true;
      rethrow;
    }
    if (r.statusCode != 200 || r.bodyBytes.isEmpty) {
      throw StateError('tile ${r.statusCode}');
    }
    MapNetwork.offline.value = false;
    unawaited(store.put(key, r.bodyBytes, area: false));
    if (++_seenWrites > 6000) {
      _seenWrites = 0;
      unawaited(store.clear(area: false));
    }
    return r.bodyBytes;
  }
}

@immutable
class _TileImage extends ImageProvider<_TileImage> {
  const _TileImage({
    required this.key,
    required this.url,
    required this.provider,
  });

  final String key;
  final String url;
  final CachedTileProvider provider;

  @override
  Future<_TileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_TileImage key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(
        codec: _codec(decode),
        scale: 1,
        debugLabel: url,
      );

  Future<ui.Codec> _codec(ImageDecoderCallback decode) async {
    final bytes = await provider.load(key, url);
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) => other is _TileImage && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// 保存した範囲
class SavedArea {
  SavedArea({
    required this.id,
    required this.name,
    required this.style,
    required this.bounds,
    required this.minZoom,
    required this.maxZoom,
    required this.tiles,
    required this.saved,
  });

  final String id;
  String name;
  final MapStyle style;
  final LatLngBounds bounds;
  final int minZoom;
  final int maxZoom;
  final int tiles;
  final DateTime saved;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'style': style.name,
    'b': [bounds.south, bounds.west, bounds.north, bounds.east],
    'z': [minZoom, maxZoom],
    'n': tiles,
    't': saved.millisecondsSinceEpoch,
  };

  static SavedArea? fromJson(Map<String, dynamic> j) {
    try {
      final b = (j['b'] as List).cast<num>();
      final z = (j['z'] as List).cast<num>();
      return SavedArea(
        id: j['id'] as String,
        name: j['name'] as String,
        style: MapStyle.values.firstWhere((s) => s.name == j['style']),
        bounds: LatLngBounds(
          LatLng(b[0].toDouble(), b[1].toDouble()),
          LatLng(b[2].toDouble(), b[3].toDouble()),
        ),
        minZoom: z[0].toInt(),
        maxZoom: z[1].toInt(),
        tiles: (j['n'] as num).toInt(),
        saved: DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt()),
      );
    } catch (_) {
      return null;
    }
  }

  bool contains(LatLng p) => bounds.contains(p);
}

/// 範囲の保存（ダウンロード）
class OfflineAreas {
  OfflineAreas({TileStore? store, http.Client? client})
    : store = store ?? TileStore.shared,
      client = client ?? http.Client();

  final TileStore store;
  final http.Client client;

  static const _key = 'tools_map_areas';

  /// 1つの範囲で保存できるタイルの数（国土地理院の負担にならないように）
  static const maxTiles = 3000;

  Future<List<SavedArea>> list() async {
    final p = await SharedPreferences.getInstance();
    return [
      for (final s in p.getStringList(_key) ?? const <String>[])
        ?SavedArea.fromJson(jsonDecode(s) as Map<String, dynamic>),
    ];
  }

  Future<void> _write(List<SavedArea> areas) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_key, [
      for (final a in areas) jsonEncode(a.toJson()),
    ]);
  }

  /// 保存する。[progress] は（できた数, 全部）。[cancelled] が true になったら止める
  Future<SavedArea?> save({
    required String name,
    required MapStyle style,
    required LatLngBounds bounds,
    required int minZoom,
    required int maxZoom,
    void Function(int done, int total)? progress,
    bool Function()? cancelled,
  }) async {
    final all = tilesIn(bounds, minZoom, maxZoom).toList();
    if (all.length > maxTiles) throw StateError('too many tiles');
    var done = 0;
    var failed = 0;
    // 2つずつ取りに行く（つづけざまに大量には取らない）
    for (var i = 0; i < all.length; i += 2) {
      if (cancelled?.call() ?? false) return null;
      await Future.wait([
        for (final (z, x, y) in all.skip(i).take(2))
          () async {
            final key = '${style.name}/$z/$x/$y';
            try {
              final have = await store.get(key);
              final bytes =
                  have ??
                  (await client
                          .get(Uri.parse(tileUrl(style.url, z, x, y)))
                          .timeout(const Duration(seconds: 15)))
                      .bodyBytes;
              if (bytes.isEmpty) throw StateError('empty');
              await store.put(key, bytes, area: true);
            } catch (_) {
              failed++;
            }
            progress?.call(++done, all.length);
          }(),
      ]);
    }
    if (failed > all.length ~/ 3) throw StateError('download failed');
    final area = SavedArea(
      id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
      name: name,
      style: style,
      bounds: bounds,
      minZoom: minZoom,
      maxZoom: maxZoom,
      tiles: all.length,
      saved: DateTime.now(),
    );
    await _write([...await list(), area]);
    return area;
  }

  Future<void> delete(SavedArea a) async {
    final rest = [
      for (final x in await list())
        if (x.id != a.id) x,
    ];
    await _write(rest);
    // ほかの保存した範囲と重なるタイルは残す
    for (final (z, x, y) in tilesIn(a.bounds, a.minZoom, a.maxZoom)) {
      final keep = rest.any(
        (r) =>
            r.style == a.style &&
            z >= r.minZoom &&
            z <= r.maxZoom &&
            r.bounds.isOverlapping(a.bounds),
      );
      if (!keep) await store.remove('${a.style.name}/$z/$x/$y', area: true);
    }
  }

  /// 見た地図のためたものを消す
  Future<void> clearSeen() => store.clear(area: false);
}
