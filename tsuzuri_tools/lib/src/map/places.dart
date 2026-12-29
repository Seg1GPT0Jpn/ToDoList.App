/// 場所の検索（住所・施設名・駅・緯度経度・郵便番号）と、近くのスポット探し、スポットの情報
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// 地図上の場所（保存した場所・検索結果・近くのスポット）
class MapPin {
  const MapPin(
    this.name,
    this.point, {
    this.detail = '',
    this.note = '',
    this.tags = const {},
  });

  final String name;
  final LatLng point;

  /// 住所など（見分ける用）
  final String detail;

  /// 自分で書いたメモ
  final String note;

  /// OpenStreetMap の情報（営業時間・電話など）
  final Map<String, String> tags;

  MapPin copyWith({String? name, String? note}) => MapPin(
    name ?? this.name,
    point,
    detail: detail,
    note: note ?? this.note,
    tags: tags,
  );

  Map<String, dynamic> toJson() => {
    'n': name,
    'p': [point.latitude, point.longitude],
    if (detail.isNotEmpty) 'd': detail,
    if (note.isNotEmpty) 'm': note,
    if (tags.isNotEmpty) 't': tags,
  };

  static MapPin? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      final p = (j['p'] as List).cast<num>();
      return MapPin(
        j['n'] as String,
        LatLng(p[0].toDouble(), p[1].toDouble()),
        detail: j['d'] as String? ?? '',
        note: j['m'] as String? ?? '',
        tags: Map<String, String>.from(j['t'] as Map? ?? const {}),
      );
    } catch (_) {
      return null;
    }
  }

  /// 以前の形（名前\u0001緯度\u0001経度\u0001説明）から
  static MapPin? decodeLegacy(String s) {
    final p = s.split('\u0001');
    if (p.length < 3) return null;
    final lat = double.tryParse(p[1]), lon = double.tryParse(p[2]);
    if (lat == null || lon == null) return null;
    return MapPin(p[0], LatLng(lat, lon), detail: p.length > 3 ? p[3] : '');
  }

  bool samePlace(MapPin o) =>
      (o.point.latitude - point.latitude).abs() < 1e-5 &&
      (o.point.longitude - point.longitude).abs() < 1e-5;

  String get latLngText =>
      '${point.latitude.toStringAsFixed(6)},${point.longitude.toStringAsFixed(6)}';
}

/// 近くのスポットの種類（OpenStreetMap のタグ）
class SpotCategory {
  const SpotCategory(this.label, this.icon, this.filters);
  final String label;
  final IconData icon;

  /// Overpass の条件（例：'["shop"="convenience"]'）
  final List<String> filters;

  static const all = [
    SpotCategory('コンビニ', Icons.local_convenience_store, [
      '["shop"="convenience"]',
    ]),
    SpotCategory('カフェ', Icons.local_cafe, ['["amenity"="cafe"]']),
    SpotCategory('ごはん', Icons.restaurant, [
      '["amenity"="restaurant"]',
      '["amenity"="fast_food"]',
    ]),
    SpotCategory('駅', Icons.train, ['["railway"="station"]']),
    SpotCategory('バス停', Icons.directions_bus, ['["highway"="bus_stop"]']),
    SpotCategory('駐車場', Icons.local_parking, ['["amenity"="parking"]']),
    SpotCategory('駐輪場', Icons.pedal_bike, ['["amenity"="bicycle_parking"]']),
    SpotCategory('トイレ', Icons.wc, ['["amenity"="toilets"]']),
    SpotCategory('病院', Icons.local_hospital, [
      '["amenity"="hospital"]',
      '["amenity"="clinic"]',
    ]),
    SpotCategory('薬局', Icons.local_pharmacy, ['["amenity"="pharmacy"]']),
    SpotCategory('ATM・銀行', Icons.atm, [
      '["amenity"="atm"]',
      '["amenity"="bank"]',
    ]),
    SpotCategory('郵便局', Icons.local_post_office, ['["amenity"="post_office"]']),
    SpotCategory('図書館', Icons.local_library, ['["amenity"="library"]']),
    SpotCategory('本屋', Icons.menu_book, ['["shop"="books"]']),
    SpotCategory('公園', Icons.park, ['["leisure"="park"]']),
    SpotCategory('スーパー', Icons.shopping_cart, ['["shop"="supermarket"]']),
    SpotCategory('ガソリン', Icons.local_gas_station, ['["amenity"="fuel"]']),
    SpotCategory('避難所', Icons.night_shelter, [
      '["emergency"="assembly_point"]',
      '["amenity"="shelter"]',
    ]),
  ];
}

