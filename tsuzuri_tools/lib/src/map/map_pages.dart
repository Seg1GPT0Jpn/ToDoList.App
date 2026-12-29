import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';

import '../office/save_file.dart';
import 'library.dart';
import 'places.dart';
import 'routing.dart';
import 'tiles.dart';

/// 文を共有する（使えない端末ではコピー）
Future<void> shareText(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final r = await SharePlus.instance.share(ShareParams(text: text));
    if (r.status != ShareResultStatus.unavailable) return;
  } catch (_) {}
  await Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(const SnackBar(content: Text('コピーしました（はりつけて送れます）')));
}

/// GPX・KML を書き出す
Future<void> exportPlaces(
  BuildContext context,
  String name, {
  List<MapPin> pins = const [],
  List<MapShape> shapes = const [],
  List<TrackPoint> track = const [],
}) async {
  final kind = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.public),
            title: const Text('KML（.kml）'),
            subtitle: const Text('Google マイマップ・Google Earth に読みこめます'),
            onTap: () => Navigator.pop(ctx, 'kml'),
          ),
          ListTile(
            leading: const Icon(Icons.route),
            title: const Text('GPX（.gpx）'),
            subtitle: const Text('多くの地図・登山アプリに読みこめます'),
            onTap: () => Navigator.pop(ctx, 'gpx'),
          ),
        ],
      ),
    ),
  );
  if (kind == null) return;
  final text = kind == 'kml'
      ? toKml(name, pins: pins, shapes: shapes)
      : toGpx(name, pins: pins, shapes: shapes, track: track);
  await exportFile(
    Uint8List.fromList(utf8.encode(text)),
    safeFileName(name, kind),
    kind == 'kml'
        ? 'application/vnd.google-earth.kml+xml'
        : 'application/gpx+xml',
  );
}

/// 保存した場所（リストごと）
class SavedPlacesPage extends StatefulWidget {
  const SavedPlacesPage({super.key, required this.lib});
  final MapLibrary lib;

  @override
  State<SavedPlacesPage> createState() => _SavedPlacesPageState();
}

class _SavedPlacesPageState extends State<SavedPlacesPage> {
  MapLibrary get lib => widget.lib;

