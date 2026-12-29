import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'locate.dart';
import 'weather.dart';

/// 天気（今の天気・1時間ごと・7日間）。場所をいくつか登録して切りかえられる
class WeatherToolPage extends StatefulWidget {
  const WeatherToolPage({super.key, this.api});

  final WeatherApi? api;

  @override
  State<WeatherToolPage> createState() => _WeatherToolPageState();
}

class _WeatherToolPageState extends State<WeatherToolPage> {
  static const _placesKey = 'tools_weather_places';
  static const _selectedKey = 'tools_weather_selected';
  static const _tokyo = Place('東京', 35.6895, 139.6917, detail: '東京都・日本');

  late final WeatherApi _api = widget.api ?? WeatherApi.shared;
  List<Place> _places = [_tokyo];
  int _sel = 0;
  Forecast? _f;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = [
        for (final s in p.getStringList(_placesKey) ?? const <String>[])
          ?Place.decode(s),
      ];
      if (list.isNotEmpty) _places = list;
      _sel = (p.getInt(_selectedKey) ?? 0).clamp(0, _places.length - 1);
    } catch (_) {}
    await _load();
  }

  Future<void> _savePlaces() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_placesKey, [for (final x in _places) x.encode()]);
      await p.setInt(_selectedKey, _sel);
    } catch (_) {}
  }

  Future<void> _load({bool force = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final f = await _api.forecast(_places[_sel], force: force);
      if (!mounted) return;
      setState(() {
        _f = f;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '天気を取ってこられませんでした。ネットにつながっているか確かめてください。';
        _loading = false;
      });
    }
  }

  void _select(int i) {
    setState(() {
      _sel = i;
      _f = null;
    });
    _savePlaces();
    _load();
  }

  Future<void> _addPlace() async {
    final p = await showDialog<Place>(
      context: context,
      builder: (_) => _PlaceSearchDialog(api: _api),
    );
    if (p == null) return;
    final i = _places.indexOf(p);
    if (i >= 0) return _select(i);
    setState(() => _places.add(p));
    _select(_places.length - 1);
  }

  Future<void> _useHere() async {
    try {
      final (lat, lon) = await currentPosition();
      final here = Place('現在地', lat, lon);
      final i = _places.indexWhere((x) => x.name == '現在地');
      setState(() {
        if (i >= 0) {
          _places[i] = here;
        } else {
          _places.insert(0, here);
        }
      });
      _select(i >= 0 ? i : 0);
    } on LocateError catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _remove(int i) {
    if (_places.length <= 1) return;
    setState(() {
      _places.removeAt(i);
      if (_sel >= _places.length) _sel = _places.length - 1;
    });
    _savePlaces();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('天気'),
        actions: [
          IconButton(
            tooltip: '現在地の天気',
            onPressed: _useHere,
            icon: const Icon(Icons.my_location),
          ),
          IconButton(
            tooltip: '新しくする',
            onPressed: () => _load(force: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(force: true),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final (i, p) in _places.indexed)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InputChip(
                            key: ValueKey('weather-place-$i'),
                            label: Text(p.name),
                            avatar: p.name == '現在地'
                                ? const Icon(Icons.my_location, size: 16)
                                : null,
                            selected: i == _sel,
                            showCheckmark: false,
                            onPressed: () => _select(i),
                            onDeleted: _places.length > 1
                                ? () => _remove(i)
                                : null,
                          ),
                        ),
                      ActionChip(
                        key: const ValueKey('weather-add'),
                        avatar: const Icon(Icons.add, size: 18),
                        label: const Text('場所を追加'),
                        onPressed: _addPlace,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_loading && _f == null)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null && _f == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Text(_error!, key: const ValueKey('weather-error')),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => _load(force: true),
                            child: const Text('もう一度'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (_f != null) ...[
                  if (_f!.cachedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Chip(
                        key: const ValueKey('weather-offline'),
                        avatar: const Icon(Icons.cloud_off, size: 18),
                        label: Text(
                          'オフライン：${_f!.cachedAt!.month}/${_f!.cachedAt!.day} '
                          '${_f!.cachedAt!.hour}:${_f!.cachedAt!.minute.toString().padLeft(2, '0')} に取った予報です',
                        ),
                      ),
                    ),
                  _now(_f!),
                  const SizedBox(height: 12),
                  _hourly(_f!),
                  const SizedBox(height: 12),
                  _daily(_f!),
                ],
                const SizedBox(height: 16),
                InkWell(
                  onTap: () => launchUrl(
                    Uri.parse('https://open-meteo.com/'),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    '天気データ：Open-Meteo.com（CC BY 4.0）。予報は目安です。警報などは気象庁の情報を確かめてください。',
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _now(Forecast f) {
    final kind = WeatherKind.of(f.code);
    final today = f.days.isNotEmpty ? f.days.first : null;
    final colors = !f.isDay
        ? const [Color(0xFF233056), Color(0xFF3F4D7A)]
        : WeatherKind.wet(f.code)
        ? const [Color(0xFF546E7A), Color(0xFF78909C)]
        : f.code >= 2
        ? const [Color(0xFF5B8DB8), Color(0xFF8DB3D6)]
        : const [Color(0xFF2F80ED), Color(0xFF56CCF2)];
    const white = Colors.white;
    const soft = Color(0xDDFFFFFF);
    Widget stat(IconData icon, String label, String value) => Expanded(
      child: Column(
        children: [
          Icon(icon, color: soft, size: 20),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(color: white, fontWeight: FontWeight.w700),
          ),
          Text(label, style: const TextStyle(color: soft, fontSize: 11)),
        ],
      ),
    );
    return Container(
      key: const ValueKey('weather-now'),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _places[_sel].name,
            style: const TextStyle(
              color: white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${f.temp.round()}°',
                style: const TextStyle(
                  color: white,
                  fontSize: 64,
                  fontWeight: FontWeight.w300,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          f.isDay ? kind.icon : kind.nightIcon,
                          color: white,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            kind.label,
                            style: const TextStyle(color: white, fontSize: 18),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '体感 ${f.feels.round()}°'
                      '${today == null ? '' : '　最高 ${today.max.round()}° / 最低 ${today.min.round()}°'}',
                      style: const TextStyle(color: soft, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              stat(
                Icons.water_drop_outlined,
                '降水確率',
                '${today?.rainChance ?? 0}%',
              ),
              stat(Icons.opacity, '湿度', '${f.humidity}%'),
              stat(
                Icons.air,
                '風 ${windName(f.windDir)}',
                '${f.wind.toStringAsFixed(1)}m/s',
              ),
              stat(
                Icons.wb_sunny_outlined,
                'UV ${uvLabel(today?.uv ?? 0)}',
                (today?.uv ?? 0).toStringAsFixed(0),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _hourly(Forecast f) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('1時間ごと', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 112,
            child: ListView(
              key: const ValueKey('weather-hourly'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (final (i, h) in f.hours.indexed)
                  SizedBox(
                    width: 58,
                    child: Column(
                      children: [
                        Text(
                          i == 0 ? '今' : '${h.time.hour}時',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Icon(
                          h.isDay
                              ? WeatherKind.of(h.code).icon
                              : WeatherKind.of(h.code).nightIcon,
                          size: 26,
                          color: _iconColor(h.code, h.isDay),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${h.temp.round()}°',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${h.rainChance}%',
                          style: TextStyle(
                            fontSize: 11,
                            color: h.rainChance >= 50
                                ? const Color(0xFF1E88E5)
                                : Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  static const _week = ['月', '火', '水', '木', '金', '土', '日'];

  Widget _daily(Forecast f) {
    if (f.days.isEmpty) return const SizedBox.shrink();
    final lo = f.days.map((d) => d.min).reduce((a, b) => a < b ? a : b);
    final hi = f.days.map((d) => d.max).reduce((a, b) => a > b ? a : b);
    final span = (hi - lo).abs() < 1 ? 1 : hi - lo;
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('7日間', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            for (final (i, d) in f.days.indexed)
              Padding(
                key: ValueKey('weather-day-$i'),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        i == 0
                            ? '今日'
                            : i == 1
                            ? '明日'
                            : '${d.date.month}/${d.date.day}(${_week[d.date.weekday - 1]})',
                        style: TextStyle(
                          fontSize: 13,
                          color: d.date.weekday == 7
                              ? const Color(0xFFD32F2F)
                              : d.date.weekday == 6
                              ? const Color(0xFF1976D2)
                              : null,
                        ),
                      ),
                    ),
                    Icon(
                      WeatherKind.of(d.code).icon,
                      color: _iconColor(d.code, true),
                      size: 24,
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${d.rainChance}%',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          color: d.rainChance >= 50
                              ? const Color(0xFF1E88E5)
                              : cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 32,
                      child: Text(
                        '${d.min.round()}°',
                        textAlign: TextAlign.right,
                        style: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (_, c) {
                          final w = c.maxWidth;
                          final left = (d.min - lo) / span * w;
                          final width = ((d.max - d.min) / span * w).clamp(
                            6.0,
                            w,
                          );
                          return SizedBox(
                            height: 6,
                            child: Stack(
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                Positioned(
                                  left: left.clamp(0.0, w - width),
                                  width: width,
                                  top: 0,
                                  bottom: 0,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF4FC3F7),
                                          Color(0xFFFFB74D),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 32,
                      child: Text(
                        '${d.max.round()}°',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static Color _iconColor(int code, bool day) {
    if (!day && code <= 2) return const Color(0xFF5C6BC0);
    if (code <= 1) return const Color(0xFFF9A825);
    if (code == 2) return const Color(0xFFFFB300);
    if (code >= 95) return const Color(0xFF7E57C2);
    if (code >= 71 && code <= 86 && code != 80 && code != 81 && code != 82) {
      return const Color(0xFF4FC3F7);
    }
    if (WeatherKind.wet(code)) return const Color(0xFF1E88E5);
    return const Color(0xFF90A4AE);
  }
}

/// 地名を探して1つ選ぶ
class _PlaceSearchDialog extends StatefulWidget {
  const _PlaceSearchDialog({required this.api});
  final WeatherApi api;

  @override
  State<_PlaceSearchDialog> createState() => _PlaceSearchDialogState();
}

class _PlaceSearchDialogState extends State<_PlaceSearchDialog> {
  final _q = TextEditingController();
  List<Place>? _hits;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.api.search(q);
      if (!mounted) return;
      setState(() {
        _hits = r;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '探せませんでした。ネットにつながっているか確かめてください。';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('場所を追加'),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('weather-search'),
            controller: _q,
            autofocus: true,
            decoration: InputDecoration(
              hintText: '市区町村や都市の名前（例：横浜、札幌、パリ）',
              suffixIcon: IconButton(
                onPressed: _search,
                icon: const Icon(Icons.search),
              ),
            ),
            onSubmitted: (_) => _search(),
          ),
          const SizedBox(height: 8),
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!),
          if (_hits != null && _hits!.isEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text('見つかりませんでした。ちがう書き方でためしてください。'),
            ),
          if (_hits != null)
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in _hits!)
                    ListTile(
                      title: Text(p.name),
                      subtitle: Text(p.detail),
                      onTap: () => Navigator.pop(context, p),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('やめる'),
      ),
    ],
  );
}
