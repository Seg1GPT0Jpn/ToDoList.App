import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart';

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('タイルの番号と、範囲のタイル数', () {
    expect(tileOf(const LatLng(35.6812, 139.7671), 16), (58211, 25806));
    final b = LatLngBounds(
      const LatLng(35.67, 139.75),
      const LatLng(35.69, 139.78),
    );
    expect(tileCount(b, 14, 16), tilesIn(b, 14, 16).length);
  });

  test('見た地図はためておき、ネットがないときはためたものを出す', () async {
    final store = MemoryTileStore();
    var online = true;
    final p = CachedTileProvider(
      'osm',
      'https://t/{z}/{x}/{y}.png',
      store: store,
      client: MockClient((r) async {
        if (!online) throw Exception('offline');
        return http.Response.bytes(Uint8List.fromList([1, 2, 3]), 200);
      }),
    );
    expect(await p.load('osm/1/2/3', 'https://t/1/2/3.png'), [1, 2, 3]);
    await Future<void>.delayed(Duration.zero);
    expect(store.seen.keys, ['osm/1/2/3']);
    online = false;
    expect(await p.load('osm/1/2/3', 'https://t/1/2/3.png'), [1, 2, 3]);
    await expectLater(
      p.load('osm/9/9/9', 'https://t/9/9/9.png'),
      throwsA(anything),
    );
    expect(MapNetwork.offline.value, isTrue);
  });

  test('範囲を保存し、消すと重ならないタイルだけ消える', () async {
    final store = MemoryTileStore();
    final areas = OfflineAreas(
      store: store,
      client: MockClient(
        (_) async => http.Response.bytes(Uint8List.fromList([7]), 200),
      ),
    );
    final b = LatLngBounds(
      const LatLng(35.680, 139.760),
      const LatLng(35.684, 139.766),
    );
    final a = await areas.save(
      name: '東京駅',
      style: MapStyle.pale,
      bounds: b,
      minZoom: 15,
      maxZoom: 16,
    );
    expect(a!.tiles, tileCount(b, 15, 16));
    expect(store.area.length, a.tiles);
    expect((await areas.list()).single.name, '東京駅');
    await areas.delete(a);
    expect(store.area, isEmpty);
    expect(await areas.list(), isEmpty);
  });

  test('緯度経度・郵便番号の読み取りと、営業時間の日本語', () {
    expect(parseLatLng('35.68, 139.76'), const LatLng(35.68, 139.76));
    expect(parseLatLng('35.68 139.76'), const LatLng(35.68, 139.76));
    expect(parseLatLng('東京'), isNull);
    expect(parseZip('〒100-0005'), '1000005');
    expect(parseZip('1000005'), '1000005');
    expect(
      openingHoursJa('Mo-Fr 09:00-18:00; Sa off'),
      '月-金 09:00-18:00／ 土 休み',
    );
    expect(openingHoursJa('24/7'), '24時間営業');
  });

  test('郵便番号で探すと住所から場所を出す', () async {
    final s = MapSearch(
      client: MockClient((r) async {
        if (r.url.host == 'zipcloud.ibsnet.co.jp') {
          return _json({
            'results': [
              {'address1': '東京都', 'address2': '千代田区', 'address3': '丸の内'},
            ],
          });
        }
        if (r.url.host == 'msearch.gsi.go.jp') {
          expect(r.url.queryParameters['q'], '東京都千代田区丸の内');
          return _json([
            {
              'geometry': {
                'coordinates': [139.76, 35.68],
              },
              'properties': {'title': '東京都千代田区丸の内'},
            },
          ]);
        }
        return _json([]);
      }),
    );
    final r = await s.search('100-0005');
    expect(r.single.name, '〒100-0005');
    expect(r.single.point, const LatLng(35.68, 139.76));
  });

  test('近くのスポットを近い順に出す', () async {
    final s = MapSearch(
      client: MockClient((r) async {
        expect(r.body, contains('shop%22%3D%22convenience'));
        return _json({
          'elements': [
            {
              'type': 'node',
              'lat': 35.70,
              'lon': 139.77,
              'tags': {'name': '遠い店'},
            },
            {
              'type': 'way',
              'center': {'lat': 35.682, 'lon': 139.767},
              'tags': {'name': '近い店', 'opening_hours': '24/7'},
            },
          ],
        });
      }),
    );
    final r = await s.nearby(
      SpotCategory.all.first,
      const LatLng(35.6812, 139.7671),
    );
    expect(r.map((p) => p.name), ['近い店', '遠い店']);
    expect(spotFacts(r.first.tags).first.$3, '24時間営業');
  });

  test('道順を読み取り、曲がるところを日本語にする', () async {
    final rf = RouteFinder(
      client: MockClient((r) async {
        expect(
          r.url.path,
          startsWith('/routed-car/route/v1/driving/139.0,35.0;139.1,35.1'),
        );
        expect(r.url.queryParameters['exclude'], 'toll');
        return _json({
          'code': 'Ok',
          'routes': [
            {
              'distance': 1530.0,
              'duration': 420.0,
              'geometry': {
                'coordinates': [
                  [139.0, 35.0],
                  [139.05, 35.05],
                  [139.1, 35.1],
                ],
              },
              'legs': [
                {
                  'steps': [
                    {
                      'distance': 800.0,
                      'name': '中央通り',
                      'maneuver': {
                        'type': 'depart',
                        'location': [139.0, 35.0],
                      },
                    },
                    {
                      'distance': 730.0,
                      'name': '国道1号',
                      'maneuver': {
                        'type': 'turn',
                        'modifier': 'right',
                        'location': [139.05, 35.05],
                      },
                    },
                    {
                      'distance': 0.0,
                      'name': '',
                      'maneuver': {
                        'type': 'arrive',
                        'location': [139.1, 35.1],
                      },
                    },
                  ],
                },
              ],
            },
          ],
        });
      }),
    );
    final r = await rf.route(
      [const LatLng(35.0, 139.0), const LatLng(35.1, 139.1)],
      TravelMode.car,
      options: const RouteOptions(avoidToll: true),
    );
    expect(r.single.steps.map((s) => s.text), [
      '中央通り を進みます',
      '右に曲がります（国道1号）',
      '目的地に着きます',
    ]);
    expect(formatDistance(r.single.distance), '1.5 km');
    expect(formatDuration(r.single.duration), '7分');
    expect(
      distanceToLine(const LatLng(35.05, 139.05), r.single.line),
      lessThan(1),
    );
    expect(
      polygonArea(const [
        LatLng(0, 0),
        LatLng(0, 0.001),
        LatLng(0.001, 0.001),
        LatLng(0.001, 0),
      ]),
      closeTo(12364, 100),
    );
  });

  test('リスト・自宅・駐車位置・タイムライン（自動で消す）・書き出し', () async {
    final lib = await MapLibrary.open();
    expect(lib.lists.map((l) => l.name), ['お気に入り', '行きたい場所']);
    final p = MapPin('東京駅', const LatLng(35.68, 139.76), note: '丸の内口');
    await lib.addTo(lib.lists[1], p);
    await lib.setHome(p);
    expect((await MapLibrary.open()).lists[1].pins.single.note, '丸の内口');
    expect(lib.home!.name, '自宅');
    expect(await lib.record(const LatLng(35, 139)), isFalse);
    await lib.setTracking(true);
    final old = DateTime.now().subtract(const Duration(days: 100));
    await lib.record(const LatLng(35, 139), at: old);
    await lib.record(const LatLng(35.0001, 139));
    await lib.record(const LatLng(35.00011, 139));
    await lib.record(const LatLng(35.01, 139));
    // 100日前のものは消え、近すぎる点（1m）は入らない
    expect(lib.track, hasLength(2));
    expect(toGpx('x', pins: [p], track: lib.track), contains('<trkpt'));
    expect(
      toKml('x', pins: [p]),
      contains('<coordinates>139.76,35.68</coordinates>'),
    );
    await lib.deleteTrack();
    expect(lib.track, isEmpty);
  });

  testWidgets('地図：探した場所をリストに保存し、距離を測れる', (t) async {
    TileStore.shared = MemoryTileStore();
    final search = MapSearch(
      client: MockClient((r) async {
        if (r.url.host == 'msearch.gsi.go.jp') {
          return _json([
            {
              'geometry': {
                'coordinates': [139.7671, 35.6812],
              },
              'properties': {'title': '東京都千代田区丸の内一丁目'},
            },
          ]);
        }
        return _json([]);
      }),
    );
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(
      MaterialApp(home: MapToolPage(search: search, showTiles: false)),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('map-search')), '丸の内');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.text('東京都千代田区丸の内一丁目'), findsWidgets);
    await t.tap(find.byKey(const ValueKey('map-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('save-to-want')));
    await t.pumpAndSettle();
    final lib = await MapLibrary.open();
    expect(lib.lists[1].pins.single.name, '東京都千代田区丸の内一丁目');
    // 距離を測る
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('map-menu')));
    await t.pumpAndSettle();
    await t.tap(find.text('距離を測る・線を引く'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(100, 300));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(300, 300));
    await t.pumpAndSettle();
    expect(find.textContaining('長さ'), findsOneWidget);
  });
}
