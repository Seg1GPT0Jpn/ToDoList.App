import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'locate.dart';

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
  ),
  photo(
    '航空写真',
    'https://cyberjapandata.gsi.go.jp/xyz/seamlessphoto/{z}/{x}/{y}.jpg',
    '国土地理院（全国最新写真）',
    18,
  );

  const MapStyle(this.label, this.url, this.credit, this.maxZoom);
  final String label;
  final String url;
  final String credit;
  final int maxZoom;
}

/// 地図上の場所（保存したピン・検索結果）
class MapPin {
  const MapPin(this.name, this.point, {this.detail = ''});
  final String name;
  final LatLng point;
  final String detail;

  String encode() =>
      '$name\u0001${point.latitude}\u0001${point.longitude}\u0001$detail';

  static MapPin? decode(String s) {
    final p = s.split('\u0001');
    if (p.length < 3) return null;
    final lat = double.tryParse(p[1]), lon = double.tryParse(p[2]);
    if (lat == null || lon == null) return null;
    return MapPin(p[0], LatLng(lat, lon), detail: p.length > 3 ? p[3] : '');
  }
}

/// 住所・施設名から場所を探す（国土地理院の地名検索 → OpenStreetMap の Nominatim）
class MapSearch {
  MapSearch({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Future<List<MapPin>> search(String q) async {
    final out = <MapPin>[];
    try {
      final r = await _client
          .get(
            Uri.https('msearch.gsi.go.jp', '/address-search/AddressSearch', {
              'q': q,
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        for (final f in (jsonDecode(utf8.decode(r.bodyBytes)) as List).take(
          5,
        )) {
          final c = f['geometry']['coordinates'] as List;
          out.add(
            MapPin(
              f['properties']['title'] as String,
              LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
              detail: '住所',
            ),
          );
        }
      }
    } catch (_) {}
    try {
      final r = await _client
          .get(
            Uri.https('nominatim.openstreetmap.org', '/search', {
              'q': q,
              'format': 'jsonv2',
              'limit': '8',
              'accept-language': 'ja',
            }),
            headers: const {'User-Agent': 'TsuzuriTools/1.0'},
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        for (final f in jsonDecode(utf8.decode(r.bodyBytes)) as List) {
          final name = (f['name'] as String?)?.trim();
          final full = f['display_name'] as String? ?? '';
          out.add(
            MapPin(
              name == null || name.isEmpty ? full.split(',').first : name,
              LatLng(
                double.parse(f['lat'] as String),
                double.parse(f['lon'] as String),
              ),
              detail: full,
            ),
          );
        }
      }
    } catch (_) {}
    return out;
  }
}

/// 地図（場所を探す・現在地・ピンを保存・Google マップで道順）
class MapToolPage extends StatefulWidget {
  const MapToolPage({super.key, this.search, this.showTiles = true});

  final MapSearch? search;

  /// テストでは地図の画像を読まない
  final bool showTiles;

  @override
  State<MapToolPage> createState() => _MapToolPageState();
}

class _MapToolPageState extends State<MapToolPage> {
  static const _pinsKey = 'tools_map_pins';
  static const _styleKey = 'tools_map_style';
  static const _tokyoStation = LatLng(35.6812, 139.7671);

  late final MapSearch _search = widget.search ?? MapSearch();
  final _map = MapController();
  final _q = TextEditingController();
  MapStyle _style = MapStyle.osm;
  List<MapPin> _pins = [];
  List<MapPin>? _hits;
  MapPin? _focus;
  LatLng? _here;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      setState(() {
        _pins = [
          for (final s in p.getStringList(_pinsKey) ?? const <String>[])
            ?MapPin.decode(s),
        ];
        _style = MapStyle.values.firstWhere(
          (s) => s.name == p.getString(_styleKey),
          orElse: () => MapStyle.osm,
        );
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_pinsKey, [for (final x in _pins) x.encode()]);
      await p.setString(_styleKey, _style.name);
    } catch (_) {}
  }

  Future<void> _doSearch() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final r = await _search.search(q);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _hits = r;
    });
    if (r.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('見つかりませんでした。ちがう書き方でためしてください。')),
      );
    } else if (r.length == 1) {
      _go(r.first);
    }
  }

  void _go(MapPin p) {
    setState(() {
      _focus = p;
      _hits = null;
    });
    _map.move(p.point, 16);
    _showPin(p);
  }

  Future<void> _locate() async {
    try {
      final (lat, lon) = await currentPosition();
      if (!mounted) return;
      setState(() => _here = LatLng(lat, lon));
      _map.move(_here!, 16);
    } on LocateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  bool _saved(MapPin p) => _pins.any(
    (x) =>
        (x.point.latitude - p.point.latitude).abs() < 1e-5 &&
        (x.point.longitude - p.point.longitude).abs() < 1e-5,
  );

  Future<void> _savePin(MapPin p) async {
    final ctrl = TextEditingController(text: p.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('この場所を保存'),
        content: TextField(
          key: const ValueKey('map-pin-name'),
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: '名前（例：家、塾、駅前の本屋）'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('やめる'),
          ),
          TextButton(
            key: const ValueKey('map-pin-save'),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    setState(() => _pins.add(MapPin(name.trim(), p.point, detail: p.detail)));
    _save();
  }

  Future<void> _open(Uri u) async {
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _showPin(MapPin p) {
    final ll =
        '${p.point.latitude.toStringAsFixed(6)},${p.point.longitude.toStringAsFixed(6)}';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name, style: Theme.of(ctx).textTheme.titleLarge),
              if (p.detail.isNotEmpty)
                Text(
                  p.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              Text(ll, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _open(
                      Uri.https('www.google.com', '/maps/dir/', {
                        'api': '1',
                        'destination': ll,
                      }),
                    ),
                    icon: const Icon(Icons.directions),
                    label: const Text('道順（Google マップ）'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _open(
                      Uri.https('www.google.com', '/maps/search/', {
                        'api': '1',
                        'query': ll,
                      }),
                    ),
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Google マップで開く'),
                  ),
                  if (!_saved(p))
                    OutlinedButton.icon(
                      key: const ValueKey('map-save'),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _savePin(p);
                      },
                      icon: const Icon(Icons.bookmark_add_outlined),
                      label: const Text('保存'),
                    )
                  else
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(
                          () => _pins.removeWhere(
                            (x) =>
                                (x.point.latitude - p.point.latitude).abs() <
                                    1e-5 &&
                                (x.point.longitude - p.point.longitude).abs() <
                                    1e-5,
                          ),
                        );
                        _save();
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.bookmark_remove_outlined),
                      label: const Text('保存をやめる'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: ll));
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.copy),
                    label: const Text('緯度・経度をコピー'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSaved() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: _pins.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Text('まだ保存した場所はありません。地図を長押しするか、場所を探して「保存」を押すと登録できます。'),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final p in _pins)
                    ListTile(
                      leading: const Icon(Icons.place),
                      title: Text(p.name),
                      subtitle: p.detail.isEmpty
                          ? null
                          : Text(
                              p.detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                      onTap: () {
                        Navigator.pop(ctx);
                        _go(p);
                      },
                    ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Marker pin(LatLng p, Color c, IconData icon, {VoidCallback? onTap}) =>
        Marker(
          point: p,
          width: 40,
          height: 40,
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: onTap,
            child: Icon(
              icon,
              color: c,
              size: 40,
              shadows: const [Shadow(blurRadius: 4, color: Colors.black38)],
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(
        title: const Text('地図'),
        actions: [
          IconButton(
            key: const ValueKey('map-saved'),
            tooltip: '保存した場所',
            onPressed: _showSaved,
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          PopupMenuButton<MapStyle>(
            tooltip: '地図の種類',
            icon: const Icon(Icons.layers_outlined),
            initialValue: _style,
            onSelected: (s) {
              setState(() => _style = s);
              _save();
            },
            itemBuilder: (_) => [
              for (final s in MapStyle.values)
                PopupMenuItem(value: s, child: Text(s.label)),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _tokyoStation,
              initialZoom: 13,
              maxZoom: _style.maxZoom.toDouble(),
              onLongPress: (_, p) => _showPin(MapPin('選んだ場所', p)),
            ),
            children: [
              if (widget.showTiles)
                TileLayer(
                  urlTemplate: _style.url,
                  userAgentPackageName: 'app.tsuzuri.tools',
                  maxNativeZoom: _style.maxZoom,
                ),
              MarkerLayer(
                markers: [
                  for (final p in _pins)
                    pin(
                      p.point,
                      const Color(0xFFE53935),
                      Icons.place,
                      onTap: () => _showPin(p),
                    ),
                  if (_focus != null && !_saved(_focus!))
                    pin(
                      _focus!.point,
                      cs.primary,
                      Icons.location_on,
                      onTap: () => _showPin(_focus!),
                    ),
                  if (_here != null)
                    Marker(
                      point: _here!,
                      width: 22,
                      height: 22,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E88E5),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(blurRadius: 4, color: Colors.black26),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Container(
                  margin: const EdgeInsets.all(4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  color: const Color(0xCCFFFFFF),
                  child: Text(
                    _style.credit,
                    style: const TextStyle(fontSize: 10, color: Colors.black87),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: Column(
              children: [
                Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(28),
                  color: cs.surface,
                  child: TextField(
                    key: const ValueKey('map-search'),
                    controller: _q,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: '住所・駅・施設の名前で探す',
                      border: InputBorder.none,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _busy
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : _q.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() {
                                _q.clear();
                                _hits = null;
                              }),
                            ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _doSearch(),
                  ),
                ),
                if (_hits != null && _hits!.length > 1)
                  Card(
                    margin: const EdgeInsets.only(top: 6),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView(
                        key: const ValueKey('map-hits'),
                        shrinkWrap: true,
                        children: [
                          for (final h in _hits!)
                            ListTile(
                              dense: true,
                              leading: const Icon(Icons.place_outlined),
                              title: Text(h.name),
                              subtitle: Text(
                                h.detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _go(h),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            right: 12,
            bottom: 40,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'map-zoom-in',
                  tooltip: '拡大',
                  onPressed: () =>
                      _map.move(_map.camera.center, _map.camera.zoom + 1),
                  child: const Icon(Icons.add),
                ),
                const SizedBox(height: 8),
                FloatingActionButton.small(
                  heroTag: 'map-zoom-out',
                  tooltip: '縮小',
                  onPressed: () =>
                      _map.move(_map.camera.center, _map.camera.zoom - 1),
                  child: const Icon(Icons.remove),
                ),
                const SizedBox(height: 8),
                FloatingActionButton(
                  key: const ValueKey('map-locate'),
                  heroTag: 'map-locate',
                  tooltip: '現在地',
                  onPressed: _locate,
                  child: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
