/// 天気予報（Open-Meteo、キー不要・無料。データは CC BY 4.0）
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// 地名と位置
class Place {
  const Place(this.name, this.lat, this.lon, {this.detail = ''});

  final String name;
  final double lat;
  final double lon;

  /// 都道府県・国など（候補を見分ける用）
  final String detail;

  String encode() => '$name\u0001$lat\u0001$lon\u0001$detail';

  static Place? decode(String s) {
    final p = s.split('\u0001');
    if (p.length < 3) return null;
    final lat = double.tryParse(p[1]), lon = double.tryParse(p[2]);
    if (lat == null || lon == null) return null;
    return Place(p[0], lat, lon, detail: p.length > 3 ? p[3] : '');
  }

  @override
  bool operator ==(Object other) =>
      other is Place &&
      (other.lat - lat).abs() < 1e-3 &&
      (other.lon - lon).abs() < 1e-3;
  @override
  int get hashCode => Object.hash((lat * 100).round(), (lon * 100).round());
}

/// 天気の種類（WMO の天気コードから）
class WeatherKind {
  const WeatherKind(this.label, this.icon, this.nightIcon);
  final String label;
  final IconData icon;
  final IconData nightIcon;

  static WeatherKind of(int code) => switch (code) {
    0 => const WeatherKind('快晴', Icons.wb_sunny, Icons.nightlight_round),
    1 => const WeatherKind('晴れ', Icons.wb_sunny, Icons.nightlight_round),
    2 => const WeatherKind('晴れ時々くもり', Icons.wb_cloudy, Icons.nights_stay),
    3 => const WeatherKind('くもり', Icons.cloud, Icons.cloud),
    45 || 48 => const WeatherKind('霧', Icons.foggy, Icons.foggy),
    51 || 53 || 55 => const WeatherKind('霧雨', Icons.grain, Icons.grain),
    56 || 57 => const WeatherKind('凍る霧雨', Icons.grain, Icons.grain),
    61 => const WeatherKind('小雨', Icons.umbrella, Icons.umbrella),
    63 => const WeatherKind('雨', Icons.umbrella, Icons.umbrella),
    65 => const WeatherKind('強い雨', Icons.umbrella, Icons.umbrella),
    66 || 67 => const WeatherKind('凍る雨', Icons.umbrella, Icons.umbrella),
    71 => const WeatherKind('小雪', Icons.ac_unit, Icons.ac_unit),
    73 => const WeatherKind('雪', Icons.ac_unit, Icons.ac_unit),
    75 => const WeatherKind('大雪', Icons.ac_unit, Icons.ac_unit),
    77 => const WeatherKind('霧雪', Icons.ac_unit, Icons.ac_unit),
    80 => const WeatherKind('にわか雨', Icons.water_drop, Icons.water_drop),
    81 => const WeatherKind('強いにわか雨', Icons.water_drop, Icons.water_drop),
    82 => const WeatherKind('激しいにわか雨', Icons.water_drop, Icons.water_drop),
    85 || 86 => const WeatherKind('にわか雪', Icons.ac_unit, Icons.ac_unit),
    95 => const WeatherKind('雷雨', Icons.thunderstorm, Icons.thunderstorm),
    96 || 99 => const WeatherKind(
      'ひょうをともなう雷雨',
      Icons.thunderstorm,
      Icons.thunderstorm,
    ),
    _ => const WeatherKind('—', Icons.help_outline, Icons.help_outline),
  };

  /// 雨・雪の天気か
  static bool wet(int code) => code >= 51;
}

class HourWeather {
  const HourWeather(
    this.time,
    this.temp,
    this.rainChance,
    this.code,
    this.isDay,
  );
  final DateTime time;
  final double temp;
  final int rainChance;
  final int code;
  final bool isDay;
}

class DayWeather {
  const DayWeather({
    required this.date,
    required this.code,
    required this.max,
    required this.min,
    required this.rainChance,
    required this.rainSum,
    required this.uv,
    this.sunrise,
    this.sunset,
  });
  final DateTime date;
  final int code;
  final double max;
  final double min;
  final int rainChance;
  final double rainSum;
  final double uv;
  final DateTime? sunrise;
  final DateTime? sunset;
}

class Forecast {
  Forecast({
    required this.temp,
    required this.feels,
    required this.humidity,
    required this.wind,
    required this.windDir,
    required this.precip,
    required this.code,
    required this.isDay,
    required this.hours,
    required this.days,
    required this.time,
  });

  final double temp;
  final double feels;
  final int humidity;

  /// 風速（m/s）
  final double wind;
  final double windDir;
  final double precip;
  final int code;
  final bool isDay;
  final List<HourWeather> hours;
  final List<DayWeather> days;
  final DateTime time;

  /// ネットがなく、前に取った予報を出しているとき、その取った時刻
  DateTime? cachedAt;