  Future<String?> _ask(String title, String current) {
    final c = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('決める'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final special = [
      (Icons.home_outlined, '自宅', lib.home),
      (Icons.school_outlined, '学校・職場', lib.work),
      (Icons.local_parking, '駐車した場所', lib.parking),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('保存した場所'),
        actions: [
          IconButton(
            tooltip: '新しいリスト',
            icon: const Icon(Icons.playlist_add),
            onPressed: () async {
              final n = await _ask('新しいリスト', '');
              if (n == null || n.trim().isEmpty) return;
              await lib.newList(n.trim());
              setState(() {});
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          for (final (icon, label, pin) in special)
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              subtitle: Text(
                pin == null
                    ? 'まだ決めていません（場所を選んで設定）'
                    : pin.detail.isEmpty
                    ? pin.latLngText
                    : pin.detail,
              ),
              onTap: pin == null ? null : () => Navigator.pop(context, pin),
            ),
          const Divider(),
          for (final l in lib.lists)
            ExpansionTile(
              key: ValueKey('list-${l.id}'),
              leading: Icon(
                l.id == 'fav'
                    ? Icons.star
                    : l.id == 'want'
                    ? Icons.flag
                    : Icons.list,
              ),
              title: Text(l.name),
              subtitle: Text('${l.pins.length}か所'),
              children: [
                for (final p in l.pins)
                  ListTile(
                    contentPadding: const EdgeInsets.only(left: 32, right: 8),
                    title: Text(p.name),
                    subtitle: Text(
                      p.note.isNotEmpty ? p.note : p.detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.pop(context, p),
                    trailing: IconButton(
                      tooltip: 'リストから外す',
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () async {
                        await lib.removeFrom(l, p);
                        setState(() {});
                      },
                    ),
                  ),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: l.pins.isEmpty
                          ? null
                          : () => shareText(
                              context,
                              [
                                l.name,
                                for (final p in l.pins)
                                  '・${p.name} https://www.google.com/maps/search/?api=1&query=${p.latLngText}',
                              ].join('\n'),
                            ),
                      icon: const Icon(Icons.share),
                      label: const Text('共有'),
                    ),
                    TextButton.icon(
                      onPressed: l.pins.isEmpty
                          ? null
                          : () => exportPlaces(context, l.name, pins: l.pins),
                      icon: const Icon(Icons.download),
                      label: const Text('書き出す'),
                    ),
                    if (!l.builtIn)
                      TextButton.icon(
                        onPressed: () async {
                          final n = await _ask('リストの名前', l.name);
                          if (n == null || n.trim().isEmpty) return;
                          l.name = n.trim();
                          await lib.saveLists();
                          setState(() {});
                        },
                        icon: const Icon(Icons.edit),
                        label: const Text('名前'),
                      ),
                    if (!l.builtIn)
                      TextButton.icon(
                        onPressed: () async {
                          lib.lists.remove(l);
                          await lib.saveLists();
                          setState(() {});
                        },
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('消す'),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// 自分の地図（引いた線・囲んだ範囲・メモつきの場所）
class MyMapsPage extends StatefulWidget {
  const MyMapsPage({super.key, required this.lib});
  final MapLibrary lib;

  @override
  State<MyMapsPage> createState() => _MyMapsPageState();
}

class _MyMapsPageState extends State<MyMapsPage> {
  @override
  Widget build(BuildContext context) {
    final lib = widget.lib;
    final noted = [
      for (final p in lib.allPins)
        if (p.note.isNotEmpty) p,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('自分の地図'),
        actions: [
          IconButton(
            tooltip: '書き出す（KML・GPX）',
            icon: const Icon(Icons.download),
            onPressed: lib.shapes.isEmpty && lib.allPins.isEmpty
                ? null
                : () => exportPlaces(
                    context,
                    '自分の地図',
                    pins: lib.allPins,
                    shapes: lib.shapes,
                  ),
          ),
        ],
      ),
      body: lib.shapes.isEmpty && noted.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                '地図のメニューの「距離を測る・線を引く」で引いた線や範囲を保存すると、ここに並びます。'
                '場所にメモをつけると、メモつきの場所もここに出ます。',
              ),
            )
          : ListView(
              children: [
                for (final s in lib.shapes)
                  ListTile(
                    leading: Icon(
                      s.closed ? Icons.pentagon_outlined : Icons.timeline,
                    ),
                    title: Text(s.name),
                    subtitle: Text(
                      [
                        formatDistance(
                          pathLength([
                            ...s.points,
                            if (s.closed) s.points.first,
                          ]),
                        ),
                        if (s.closed) '面積 ${_area(polygonArea(s.points))}',
                        if (s.note.isNotEmpty) s.note,
                      ].join('　'),
                    ),
                    onTap: () => Navigator.pop(context, s),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        lib.shapes.remove(s);
                        await lib.saveShapes();
                        setState(() {});
                      },
                    ),
                  ),
                for (final p in noted)
                  ListTile(
                    leading: const Icon(Icons.sticky_note_2_outlined),
                    title: Text(p.name),
                    subtitle: Text(p.note),
                    onTap: () => Navigator.pop(context, p),
                  ),
              ],
            ),
    );
  }
}

String _area(double m2) => m2 < 10000
    ? '${m2.round()} ㎡'
    : m2 < 1000000
    ? '${(m2 / 10000).toStringAsFixed(1)} ha'
    : '${(m2 / 1000000).toStringAsFixed(2)} ㎢';

String areaText(double m2) => _area(m2);

/// オフライン地図（保存した範囲）
class OfflineAreasPage extends StatefulWidget {
  const OfflineAreasPage({super.key, required this.areas});
  final OfflineAreas areas;

  @override
  State<OfflineAreasPage> createState() => _OfflineAreasPageState();
}

class _OfflineAreasPageState extends State<OfflineAreasPage> {
  List<SavedArea>? _list;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final l = await widget.areas.list();
    if (mounted) setState(() => _list = l);
  }

  @override
  Widget build(BuildContext context) {
    final l = _list;
    return Scaffold(
      appBar: AppBar(title: const Text('オフライン地図')),
      body: l == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    '保存した範囲は、ネットがなくても見られます。保存するには、地図で見たい範囲を表示して、'
                    'メニューの「この範囲をオフライン用に保存」を押します（地理院地図・淡色・航空写真で使えます）。\n'
                    'また、一度見た場所の地図も自動でためておくので、ネットがないときにも出ます。',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
                for (final a in l)
                  ListTile(
                    leading: const Icon(Icons.offline_pin_outlined),
                    title: Text(a.name),
                    subtitle: Text(
                      '${a.style.label}・${a.tiles}枚（約${(a.tiles * 25 / 1024).toStringAsFixed(1)} MB）・'
                      '${a.saved.year}/${a.saved.month}/${a.saved.day}',
                    ),
                    onTap: () => Navigator.pop(context, a),
                    trailing: IconButton(
                      tooltip: '消す',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await widget.areas.delete(a);
                        _reload();
                      },
                    ),
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('見た場所の地図のためたものを消す'),
                  subtitle: const Text('保存した範囲は消えません'),
                  onTap: () async {
                    await widget.areas.clearSeen();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('消しました')));
                  },
                ),
              ],
            ),
    );
  }
}