/// 文字から緯度経度を読む（「35.68, 139.76」「35.68 139.76」）
LatLng? parseLatLng(String s) {
  final m = RegExp(
    r'^\s*(-?\d{1,2}(?:\.\d+)?)\s*[,，\s]\s*(-?\d{1,3}(?:\.\d+)?)\s*$',
  ).firstMatch(s);
  if (m == null) return null;
  final lat = double.parse(m[1]!), lon = double.parse(m[2]!);
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  return LatLng(lat, lon);
}

/// 郵便番号（123-4567 / 1234567 / 〒123-4567）
String? parseZip(String s) {
  final m = RegExp(r'^\s*〒?\s*(\d{3})[-－ー]?(\d{4})\s*$').firstMatch(s);
  return m == null ? null : '${m[1]}${m[2]}';
}

class MapSearch {
  MapSearch({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _timeout = Duration(seconds: 12);

  /// 住所・施設名・駅・緯度経度・郵便番号で探す
  Future<List<MapPin>> search(String q, {LatLng? near}) async {
    final ll = parseLatLng(q);
    if (ll != null) {
      return [MapPin('${ll.latitude}, ${ll.longitude}', ll, detail: '緯度・経度')];
    }
    final zip = parseZip(q);
    if (zip != null) {
      final addr = await _zip(zip);
      if (addr != null) {
        final hits = await _gsi(addr);
        return [
          for (final h in hits.take(1))
            MapPin(
              '〒${zip.substring(0, 3)}-${zip.substring(3)}',
              h.point,
              detail: addr,
            ),
        ];
      }
      return const [];
    }
    final out = <MapPin>[...await _gsi(q)];
    out.addAll(await _nominatim(q, near: near));
    // 近い順（今見ている場所があれば）
    if (near != null) {
      const d = Distance();
      out.sort((a, b) => d(near, a.point).compareTo(d(near, b.point)));
    }
    return out;
  }

  Future<String?> _zip(String zip) async {
    try {
      final r = await _client
          .get(
            Uri.https('zipcloud.ibsnet.co.jp', '/api/search', {'zipcode': zip}),
          )
          .timeout(_timeout);
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final res = j['results'] as List?;
      if (res == null || res.isEmpty) return null;
      final a = res.first as Map;
      return '${a['address1']}${a['address2']}${a['address3']}';
    } catch (_) {
      return null;
    }
  }

  Future<List<MapPin>> _gsi(String q) async {
    try {
      final r = await _client
          .get(
            Uri.https('msearch.gsi.go.jp', '/address-search/AddressSearch', {
              'q': q,
            }),
          )
          .timeout(_timeout);
      if (r.statusCode != 200) return const [];
      return [
        for (final f in (jsonDecode(utf8.decode(r.bodyBytes)) as List).take(6))
          MapPin(
            f['properties']['title'] as String,
            LatLng(
              ((f['geometry']['coordinates'] as List)[1] as num).toDouble(),
              ((f['geometry']['coordinates'] as List)[0] as num).toDouble(),
            ),
            detail: '住所',
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<List<MapPin>> _nominatim(String q, {LatLng? near}) async {
    try {
      final r = await _client
          .get(
            Uri.https('nominatim.openstreetmap.org', '/search', {
              'q': q,
              'format': 'jsonv2',
              'limit': '10',
              'accept-language': 'ja',
              'extratags': '1',
              if (near != null)
                'viewbox':
                    '${near.longitude - 0.5},${near.latitude + 0.5},${near.longitude + 0.5},${near.latitude - 0.5}',
            }),
            headers: const {'User-Agent': 'TsuzuriTools/1.0'},
          )
          .timeout(_timeout);
      if (r.statusCode != 200) return const [];
      return [
        for (final f in jsonDecode(utf8.decode(r.bodyBytes)) as List)
          MapPin(
            ((f['name'] as String?)?.trim().isNotEmpty ?? false)
                ? (f['name'] as String).trim()
                : (f['display_name'] as String? ?? '').split(',').first,
            LatLng(
              double.parse(f['lat'] as String),
              double.parse(f['lon'] as String),
            ),
            detail: f['display_name'] as String? ?? '',
            tags: {
              for (final e in ((f['extratags'] as Map?) ?? const {}).entries)
                if (e.value is String) '${e.key}': e.value as String,
            },
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// 地図の中心のまわり（[radius] m）の、[cat] のスポット（近い順）
  Future<List<MapPin>> nearby(
    SpotCategory cat,
    LatLng center, {
    int radius = 1500,
  }) async {
    final around = '(around:$radius,${center.latitude},${center.longitude})';
    final query =
        '[out:json][timeout:20];('
        '${[for (final f in cat.filters) 'nwr$f$around;'].join()}'
        ');out center 60;';
    final r = await _client
        .post(
          Uri.https('overpass-api.de', '/api/interpreter'),
          headers: const {'User-Agent': 'TsuzuriTools/1.0'},
          body: {'data': query},
        )
        .timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw StateError('overpass ${r.statusCode}');
    final els =
        (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['elements'] as List;
    const d = Distance();
    final out = <MapPin>[];
    for (final e in els) {
      final lat = (e['lat'] ?? e['center']?['lat']) as num?;
      final lon = (e['lon'] ?? e['center']?['lon']) as num?;
      if (lat == null || lon == null) continue;
      final tags = Map<String, String>.from(
        ((e['tags'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')),
      );
      final name =
          tags['name:ja'] ?? tags['name'] ?? tags['brand'] ?? cat.label;
      out.add(
        MapPin(
          name,
          LatLng(lat.toDouble(), lon.toDouble()),
          detail: cat.label,
          tags: tags,
        ),
      );
    }
    out.sort((a, b) => d(center, a.point).compareTo(d(center, b.point)));
    return out;
  }

  /// 緯度経度から住所を調べる（地図を長押ししたとき）
  Future<String?> reverse(LatLng p) async {
    try {
      final r = await _client
          .get(
            Uri.https('nominatim.openstreetmap.org', '/reverse', {
              'lat': '${p.latitude}',
              'lon': '${p.longitude}',
              'format': 'jsonv2',
              'zoom': '18',
              'accept-language': 'ja',
            }),
            headers: const {'User-Agent': 'TsuzuriTools/1.0'},
          )
          .timeout(_timeout);
      if (r.statusCode != 200) return null;
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
      final a = (j['address'] as Map?) ?? const {};
      // 日本の住所の順（都道府県 → 市区町村 → 町名）にならべる
      final parts = [
        a['province'] ?? a['state'],
        a['city'] ?? a['town'] ?? a['village'],
        a['city_district'] ?? a['suburb'],
        a['quarter'] ?? a['neighbourhood'],
      ].whereType<String>().toList();
      if (parts.isEmpty) return j['display_name'] as String?;
      return parts.join();
    } catch (_) {
      return null;
    }
  }
}

/// スポットの情報を、読みやすい行にする（営業時間・電話・ウェブ・住所など）
List<(IconData, String, String)> spotFacts(Map<String, String> t) {
  final out = <(IconData, String, String)>[];
  void add(IconData i, String label, String? v) {
    if (v != null && v.trim().isNotEmpty) out.add((i, label, v.trim()));
  }

  final addr = [
    t['addr:province'],
    t['addr:city'],
    t['addr:quarter'],
    t['addr:neighbourhood'],
    t['addr:block_number'],
    t['addr:housenumber'],
  ].whereType<String>().join();
  add(
    Icons.schedule,
    '営業時間',
    t['opening_hours'] == null ? null : openingHoursJa(t['opening_hours']!),
  );
  add(Icons.phone, '電話', t['phone'] ?? t['contact:phone']);
  add(Icons.language, 'ウェブ', t['website'] ?? t['contact:website']);
  add(Icons.place, '住所', addr.isEmpty ? null : addr);
  add(Icons.accessible, '車いす', switch (t['wheelchair']) {
    'yes' => '利用できる',
    'limited' => '一部利用できる',
    'no' => '利用できない',
    _ => null,
  });
  add(Icons.wifi, 'Wi-Fi', switch (t['internet_access']) {
    'wlan' || 'yes' => 'あり',
    'no' => 'なし',
    _ => null,
  });
  add(Icons.smoke_free, 'たばこ', switch (t['smoking']) {
    'no' => '禁煙',
    'yes' => '喫煙できる',
    'separated' || 'isolated' => '分煙',
    _ => null,
  });
  add(Icons.directions_car, '駐車場の台数', t['capacity']);
  add(Icons.layers, '階', t['level']);
  add(Icons.info_outline, '説明', t['description']);
  return out;
}

/// opening_hours を日本語に（よくある形だけ。読めないときはそのまま）
String openingHoursJa(String s) {
  if (s.trim() == '24/7') return '24時間営業';
  const days = {
    'Mo': '月',
    'Tu': '火',
    'We': '水',
    'Th': '木',
    'Fr': '金',
    'Sa': '土',
    'Su': '日',
    'PH': '祝',
  };
  var r = s;
  days.forEach((k, v) => r = r.replaceAll(k, v));
  return r.replaceAll(';', '／').replaceAll('off', '休み').replaceAll(',', '・');
}
