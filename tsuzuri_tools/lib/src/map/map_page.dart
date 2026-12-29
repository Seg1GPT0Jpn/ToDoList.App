import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../locate.dart';
import 'library.dart';
import 'map_pages.dart';
import 'places.dart';
import 'routing.dart';
import 'tiles.dart';

/// いま地図でしていること
enum _Mode { browse, measure, route, navigate }

/// 地図（探す・近くのスポット・道順とナビ・距離を測る・保存・オフライン地図・タイムライン）
class MapToolPage extends StatefulWidget {
  const MapToolPage({
    super.key,
    this.search,
    this.router,
    this.showTiles = true,
  });

  final MapSearch? search;
  final RouteFinder? router;

  /// テストでは地図の画像を読まない
  final bool showTiles;

  @override
  State<MapToolPage> createState() => _MapToolPageState();
}

class _MapToolPageState extends State<MapToolPage> {
  static const _styleKey = 'tools_map_style';
  static const _overlayKey = 'tools_map_overlays';
  static const _viewKey = 'tools_map_view';
  static const _tokyoStation = LatLng(35.6812, 139.7671);

  late final MapSearch _search = widget.search ?? MapSearch();
  late final RouteFinder _router = widget.router ?? RouteFinder();
  final _areas = OfflineAreas();
  final _map = MapController();
  final _q = TextEditingController();
  MapLibrary? _lib;
  MapStyle _style = MapStyle.osm;
  final Set<MapOverlay> _overlays = {};
  LatLng _start = _tokyoStation;
  double _startZoom = 13;
  bool _ready = false;

  _Mode _mode = _Mode.browse;
  List<MapPin>? _hits;
  SpotCategory? _cat;
  List<MapPin> _nearby = [];
  MapPin? _focus;
  LatLng? _here;
  double? _heading;
  bool _busy = false;
  StreamSubscription<Position>? _posSub;

  // 距離を測る・線を引く
  final List<LatLng> _measure = [];
  bool _closed = false;

  // 道順
  MapPin? _from; // null は現在地
  final List<MapPin> _via = [];
  MapPin? _to;
  TravelMode _travel = TravelMode.walk;
  RouteOptions _opts = const RouteOptions();
  List<MapRoute> _routes = [];
  int _sel = 0;
  String? _routeError;

  // ナビ
  int _step = 0;
  bool _voice = true;
  bool _headingUp = true;
  int _offRoute = 0;
  final _tts = FlutterTts();
  final Set<String> _spoken = {};