/// タイムライン（移動の記録）。記録のオン・オフ、自動で消す日数、日ごとの削除
class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key, required this.lib});
  final MapLibrary lib;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  @override
  Widget build(BuildContext context) {
    final lib = widget.lib;
    final byDay = <DateTime, List<TrackPoint>>{};
    for (final t in lib.track) {
      (byDay[DateTime(t.time.year, t.time.month, t.time.day)] ??= []).add(t);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(
        title: const Text('タイムライン'),
        actions: [
          IconButton(
            tooltip: '書き出す（GPX）',
            icon: const Icon(Icons.download),
            onPressed: lib.track.isEmpty
                ? null
                : () => exportPlaces(context, 'タイムライン', track: lib.track),
          ),
        ],
      ),
      body: ListView(
        children: [
          SwitchListTile(
            key: const ValueKey('timeline-switch'),
            title: const Text('移動を記録する'),
            subtitle: const Text('地図を開いているあいだ、通った場所をこの端末だけに記録します（どこにも送りません）'),
            value: lib.trackingOn,
            onChanged: (v) async {
              await lib.setTracking(v);
              setState(() {});
            },
          ),
          ListTile(
            title: const Text('自動で消す'),
            trailing: DropdownButton<int>(
              value: lib.keepDays,
              items: const [
                DropdownMenuItem(value: 7, child: Text('7日より前')),
                DropdownMenuItem(value: 30, child: Text('30日より前')),
                DropdownMenuItem(value: 90, child: Text('90日より前')),
                DropdownMenuItem(value: 365, child: Text('1年より前')),
                DropdownMenuItem(value: 0, child: Text('消さない')),
              ],
              onChanged: (v) async {
                if (v == null) return;
                await lib.setKeepDays(v);
                setState(() {});
              },
            ),
          ),
          const Divider(),
          if (days.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('まだ記録はありません。'),
            ),
          for (final d in days)
            ListTile(
              leading: const Icon(Icons.timeline),
              title: Text(
                '${d.year}/${d.month}/${d.day}（${'月火水木金土日'[d.weekday - 1]}）',
              ),
              subtitle: Text(
                '${byDay[d]!.length}地点・${formatDistance(pathLength([for (final t in byDay[d]!) t.point]))}',
              ),
              onTap: () => Navigator.pop(context, byDay[d]),
              trailing: IconButton(
                tooltip: 'この日の記録を消す',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await lib.deleteTrack(day: d);
                  setState(() {});
                },
              ),
            ),
          if (days.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.delete_forever_outlined),
              title: const Text('すべての記録を消す'),
              onTap: () async {
                await lib.deleteTrack();
                setState(() {});
              },
            ),
        ],
      ),
    );
  }
}

/// 道順の点の一覧に使う、場所の表示名
String pointLabel(LatLng? p, String? name) =>
    name ??
    (p == null
        ? ''
        : '${p.latitude.toStringAsFixed(4)}, ${p.longitude.toStringAsFixed(4)}');