  static Forecast parse(Map<String, dynamic> j) {
    final c = j['current'] as Map<String, dynamic>;
    final h = j['hourly'] as Map<String, dynamic>;
    final d = j['daily'] as Map<String, dynamic>;
    double dv(Object? v) => (v as num?)?.toDouble() ?? 0;
    int iv(Object? v) => (v as num?)?.round() ?? 0;
    List<T> col<T>(Map<String, dynamic> m, String k, T Function(Object?) f) => [
      for (final v in (m[k] as List? ?? const [])) f(v),
    ];
    final now = DateTime.parse(c['time'] as String);
    final ht = col(h, 'time', (v) => DateTime.parse(v as String));
    final htemp = col(h, 'temperature_2m', dv);
    final hrain = col(h, 'precipitation_probability', iv);
    final hcode = col(h, 'weather_code', iv);
    final hday = col(h, 'is_day', iv);
    final hours = <HourWeather>[
      for (var i = 0; i < ht.length; i++)
        if (!ht[i].isBefore(DateTime(now.year, now.month, now.day, now.hour)))
          HourWeather(
            ht[i],
            htemp[i],
            i < hrain.length ? hrain[i] : 0,
            i < hcode.length ? hcode[i] : 0,
            i < hday.length ? hday[i] == 1 : true,
          ),
    ];
    final dt = col(d, 'time', (v) => DateTime.parse(v as String));
    final dcode = col(d, 'weather_code', iv);
    final dmax = col(d, 'temperature_2m_max', dv);
    final dmin = col(d, 'temperature_2m_min', dv);
    final drain = col(d, 'precipitation_probability_max', iv);
    final dsum = col(d, 'precipitation_sum', dv);
    final duv = col(d, 'uv_index_max', dv);
    final drise = col(
      d,
      'sunrise',
      (v) => v == null ? null : DateTime.tryParse(v as String),
    );
    final dset = col(
      d,
      'sunset',
      (v) => v == null ? null : DateTime.tryParse(v as String),
    );
    return Forecast(
      temp: dv(c['temperature_2m']),
      feels: dv(c['apparent_temperature']),
      humidity: iv(c['relative_humidity_2m']),
      wind: dv(c['wind_speed_10m']),
      windDir: dv(c['wind_direction_10m']),
      precip: dv(c['precipitation']),
      code: iv(c['weather_code']),
      isDay: iv(c['is_day']) == 1,
      time: now,
      hours: hours.take(24).toList(),
      days: [
        for (var i = 0; i < dt.length; i++)
          DayWeather(
            date: dt[i],
            code: dcode[i],
            max: dmax[i],
            min: dmin[i],
            rainChance: i < drain.length ? drain[i] : 0,
            rainSum: i < dsum.length ? dsum[i] : 0,
            uv: i < duv.length ? duv[i] : 0,
            sunrise: i < drise.length ? drise[i] : null,
            sunset: i < dset.length ? dset[i] : null,
          ),
      ],
    );
  }
}

/// 風向き（度）→ 16方位
String windName(double deg) {
  const names = [
    '北',
    '北北東',
    '北東',
    '東北東',
    '東',
    '東南東',
    '南東',
    '南南東',
    '南',
    '南南西',
    '南西',
    '西南西',
    '西',
    '西北西',
    '北西',
    '北北西',
  ];
  return names[((deg % 360) / 22.5).round() % 16];
}

/// UV 指数の目安
String uvLabel(double uv) => uv < 3
    ? '弱い'
    : uv < 6
    ? '中程度'
    : uv < 8
    ? '強い'
    : uv < 11
    ? '非常に強い'
    : '極端に強い';

class WeatherApi {
  WeatherApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  /// アプリの中で使いまわす（同じ場所を15分のあいだは取りなおさない）
  static final shared = WeatherApi();

  final Map<Place, (DateTime, Forecast)> _cache = {};

  Future<Forecast> forecast(Place p, {bool force = false}) async {
    final hit = _cache[p];
    if (!force &&
        hit != null &&
        DateTime.now().difference(hit.$1) < const Duration(minutes: 15)) {
      return hit.$2;
    }
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${p.lat}',
      'longitude': '${p.lon}',
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m,wind_direction_10m,is_day',
      'hourly': 'temperature_2m,precipitation_probability,weather_code,is_day',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,uv_index_max,sunrise,sunset',
      'timezone': 'auto',
      'forecast_days': '7',
      'wind_speed_unit': 'ms',
    });
    final key =
        'tools_weather_last_${p.lat.toStringAsFixed(2)}_${p.lon.toStringAsFixed(2)}';
    try {
      final res = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw Exception('weather ${res.statusCode}');
      final body = utf8.decode(res.bodyBytes);
      final f = Forecast.parse(jsonDecode(body) as Map<String, dynamic>);
      _cache[p] = (DateTime.now(), f);
      // ネットがないときのために、最後に取った予報を残す
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          key,
          '${DateTime.now().millisecondsSinceEpoch}\n$body',
        );
      } catch (_) {}
      return f;
    } catch (e) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString(key);
        if (saved != null) {
          final i = saved.indexOf('\n');
          final f = Forecast.parse(
            jsonDecode(saved.substring(i + 1)) as Map<String, dynamic>,
          );
          f.cachedAt = DateTime.fromMillisecondsSinceEpoch(
            int.parse(saved.substring(0, i)),
          );
          return f;
        }
      } catch (_) {}
      rethrow;
    }
  }

  /// 地名を探す（日本語の名前で返す）
  Future<List<Place>> search(String name) async {
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': name.trim(),
      'count': '10',
      'language': 'ja',
      'format': 'json',
    });
    final res = await _client.get(uri).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('geocoding ${res.statusCode}');
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return [
      for (final r in (j['results'] as List? ?? const []))
        Place(
          r['name'] as String,
          (r['latitude'] as num).toDouble(),
          (r['longitude'] as num).toDouble(),
          detail: [r['admin1'], r['country']].whereType<String>().join('・'),
        ),
    ];
  }
}