  // タイムラインで選んだ日
  List<TrackPoint>? _day;
  MapShape? _shape;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _q.dispose();
    _tts.stop();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final p = await SharedPreferences.getInstance();
      _style = MapStyle.values.firstWhere(
        (s) => s.name == p.getString(_styleKey),
        orElse: () => MapStyle.osm,
      );
      for (final o in p.getStringList(_overlayKey) ?? const <String>[]) {
        _overlays.addAll(MapOverlay.values.where((x) => x.name == o));
      }
      final v = p.getStringList(_viewKey);
      if (v != null && v.length == 3) {
        _start = LatLng(double.parse(v[0]), double.parse(v[1]));
        _startZoom = double.parse(v[2]);
      }
      _lib = await MapLibrary.open();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _ready = true);
    if (_lib?.trackingOn ?? false) _watch();
  }

  Future<void> _savePrefs() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_styleKey, _style.name);
      await p.setStringList(_overlayKey, [for (final o in _overlays) o.name]);
      final c = _map.camera;
      await p.setStringList(_viewKey, [
        '${c.center.latitude}',
        '${c.center.longitude}',
        c.zoom.toStringAsFixed(1),
      ]);
    } catch (_) {}
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Future<void> _open(Uri u) async {
    try {
      await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Uri _gmaps(String path, Map<String, String> q) =>
      Uri.https('www.google.com', '/maps/$path', {'api': '1', ...q});

  // ------------------------------------------------------------ 位置

  /// 位置を見つづける（ナビ・タイムライン）
  void _watch() {
    _posSub ??= Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen(_onPosition, onError: (_) {});
  }

  void _onPosition(Position p) {
    final here = LatLng(p.latitude, p.longitude);
    setState(() {
      _here = here;
      if (p.heading > 0 && p.speed > 0.5) _heading = p.heading;
    });
    _lib?.record(here);
    if (_mode == _Mode.navigate) _navTick(here);
  }

  Future<void> _locate() async {
    try {
      final (lat, lon) = await currentPosition();
      if (!mounted) return;
      setState(() => _here = LatLng(lat, lon));
      _map.move(_here!, 16);
      _lib?.record(_here!);
    } on LocateError catch (e) {
      if (mounted) _snack(e.message);
    }
  }

  // ------------------------------------------------------------ 探す

  Future<void> _doSearch() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    // 保存した場所から先に（ネットがなくても見つかる）
    final local = [
      for (final p in [
        ..._lib?.allPins ?? <MapPin>[],
        ?_lib?.home,
        ?_lib?.work,
      ])
        if (p.name.contains(q) || p.note.contains(q) || p.detail.contains(q)) p,
    ];
    setState(() => _busy = true);
    var r = <MapPin>[];
    try {
      r = await _search.search(q, near: _map.camera.center);
    } catch (_) {}
    if (!mounted) return;
    final all = [...local, ...r];
    setState(() {
      _busy = false;
      _hits = all;
    });
    if (all.isEmpty) {
      _snack(
        MapNetwork.offline.value
            ? 'ネットにつながっていないので、保存した場所だけを探しました。見つかりませんでした。'
            : '見つかりませんでした。ちがう書き方でためしてください。',
      );
    } else if (all.length == 1) {
      _go(all.first);
    }
  }

  Future<void> _findNearby(SpotCategory c) async {
    if (_cat == c) {
      setState(() {
        _cat = null;
        _nearby = [];
      });
      return;
    }
    setState(() {
      _cat = c;
      _busy = true;
      _nearby = [];
    });
    try {
      final r = await _search.nearby(c, _map.camera.center);
      if (!mounted) return;
      setState(() {
        _nearby = r;
        _busy = false;
      });
      if (r.isEmpty) _snack('この近くに「${c.label}」は見つかりませんでした');
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('近くのスポットを調べられませんでした（ネットが必要です）');
    }
  }

  void _go(MapPin p, {bool sheet = true}) {
    setState(() {
      _focus = p;
      _hits = null;
    });
    _map.move(p.point, _map.camera.zoom < 15 ? 16 : _map.camera.zoom);
    if (sheet) _showPin(p);
  }

  // ------------------------------------------------------------ 場所の情報

  Future<void> _longPress(LatLng p) async {
    if (_mode == _Mode.measure) return;
    var pin = MapPin('選んだ場所', p);
    setState(() => _focus = pin);
    final addr = await _search.reverse(p);
    if (addr != null && mounted) {
      pin = MapPin(addr, p, detail: '選んだ場所');
      setState(() => _focus = pin);
    }
    if (mounted) _showPin(pin);
  }

  void _showPin(MapPin p) {
    final lib = _lib;
    final ll = p.latLngText;
    final facts = spotFacts(p.tags);
    final saved = lib?.listsOf(p) ?? const <PlaceList>[];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.45,
        maxChildSize: 0.9,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(p.name, style: Theme.of(ctx).textTheme.titleLarge),
            if (p.detail.isNotEmpty)
              Text(
                p.detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            if (_here != null)
              Text(
                'ここから ${formatDistance(const Distance()(_here!, p.point))}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            if (saved.isNotEmpty)
              Text(
                '保存：${saved.map((l) => l.name).join('・')}',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const ValueKey('pin-route'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _startRoute(to: p);
                  },
                  icon: const Icon(Icons.directions),
                  label: const Text('道順'),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('map-save'),
                  onPressed: lib == null
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          _saveTo(p);
                        },
                  icon: Icon(
                    saved.isEmpty
                        ? Icons.bookmark_add_outlined
                        : Icons.bookmark,
                  ),
                  label: Text(saved.isEmpty ? '保存' : '保存先を変える'),
                ),
                OutlinedButton.icon(
                  onPressed: () => shareText(
                    ctx,
                    '${p.name}\nhttps://www.google.com/maps/search/?api=1&query=$ll',
                  ),
                  icon: const Icon(Icons.share),
                  label: const Text('共有'),
                ),
              ],
            ),
            if (facts.isNotEmpty) ...[
              const Divider(height: 28),
              for (final (icon, label, v) in facts)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(icon),
                  title: Text(v),
                  subtitle: Text(label),
                  onTap: label == '電話'
                      ? () => _open(
                          Uri(
                            scheme: 'tel',
                            path: v.replaceAll(RegExp(r'[^\d+]'), ''),
                          ),
                        )
                      : label == 'ウェブ'
                      ? () => _open(
                          Uri.parse(v.startsWith('http') ? v : 'https://$v'),
                        )
                      : null,
                ),
            ],
            if (p.note.isNotEmpty) ...[
              const Divider(height: 28),
              Text('メモ：${p.note}'),
            ],
            const Divider(height: 28),
            Text('Google マップで見る', style: Theme.of(ctx).textTheme.labelLarge),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('写真・口コミ・混雑'),
                  onPressed: () => _open(
                    _gmaps('search/', {
                      'query': p.tags.isEmpty && p.name == '選んだ場所'
                          ? ll
                          : p.name,
                      if (p.tags.isNotEmpty || p.name != '選んだ場所')
                        'query': '${p.name} ${p.detail}'.trim(),
                    }),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.streetview, size: 18),
                  label: const Text('ストリートビュー'),
                  onPressed: () => _open(
                    _gmaps('@', {'map_action': 'pano', 'viewpoint': ll}),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.train, size: 18),
                  label: const Text('電車・バスの道順'),
                  onPressed: () => _open(
                    _gmaps('dir/', {
                      'destination': ll,
                      'travelmode': 'transit',
                    }),
                  ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.public, size: 18),
                  label: const Text('3D・上空'),
                  onPressed: () => _open(
                    Uri.https(
                      'earth.google.com',
                      '/web/@${p.point.latitude},${p.point.longitude},300a,800d,35y,0h,45t,0r',
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (lib != null) ...[
                  TextButton.icon(
                    onPressed: () async {
                      await lib.setHome(p);
                      if (ctx.mounted) Navigator.pop(ctx);
                      setState(() {});
                      _snack('自宅にしました');
                    },
                    icon: const Icon(Icons.home_outlined),
                    label: const Text('自宅にする'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await lib.setWork(p);
                      if (ctx.mounted) Navigator.pop(ctx);
                      setState(() {});
                      _snack('学校・職場にしました');
                    },
                    icon: const Icon(Icons.school_outlined),
                    label: const Text('学校・職場にする'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _editNote(p);
                    },
                    icon: const Icon(Icons.sticky_note_2_outlined),
                    label: const Text('メモ'),
                  ),
                ],
                TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: ll));
                    Navigator.pop(ctx);
                    _snack('緯度・経度をコピーしました');
                  },
                  icon: const Icon(Icons.copy),
                  label: Text(ll),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveTo(MapPin p) async {
    final lib = _lib!;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(
                title: Text(
                  '保存するリスト',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              for (final l in lib.lists)
                CheckboxListTile(
                  key: ValueKey('save-to-${l.id}'),
                  title: Text(l.name),
                  value: l.pins.any((x) => x.samePlace(p)),
                  onChanged: (v) async {
                    if (v == true) {
                      await lib.addTo(l, p);
                    } else {
                      await lib.removeFrom(l, p);
                    }
                    setS(() {});
                    setState(() {});
                  },
                ),
              ListTile(
                leading: const Icon(Icons.add),
                title: const Text('新しいリスト'),
                onTap: () async {
                  final name = await _askText('新しいリストの名前', '');
                  if (name == null || name.trim().isEmpty) return;
                  final l = await lib.newList(name.trim());
                  await lib.addTo(l, p);
                  setS(() {});
                  setState(() {});
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _askText(String title, String current, {String? hint}) {
    final c = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          key: const ValueKey('map-ask'),
          controller: c,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('やめる'),
          ),
          TextButton(
            key: const ValueKey('map-ask-ok'),
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('決める'),
          ),
        ],
      ),
    );
  }

  Future<void> _editNote(MapPin p) async {
    final lib = _lib!;
    final note = await _askText('メモ', p.note, hint: '例：入口は北側、土日は混む');
    if (note == null) return;
    final n = p.copyWith(note: note.trim());
    var inList = false;
    for (final l in lib.lists) {
      final i = l.pins.indexWhere((x) => x.samePlace(p));
      if (i >= 0) {
        l.pins[i] = n;
        inList = true;
      }
    }
    // どのリストにもなければ「お気に入り」に入れる
    if (!inList) lib.lists.first.pins.add(n);
    await lib.saveLists();
    setState(() {});
  }

  // ------------------------------------------------------------ 駐車位置・現在地の共有

  Future<void> _parkHere() async {
    final lib = _lib;
    if (lib == null) return;
    LatLng? p = _here;
    if (p == null) {
      try {
        final (lat, lon) = await currentPosition();
        p = LatLng(lat, lon);
      } on LocateError catch (e) {
        _snack(e.message);
        return;
      }
    }
    final now = DateTime.now();
    await lib.setParking(
      MapPin(
        '駐車した場所',
        p,
        detail:
            '${now.month}/${now.day} ${now.hour}:${now.minute.toString().padLeft(2, '0')}に保存',
      ),
    );
    if (!mounted) return;
    setState(() => _here = p);
    _snack('駐車した場所を保存しました');
  }

  Future<void> _shareHere() async {
    LatLng? p = _here;
    if (p == null) {
      try {
        final (lat, lon) = await currentPosition();
        p = LatLng(lat, lon);
      } on LocateError catch (e) {
        _snack(e.message);
        return;
      }
    }
    if (!mounted) return;
    final now = DateTime.now();
    await shareText(
      context,
      '今いる場所（${now.hour}:${now.minute.toString().padLeft(2, '0')}）\n'
      'https://www.google.com/maps/search/?api=1&query=${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}',
    );
  }

  // ------------------------------------------------------------ 道順

  void _startRoute({MapPin? to}) {
    setState(() {
      _mode = _Mode.route;
      _to = to ?? _to;
      _routes = [];
      _routeError = null;
    });
    _calcRoute();
  }

  Future<void> _calcRoute() async {
    if (_to == null) return;
    LatLng? from = _from?.point ?? _here;
    if (from == null) {
      try {
        final (lat, lon) = await currentPosition();
        from = LatLng(lat, lon);
        if (mounted) setState(() => _here = from);
      } on LocateError catch (e) {
        if (mounted) setState(() => _routeError = '${e.message}\n出発地を選んでください。');
        return;
      }
    }
    setState(() {
      _busy = true;
      _routeError = null;
    });
    try {
      final r = await _router.route(
        [from, for (final v in _via) v.point, _to!.point],
        _travel,
        options: _opts,
      );
      if (!mounted) return;
      setState(() {
        _routes = r;
        _sel = 0;
        _busy = false;
      });
      if (r.isNotEmpty) _fit(r.first.line);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _routeError = '道順を調べられませんでした。ネットにつながっているか確かめてください。';
      });
    }
  }

  void _fit(List<LatLng> pts) {
    if (pts.length < 2) return;
    _map.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(pts),
        padding: const EdgeInsets.fromLTRB(40, 160, 40, 300),
      ),
    );
  }

  Future<MapPin?> _pickPlace(String title) async {
    final lib = _lib;
    return showModalBottomSheet<MapPin>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => _PlacePicker(
        title: title,
        search: _search,
        lib: lib,
        here: _here,
        center: _map.camera.center,
      ),
    );
  }

  // ------------------------------------------------------------ ナビ

  Future<void> _say(String s) async {
    if (!_voice) return;
    try {
      await _tts.setLanguage('ja-JP');
      await _tts.speak(s);
    } catch (_) {}
  }

  void _startNav() {
    if (_routes.isEmpty) return;
    setState(() {
      _mode = _Mode.navigate;
      _step = 1.clamp(0, _routes[_sel].steps.length - 1);
      _offRoute = 0;
      _spoken.clear();
    });
    _watch();
    final r = _routes[_sel];
    _say(
      '${_travel.label}で、${formatDuration(r.duration)}、${formatDistance(r.distance)}の道順で案内します。',
    );
    if (_here != null) _map.move(_here!, 17);
  }

  void _navTick(LatLng here) {
    final r = _routes[_sel];
    if (_step >= r.steps.length) return;
    final next = r.steps[_step];
    final dist = const Distance()(here, next.at);
    if (_headingUp && _heading != null) {
      _map.moveAndRotate(here, _map.camera.zoom, -_heading!);
    } else {
      _map.move(here, _map.camera.zoom);
    }
    final k = '$_step';
    if (dist < 25) {
      if (next.arrive) {
        _say('目的地に着きました。');
        setState(() => _step = r.steps.length);
        return;
      }
      _say(next.text);
      setState(() => _step++);
      return;
    }
    if (dist < 200 && !_spoken.contains('$k-near')) {
      _spoken.add('$k-near');
      _say('${formatDistance(dist)}先、${next.text}');
    }
    // 道順から外れたら、調べなおす
    if (distanceToLine(here, r.line) > 60) {
      if (++_offRoute >= 3) {
        _offRoute = 0;
        _say('道順を調べなおします。');
        setState(() => _from = null);
        _calcRoute().then((_) {
          if (mounted && _routes.isNotEmpty) {
            setState(() => _step = 1.clamp(0, _routes[_sel].steps.length - 1));
          }
        });
      }
    } else {
      _offRoute = 0;
    }
    setState(() {});
  }

  void _endNav() {
    _tts.stop();
    setState(() {
      _mode = _Mode.route;
    });
    _map.rotate(0);
    if (!(_lib?.trackingOn ?? false)) {
      _posSub?.cancel();
      _posSub = null;
    }
  }

  // ------------------------------------------------------------ オフライン用に保存

  Future<void> _saveArea() async {
    final bounds = _map.camera.visibleBounds;
    final z = _map.camera.zoom.round();
    var style = _style.saveable ? _style : MapStyle.pale;
    var maxZ = (z + 3).clamp(z, style.maxZoom);
    int count() => tileCount(bounds, (z - 2).clamp(5, z), maxZ);
    final name = TextEditingController(
      text: '保存した地図 ${DateTime.now().month}/${DateTime.now().day}',
    );
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final n = count();
          final over = n > OfflineAreas.maxTiles;
          return AlertDialog(
            title: const Text('この範囲をオフライン用に保存'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: '名前'),
                ),
                const SizedBox(height: 8),
                DropdownButton<MapStyle>(
                  value: style,
                  items: [
                    for (final s in MapStyle.values.where((s) => s.saveable))
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (s) => setD(() {
                    style = s!;
                    maxZ = maxZ.clamp(z, style.maxZoom);
                  }),
                ),
                Row(
                  children: [
                    const Text('くわしさ'),
                    Expanded(
                      child: Slider(
                        value: maxZ.toDouble(),
                        min: z.toDouble(),
                        max: style.maxZoom.toDouble().clamp(z.toDouble(), 18),
                        divisions: (style.maxZoom - z).clamp(1, 10),
                        onChanged: (v) => setD(() => maxZ = v.round()),
                      ),
                    ),
                  ],
                ),
                Text(
                  over
                      ? '範囲が広すぎます（$n枚）。地図を拡大するか、くわしさを下げてください（${OfflineAreas.maxTiles}枚まで）。'
                      : '$n枚・約${(n * 25 / 1024).toStringAsFixed(1)} MB',
                  style: TextStyle(
                    color: over ? Theme.of(ctx).colorScheme.error : null,
                  ),
                ),
                const SizedBox(height: 4),
                const Text('国土地理院の地図を使います。', style: TextStyle(fontSize: 11)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('やめる'),
              ),
              TextButton(
                onPressed: over ? null : () => Navigator.pop(ctx, true),
                child: const Text('保存する'),
              ),
            ],
          );
        },
      ),
    );
    if (go != true || !mounted) return;
    final progress = ValueNotifier<(int, int)>((0, count()));
    var cancelled = false;
    final dialog = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('保存しています'),
        content: ValueListenableBuilder<(int, int)>(
          valueListenable: progress,
          builder: (_, v, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
              const SizedBox(height: 8),
              Text('${v.$1} / ${v.$2}'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.pop(ctx);
            },
            child: const Text('やめる'),
          ),
        ],
      ),
    );
    try {
      final a = await _areas.save(
        name: name.text.trim().isEmpty ? '保存した地図' : name.text.trim(),
        style: style,
        bounds: bounds,
        minZoom: (z - 2).clamp(5, z),
        maxZoom: maxZ,
        progress: (d, t) => progress.value = (d, t),
        cancelled: () => cancelled,
      );
      if (!mounted) return;
      if (!cancelled) Navigator.of(context).pop();
      if (a != null) {
        setState(() => _style = style);
        _savePrefs();
        _snack('保存しました。ネットがなくても見られます');
      }
    } catch (_) {
      if (!mounted) return;
      if (!cancelled) Navigator.of(context).pop();
      _snack('保存できませんでした。ネットにつながっているか確かめてください');
    }
    await dialog;
  }

  // ------------------------------------------------------------ 画面

  void _menu(String v) async {
    final lib = _lib;
    switch (v) {
      case 'saved':
        if (lib == null) return;
        final p = await Navigator.of(context).push<MapPin>(
          MaterialPageRoute(builder: (_) => SavedPlacesPage(lib: lib)),
        );
        if (p != null) _go(p);
        setState(() {});
      case 'mymaps':
        if (lib == null) return;
        final r = await Navigator.of(
          context,
        ).push<Object>(MaterialPageRoute(builder: (_) => MyMapsPage(lib: lib)));
        if (r is MapPin) _go(r);
        if (r is MapShape) {
          setState(() => _shape = r);
          _fit(r.points);
        }
      case 'measure':
        setState(() {
          _mode = _Mode.measure;
          _measure.clear();
          _closed = false;
        });
      case 'offline':
        final a = await Navigator.of(context).push<SavedArea>(
          MaterialPageRoute(builder: (_) => OfflineAreasPage(areas: _areas)),
        );
        if (a != null) {
          setState(() => _style = a.style);
          _map.fitCamera(CameraFit.bounds(bounds: a.bounds));
        }
      case 'save-area':
        _saveArea();
      case 'timeline':
        if (lib == null) return;
        final d = await Navigator.of(context).push<List<TrackPoint>>(
          MaterialPageRoute(builder: (_) => TimelinePage(lib: lib)),
        );
        if (lib.trackingOn) _watch();
        if (d != null && d.isNotEmpty) {
          setState(() => _day = d);
          _fit([for (final t in d) t.point]);
        }
      case 'park':
        _parkHere();
      case 'share-here':
        _shareHere();
      case 'traffic':
        _open(
          Uri.https(
            'www.google.com',
            '/maps/@${_map.camera.center.latitude},${_map.camera.center.longitude},14z/data=!5m1!1e1',
          ),
        );
    }
  }

  void _layers() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Text(
                '地図の種類',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in MapStyle.values)
                    ChoiceChip(
                      key: ValueKey('style-${s.name}'),
                      label: Text(s.label),
                      selected: _style == s,
                      onSelected: (_) {
                        setState(() => _style = s);
                        setS(() {});
                        _savePrefs();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                '重ねる情報',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final o in MapOverlay.values)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(o.label),
                  value: _overlays.contains(o),
                  onChanged: (v) {
                    setState(
                      () => v == true ? _overlays.add(o) : _overlays.remove(o),
                    );
                    setS(() {});
                    _savePrefs();
                  },
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.traffic_outlined),
                title: const Text('渋滞のようす（Google マップ）'),
                onTap: () => _menu('traffic'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (!_ready) {
      return Scaffold(
        appBar: AppBar(title: const Text('地図')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final lib = _lib;
    final route = _routes.isEmpty
        ? null
        : _routes[_sel.clamp(0, _routes.length - 1)];
    Marker pin(
      LatLng p,
      Color c,
      IconData icon, {
      VoidCallback? onTap,
      double size = 40,
    }) => Marker(
      point: p,
      width: size,
      height: size,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: onTap,
        child: Icon(
          icon,
          color: c,
          size: size,
          shadows: const [Shadow(blurRadius: 4, color: Colors.black38)],
        ),
      ),
    );
    return PopScope(
      canPop: _mode == _Mode.browse,
      onPopInvokedWithResult: (did, _) {
        _savePrefs();
        if (did) return;
        if (_mode == _Mode.navigate) {
          _endNav();
        } else {
          setState(() {
            _mode = _Mode.browse;
            _routes = [];
            _measure.clear();
          });
        }
      },
      child: Scaffold(
        appBar: _mode == _Mode.navigate
            ? null
            : AppBar(
                title: Text(switch (_mode) {
                  _Mode.measure => '距離を測る・線を引く',
                  _Mode.route => '道順',
                  _ => '地図',
                }),
                actions: [
                  IconButton(
                    tooltip: '地図の種類',
                    icon: const Icon(Icons.layers_outlined),
                    onPressed: _layers,
                  ),
                  PopupMenuButton<String>(
                    key: const ValueKey('map-menu'),
                    onSelected: _menu,
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'saved',
                        child: ListTile(
                          leading: Icon(Icons.bookmarks_outlined),
                          title: Text('保存した場所'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'mymaps',
                        child: ListTile(
                          leading: Icon(Icons.draw_outlined),
                          title: Text('自分の地図'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'measure',
                        child: ListTile(
                          leading: Icon(Icons.straighten),
                          title: Text('距離を測る・線を引く'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'park',
                        child: ListTile(
                          leading: Icon(Icons.local_parking),
                          title: Text('ここに駐車した'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'share-here',
                        child: ListTile(
                          leading: Icon(Icons.share_location),
                          title: Text('今いる場所を送る'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'save-area',
                        child: ListTile(
                          leading: Icon(Icons.download_for_offline_outlined),
                          title: Text('この範囲をオフライン用に保存'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'offline',
                        child: ListTile(
                          leading: Icon(Icons.offline_pin_outlined),
                          title: Text('オフライン地図'),
                        ),
                      ),
                      PopupMenuItem(
                        value: 'timeline',
                        child: ListTile(
                          leading: Icon(Icons.timeline),
                          title: Text('タイムライン'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        body: Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: _start,
                initialZoom: _startZoom,
                maxZoom: 19,
                onLongPress: (_, p) => _longPress(p),
                onTap: (_, p) {
                  if (_mode == _Mode.measure) setState(() => _measure.add(p));
                },
                onPositionChanged: (_, _) {
                  if (mounted) setState(() {});
                },
              ),
              children: [
                if (widget.showTiles) ...[
                  TileLayer(
                    key: ValueKey(_style),
                    urlTemplate: _style.url,
                    userAgentPackageName: 'app.tsuzuri.tools',
                    maxNativeZoom: _style.maxZoom,
                    tileProvider: CachedTileProvider(_style.name, _style.url),
                  ),
                  for (final o in _overlays)
                    TileLayer(
                      key: ValueKey(o),
                      urlTemplate: o.url,
                      userAgentPackageName: 'app.tsuzuri.tools',
                      maxNativeZoom: o.maxZoom,
                      tileProvider: CachedTileProvider(o.name, o.url),
                    ),
                ],
                if (_day != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [for (final t in _day!) t.point],
                        color: const Color(0xFF8E24AA),
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                if (_shape != null)
                  _shape!.closed
                      ? PolygonLayer(
                          polygons: [
                            Polygon(
                              points: _shape!.points,
                              color: const Color(0x332E7D32),
                              borderColor: const Color(0xFF2E7D32),
                              borderStrokeWidth: 3,
                            ),
                          ],
                        )
                      : PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _shape!.points,
                              color: const Color(0xFF2E7D32),
                              strokeWidth: 4,
                            ),
                          ],
                        ),
                if (_mode == _Mode.route || _mode == _Mode.navigate)
                  PolylineLayer(
                    polylines: [
                      for (final (i, r) in _routes.indexed)
                        if (i != _sel)
                          Polyline(
                            points: r.line,
                            color: const Color(0xFF90A4AE),
                            strokeWidth: 5,
                          ),
                      if (route != null)
                        Polyline(
                          points: route.line,
                          color: const Color(0xFF1A73E8),
                          strokeWidth: 7,
                          borderColor: Colors.white,
                          borderStrokeWidth: 2,
                        ),
                    ],
                  ),
                if (_mode == _Mode.measure && _measure.isNotEmpty)
                  _closed && _measure.length >= 3
                      ? PolygonLayer(
                          polygons: [
                            Polygon(
                              points: _measure,
                              color: const Color(0x33E65100),
                              borderColor: const Color(0xFFE65100),
                              borderStrokeWidth: 3,
                            ),
                          ],
                        )
                      : PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _measure,
                              color: const Color(0xFFE65100),
                              strokeWidth: 4,
                            ),
                          ],
                        ),
                MarkerLayer(
                  markers: [
                    if (lib != null) ...[
                      for (final p in lib.allPins)
                        pin(
                          p.point,
                          const Color(0xFFE53935),
                          Icons.place,
                          onTap: () => _showPin(p),
                          size: 34,
                        ),
                      if (lib.home != null)
                        pin(
                          lib.home!.point,
                          const Color(0xFF3949AB),
                          Icons.home,
                          onTap: () => _showPin(lib.home!),
                          size: 34,
                        ),
                      if (lib.work != null)
                        pin(
                          lib.work!.point,
                          const Color(0xFF3949AB),
                          Icons.school,
                          onTap: () => _showPin(lib.work!),
                          size: 34,
                        ),
                      if (lib.parking != null)
                        pin(
                          lib.parking!.point,
                          const Color(0xFF00897B),
                          Icons.local_parking,
                          onTap: () => _showPin(lib.parking!),
                          size: 34,
                        ),
                    ],
                    for (final p in _nearby)
                      pin(
                        p.point,
                        const Color(0xFFF57C00),
                        _cat?.icon ?? Icons.place,
                        onTap: () => _showPin(p),
                        size: 30,
                      ),
                    if (_focus != null)
                      pin(
                        _focus!.point,
                        cs.primary,
                        Icons.location_on,
                        onTap: () => _showPin(_focus!),
                      ),
                    if (_mode == _Mode.route || _mode == _Mode.navigate) ...[
                      for (final v in _via)
                        pin(
                          v.point,
                          const Color(0xFF6D4C41),
                          Icons.adjust,
                          size: 28,
                        ),
                      if (_to != null)
                        pin(_to!.point, const Color(0xFFD32F2F), Icons.flag),
                    ],
                    if (_mode == _Mode.measure)
                      for (final p in _measure)
                        Marker(
                          point: p,
                          width: 14,
                          height: 14,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFE65100),
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                    if (_here != null)
                      Marker(
                        point: _here!,
                        width: 26,
                        height: 26,
                        child: Transform.rotate(
                          angle: (_heading ?? 0) * 3.14159 / 180,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E88E5),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [
                                BoxShadow(blurRadius: 4, color: Colors.black26),
                              ],
                            ),
                            child: _heading == null
                                ? null
                                : const Icon(
                                    Icons.navigation,
                                    size: 14,
                                    color: Colors.white,
                                  ),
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
                      [
                        _style.credit,
                        for (final o in _overlays) o.credit,
                      ].join(' / '),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (_mode == _Mode.browse) _searchBar(cs),
            if (_mode == _Mode.navigate) _navBanner(cs, route),
            _sideButtons(cs),
            ValueListenableBuilder<bool>(
              valueListenable: MapNetwork.offline,
              builder: (_, off, _) => !off
                  ? const SizedBox.shrink()
                  : Positioned(
                      left: 12,
                      bottom: _mode == _Mode.browse ? 24 : 260,
                      child: Chip(
                        avatar: const Icon(Icons.cloud_off, size: 18),
                        label: const Text('オフライン：保存した地図を表示中'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
            ),
            if (_mode == _Mode.measure) _measurePanel(cs),
            if (_mode == _Mode.route) _routePanel(cs, route),
            if (_mode == _Mode.navigate) _navPanel(cs, route),
          ],
        ),
      ),
    );
  }

  Widget _searchBar(ColorScheme cs) {
    final lib = _lib;
    return Positioned(
      left: 12,
      right: 12,
      top: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                hintText: '住所・駅・施設・郵便番号・緯度経度',
                border: InputBorder.none,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busy
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        key: const ValueKey('map-route-start'),
                        tooltip: '道順',
                        icon: const Icon(Icons.directions),
                        onPressed: () async {
                          final p = await _pickPlace('目的地');
                          if (p != null) _startRoute(to: p);
                        },
                      ),
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _doSearch(),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView(
              key: const ValueKey('map-chips'),
              scrollDirection: Axis.horizontal,
              children: [
                if (lib?.home != null)
                  _chip(Icons.home, '自宅', () => _go(lib!.home!)),
                if (lib?.work != null)
                  _chip(Icons.school, '学校・職場', () => _go(lib!.work!)),
                if (lib?.parking != null)
                  _chip(Icons.local_parking, '駐車位置', () => _go(lib!.parking!)),
                for (final c in SpotCategory.all)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      key: ValueKey('cat-${c.label}'),
                      avatar: Icon(c.icon, size: 16),
                      label: Text(c.label),
                      selected: _cat == c,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      backgroundColor: cs.surface,
                      onSelected: (_) => _findNearby(c),
                    ),
                  ),
              ],
            ),
          ),
          if (_hits != null && _hits!.length > 1)
            Card(
              margin: const EdgeInsets.only(top: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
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
          if (_cat != null && _nearby.isNotEmpty)
            Card(
              margin: const EdgeInsets.only(top: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView(
                  key: const ValueKey('map-nearby'),
                  shrinkWrap: true,
                  children: [
                    for (final p in _nearby.take(30))
                      ListTile(
                        dense: true,
                        leading: Icon(_cat!.icon),
                        title: Text(p.name),
                        subtitle: Text(
                          [
                            formatDistance(
                              const Distance()(_map.camera.center, p.point),
                            ),
                            if (p.tags['opening_hours'] != null)
                              openingHoursJa(p.tags['opening_hours']!),
                          ].join('・'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => _go(p),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: ActionChip(
      avatar: Icon(icon, size: 16),
      label: Text(label),
      visualDensity: VisualDensity.compact,
      backgroundColor: Theme.of(context).colorScheme.surface,
      onPressed: onTap,
    ),
  );

  Widget _sideButtons(ColorScheme cs) {
    double rot = 0;
    try {
      rot = _map.camera.rotation;
    } catch (_) {}
    final bottom = switch (_mode) {
      _Mode.browse => 40.0,
      _Mode.measure => 200.0,
      _ => 280.0,
    };
    return Positioned(
      right: 12,
      bottom: bottom,
      child: Column(
        children: [
          if (rot.abs() > 0.5)
            FloatingActionButton.small(
              heroTag: 'map-north',
              tooltip: '北を上にする',
              onPressed: () {
                setState(() => _headingUp = false);
                _map.rotate(0);
              },
              child: Transform.rotate(
                angle: rot * 3.14159 / 180,
                child: const Icon(Icons.navigation),
              ),
            ),
          const SizedBox(height: 8),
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
    );
  }

  Widget _panel(ColorScheme cs, List<Widget> children) => Align(
    alignment: Alignment.bottomCenter,
    child: Material(
      elevation: 12,
      color: cs.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.5,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            children: children,
          ),
        ),
      ),
    ),
  );

  Widget _measurePanel(ColorScheme cs) {
    final len = pathLength([
      ..._measure,
      if (_closed && _measure.length >= 3) _measure.first,
    ]);
    final area = _closed ? polygonArea(_measure) : 0.0;
    return _panel(cs, [
      Text(
        _measure.isEmpty
            ? '地図をタップして、点を置いてください'
            : '長さ ${formatDistance(len)}${_closed && _measure.length >= 3 ? '　面積 ${areaText(area)}' : ''}',
        key: const ValueKey('measure-total'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilterChip(
            label: const Text('囲んで面積'),
            selected: _closed,
            onSelected: (v) => setState(() => _closed = v),
          ),
          OutlinedButton.icon(
            onPressed: _measure.isEmpty
                ? null
                : () => setState(() => _measure.removeLast()),
            icon: const Icon(Icons.undo),
            label: const Text('ひとつもどす'),
          ),
          OutlinedButton.icon(
            onPressed: _measure.isEmpty ? null : () => setState(_measure.clear),
            icon: const Icon(Icons.clear),
            label: const Text('消す'),
          ),
          FilledButton.icon(
            onPressed: _measure.length < 2 || _lib == null
                ? null
                : () async {
                    final name = await _askText(
                      '自分の地図に保存',
                      _closed ? '囲んだ範囲' : '引いた線',
                    );
                    if (name == null || name.trim().isEmpty) return;
                    _lib!.shapes.add(
                      MapShape(
                        DateTime.now().microsecondsSinceEpoch.toRadixString(36),
                        name.trim(),
                        [..._measure],
                        closed: _closed && _measure.length >= 3,
                      ),
                    );
                    await _lib!.saveShapes();
                    _snack('自分の地図に保存しました');
                  },
            icon: const Icon(Icons.save_outlined),
            label: const Text('保存'),
          ),
          TextButton(
            onPressed: () => setState(() {
              _mode = _Mode.browse;
              _measure.clear();
            }),
            child: const Text('おわる'),
          ),
        ],
      ),
    ]);
  }

  Widget _routePanel(ColorScheme cs, MapRoute? route) {
    Widget place(
      IconData icon,
      String label,
      VoidCallback onTap, {
      Widget? trailing,
      Key? key,
    }) => ListTile(
      key: key,
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: onTap,
      trailing: trailing,
    );
    return _panel(cs, [
      place(Icons.trip_origin, _from?.name ?? '現在地', () async {
        final p = await _pickPlace('出発地');
        if (p == null) return;
        setState(() => _from = p.name == '現在地' ? null : p);
        _calcRoute();
      }, key: const ValueKey('route-from')),
      for (final (i, v) in _via.indexed)
        place(
          Icons.adjust,
          '経由：${v.name}',
          () {},
          trailing: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              setState(() => _via.removeAt(i));
              _calcRoute();
            },
          ),
        ),
      place(
        Icons.flag,
        _to?.name ?? '目的地を選ぶ',
        () async {
          final p = await _pickPlace('目的地');
          if (p == null) return;
          setState(() => _to = p);
          _calcRoute();
        },
        key: const ValueKey('route-to'),
        trailing: IconButton(
          tooltip: '経由地を足す',
          icon: const Icon(Icons.add_location_alt_outlined),
          onPressed: () async {
            final p = await _pickPlace('経由地');
            if (p == null) return;
            setState(() => _via.add(p));
            _calcRoute();
          },
        ),
      ),
      const SizedBox(height: 4),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final m in TravelMode.values)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  key: ValueKey('mode-${m.name}'),
                  avatar: Icon(m.icon, size: 18),
                  label: Text(m.label),
                  selected: _travel == m,
                  onSelected: (_) {
                    setState(() => _travel = m);
                    _calcRoute();
                  },
                ),
              ),
            for (final (icon, label, mode) in const [
              (Icons.train, '電車・バス', 'transit'),
              (Icons.local_taxi, 'タクシー', 'driving'),
              (Icons.flight, '飛行機', 'transit'),
            ])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ActionChip(
                  avatar: Icon(icon, size: 18),
                  label: Text(label),
                  onPressed: _to == null
                      ? null
                      : () => _open(
                          _gmaps('dir/', {
                            if (_from != null) 'origin': _from!.latLngText,
                            'destination': _to!.latLngText,
                            'travelmode': mode,
                          }),
                        ),
                ),
              ),
          ],
        ),
      ),
      if (_travel == TravelMode.car)
        Wrap(
          spacing: 6,
          children: [
            FilterChip(
              label: const Text('有料道路を使わない'),
              selected: _opts.avoidToll,
              onSelected: (v) {
                setState(
                  () => _opts = RouteOptions(
                    avoidToll: v,
                    avoidMotorway: _opts.avoidMotorway,
                    avoidFerry: _opts.avoidFerry,
                  ),
                );
                _calcRoute();
              },
            ),
            FilterChip(
              label: const Text('高速道路を使わない'),
              selected: _opts.avoidMotorway,
              onSelected: (v) {
                setState(
                  () => _opts = RouteOptions(
                    avoidToll: _opts.avoidToll,
                    avoidMotorway: v,
                    avoidFerry: _opts.avoidFerry,
                  ),
                );
                _calcRoute();
              },
            ),
            FilterChip(
              label: const Text('フェリーを使わない'),
              selected: _opts.avoidFerry,
              onSelected: (v) {
                setState(
                  () => _opts = RouteOptions(
                    avoidToll: _opts.avoidToll,
                    avoidMotorway: _opts.avoidMotorway,
                    avoidFerry: v,
                  ),
                );
                _calcRoute();
              },
            ),
          ],
        ),
      if (_routeError != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_routeError!, style: TextStyle(color: cs.error)),
        ),
      if (_busy)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      for (final (i, r) in _routes.indexed)
        Card(
          key: ValueKey('route-option-$i'),
          color: i == _sel ? cs.primaryContainer : null,
          child: ListTile(
            leading: Icon(_travel.icon),
            title: Text(
              formatDuration(r.duration),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              '${formatDistance(r.distance)}${i == 0 ? '・いちばん早い' : ''}',
            ),
            onTap: () {
              setState(() => _sel = i);
              _fit(r.line);
            },
            trailing: i == _sel
                ? FilledButton.icon(
                    key: const ValueKey('nav-start'),
                    onPressed: _startNav,
                    icon: const Icon(Icons.navigation),
                    label: const Text('ナビ開始'),
                  )
                : null,
          ),
        ),
      if (route != null)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('曲がるところ（${route.steps.length}）'),
          children: [
            for (final s in route.steps)
              ListTile(
                dense: true,
                leading: Icon(s.icon),
                title: Text(s.text),
                trailing: s.distance > 0
                    ? Text(formatDistance(s.distance))
                    : null,
                onTap: () => _map.move(s.at, 17),
              ),
          ],
        ),
      Row(
        children: [
          TextButton.icon(
            onPressed: _to == null
                ? null
                : () => _open(
                    _gmaps('dir/', {
                      if (_from != null) 'origin': _from!.latLngText,
                      'destination': _to!.latLngText,
                      'travelmode': switch (_travel) {
                        TravelMode.car => 'driving',
                        TravelMode.bike => 'bicycling',
                        TravelMode.walk => 'walking',
                      },
                    }),
                  ),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Google マップで開く'),
          ),
          const Spacer(),
          TextButton(
            onPressed: () => setState(() {
              _mode = _Mode.browse;
              _routes = [];
              _via.clear();
            }),
            child: const Text('おわる'),
          ),
        ],
      ),
    ]);
  }

  Widget _navBanner(ColorScheme cs, MapRoute? r) {
    if (r == null) return const SizedBox.shrink();
    final done = _step >= r.steps.length;
    final next = done ? null : r.steps[_step];
    final dist = next == null || _here == null
        ? null
        : const Distance()(_here!, next.at);
    return Positioned(
      left: 12,
      right: 12,
      top: MediaQuery.paddingOf(context).top + 12,
      child: Material(
        key: const ValueKey('nav-banner'),
        elevation: 6,
        color: const Color(0xFF0B6E4F),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(next?.icon ?? Icons.flag, color: Colors.white, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dist != null)
                      Text(
                        formatDistance(dist),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    Text(
                      done ? '目的地に着きました' : next!.text,
                      style: const TextStyle(color: Colors.white, fontSize: 17),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navPanel(ColorScheme cs, MapRoute? r) {
    if (r == null) return const SizedBox.shrink();
    var left = 0.0;
    for (var i = _step; i < r.steps.length; i++) {
      left += r.steps[i].distance;
    }
    final ratio = r.distance <= 0 ? 0.0 : left / r.distance;
    final eta = DateTime.now().add(
      Duration(seconds: (r.duration * ratio).round()),
    );
    return _panel(cs, [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatDuration(r.duration * ratio)}（${eta.hour}:${eta.minute.toString().padLeft(2, '0')} 着）',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('のこり ${formatDistance(left)}'),
              ],
            ),
          ),
          IconButton(
            tooltip: _voice ? '音声案内を消す' : '音声案内をつける',
            icon: Icon(_voice ? Icons.volume_up : Icons.volume_off),
            onPressed: () {
              setState(() => _voice = !_voice);
              if (!_voice) _tts.stop();
            },
          ),
          IconButton(
            tooltip: _headingUp ? '北を上にする' : '進む向きを上にする',
            icon: Icon(_headingUp ? Icons.explore : Icons.explore_outlined),
            onPressed: () {
              setState(() => _headingUp = !_headingUp);
              if (!_headingUp) _map.rotate(0);
            },
          ),
          FilledButton(
            key: const ValueKey('nav-end'),
            style: FilledButton.styleFrom(backgroundColor: cs.error),
            onPressed: _endNav,
            child: const Text('おわる'),
          ),
        ],
      ),
    ]);
  }
}

/// 道順の出発地・目的地・経由地を選ぶ
class _PlacePicker extends StatefulWidget {
  const _PlacePicker({
    required this.title,
    required this.search,
    required this.lib,
    required this.here,
    required this.center,
  });
  final String title;
  final MapSearch search;
  final MapLibrary? lib;
  final LatLng? here;
  final LatLng center;

  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  final _q = TextEditingController();
  List<MapPin>? _hits;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() => _busy = true);
    var r = <MapPin>[];
    try {
      r = await widget.search.search(q, near: widget.center);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _busy = false;
      _hits = r;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lib = widget.lib;
    final saved = [?lib?.home, ?lib?.work, ?lib?.parking, ...?lib?.allPins];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                key: const ValueKey('pick-search'),
                controller: _q,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  labelText: widget.title,
                  hintText: '住所・駅・施設・郵便番号',
                  suffixIcon: _busy
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton(
                          icon: const Icon(Icons.search),
                          onPressed: _go,
                        ),
                ),
                onSubmitted: (_) => _go(),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (widget.title == '出発地')
                    ListTile(
                      leading: const Icon(Icons.my_location),
                      title: const Text('現在地'),
                      onTap: () => Navigator.pop(
                        context,
                        MapPin('現在地', widget.here ?? widget.center),
                      ),
                    ),
                  ListTile(
                    leading: const Icon(Icons.center_focus_strong),
                    title: const Text('地図のまんなか'),
                    onTap: () => Navigator.pop(
                      context,
                      MapPin('地図で選んだ場所', widget.center),
                    ),
                  ),
                  for (final h in _hits ?? const <MapPin>[])
                    ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(h.name),
                      subtitle: Text(
                        h.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => Navigator.pop(context, h),
                    ),
                  if (saved.isNotEmpty)
                    const ListTile(dense: true, title: Text('保存した場所')),
                  for (final p in saved)
                    ListTile(
                      leading: const Icon(Icons.bookmark_outline),
                      title: Text(p.name),
                      onTap: () => Navigator.pop(context, p),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
