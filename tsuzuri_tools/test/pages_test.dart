import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart';

Widget _app(Widget w) => MaterialApp(home: w);

http.Response _json(Object o) =>
    http.Response.bytes(utf8.encode(jsonEncode(o)), 200);

class _FakeEngine implements TranslateEngine {
  final calls = <(String, String, String)>[];
  @override
  String get name => 'テスト';
  @override
  String get notice => '';
  @override
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  }) async {
    calls.add((text, from, to));
    return '[$to] $text';
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('電卓：キーで式を入れて計算し、履歴に残る', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    await t.pumpWidget(_app(const CalculatorPage()));
    for (final k in ['1', '2', '×', '(', '3', '+', '4', ')']) {
      await t.tap(find.byKey(ValueKey('calc-key-$k')));
    }
    await t.pump();
    expect(find.text('= 84'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('calc-key-=')));
    await t.pump();
    expect(find.text('12×(3+4) = 84'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('calc-key-÷')));
    await t.tap(find.byKey(const ValueKey('calc-key-0')));
    await t.tap(find.byKey(const ValueKey('calc-key-=')));
    await t.pump();
    expect(find.text('0 で割ることはできません'), findsOneWidget);
    // 関数電卓
    await t.tap(find.byKey(const ValueKey('calc-key-C')));
    await t.tap(find.byKey(const ValueKey('calc-sci')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('calc-key-sin')));
    await t.tap(find.byKey(const ValueKey('calc-key-3')));
    await t.tap(find.byKey(const ValueKey('calc-key-0')));
    await t.tap(find.byKey(const ValueKey('calc-key-)')));
    await t.tap(find.byKey(const ValueKey('calc-key-=')));
    await t.pump();
    expect(find.widgetWithText(TextField, '0.5'), findsOneWidget);
  });

  testWidgets('翻訳：言語を選んで訳し、自動判定もする', (t) async {
    final e = _FakeEngine();
    await t.pumpWidget(_app(TranslatorPage(engine: e)));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('trans-input')), 'こんにちは');
    await t.tap(find.byKey(const ValueKey('trans-quick-ko')));
    await t.pumpAndSettle();
    expect(e.calls.last, ('こんにちは', 'ja', 'ko'));
    expect(find.text('[ko] こんにちは'), findsOneWidget);
    expect(find.textContaining('自動（日本語）'), findsOneWidget);
    // 行き先の言語を一覧から選ぶ
    await t.tap(find.byKey(const ValueKey('trans-to')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('lang-it')));
    await t.pumpAndSettle();
    expect(e.calls.last.$3, 'it');
    // 入れかえ
    await t.tap(find.byKey(const ValueKey('trans-swap')));
    await t.pump();
    expect(find.widgetWithText(TextField, '[it] こんにちは'), findsOneWidget);
  });

  test('言語の自動判定と、長い文の分け方', () {
    expect(detectLang('안녕하세요'), 'ko');
    expect(detectLang('你好世界'), 'zh-CN');
    expect(detectLang('我們是學生'), 'zh-TW');
    expect(detectLang('Привет'), 'ru');
    expect(detectLang('¿Dónde está?'), 'es');
    expect(detectLang('Hello'), 'en');
    final parts = splitForRequest('あ。' * 200, 450);
    expect(parts.every((p) => utf8.encode(p).length <= 450), isTrue);
    expect(parts.join(), 'あ。' * 200);
  });

  test('MyMemory：文ごとに送り、改行を残し、使い切りを伝える', () async {
    final sent = <String>[];
    final ok = MyMemoryEngine(
      client: MockClient((r) async {
        sent.add(r.url.queryParameters['q']!);
        expect(r.url.queryParameters['langpair'], 'ja|en');
        return _json({
          'responseStatus': 200,
          'responseData': {
            'translatedText': 'T(${r.url.queryParameters['q']})',
          },
        });
      }),
    );
    expect(
      await ok.translate('一行目\n\n二行目', from: 'ja', to: 'en'),
      'T(一行目)\n\nT(二行目)',
    );
    expect(sent, ['一行目', '二行目']);
    final quota = MyMemoryEngine(
      client: MockClient((_) async => http.Response('', 429)),
    );
    expect(
      () => quota.translate('a', from: 'en', to: 'ja'),
      throwsA(isA<TranslateError>()),
    );
  });

  final forecastJson = {
    'current': {
      'time': '2026-12-29T10:00',
      'temperature_2m': 8.4,
      'relative_humidity_2m': 45,
      'apparent_temperature': 5.1,
      'precipitation': 0,
      'weather_code': 2,
      'wind_speed_10m': 3.2,
      'wind_direction_10m': 315,
      'is_day': 1,
    },
    'hourly': {
      'time': [
        for (var h = 0; h < 48; h++)
          '2026-12-${29 + h ~/ 24}T${(h % 24).toString().padLeft(2, '0')}:00',
      ],
      'temperature_2m': [for (var h = 0; h < 48; h++) 5 + h % 10],
      'precipitation_probability': [for (var h = 0; h < 48; h++) h % 7 * 10],
      'weather_code': [for (var h = 0; h < 48; h++) h % 3],
      'is_day': [
        for (var h = 0; h < 48; h++) h % 24 >= 7 && h % 24 < 17 ? 1 : 0,
      ],
    },
    'daily': {
      'time': [for (var d = 0; d < 7; d++) '2027-01-0${d + 1}'],
      'weather_code': [0, 3, 61, 71, 95, 2, 1],
      'temperature_2m_max': [10, 9, 7, 3, 12, 11, 10],
      'temperature_2m_min': [2, 1, 3, -2, 5, 4, 2],
      'precipitation_probability_max': [0, 10, 80, 60, 70, 20, 0],
      'precipitation_sum': [0, 0, 12, 4, 20, 0, 0],
      'uv_index_max': [2.1, 1.5, 0.8, 0.5, 1.2, 2.5, 3.0],
      'sunrise': [for (var d = 0; d < 7; d++) '2027-01-0${d + 1}T06:50'],
      'sunset': [for (var d = 0; d < 7; d++) '2027-01-0${d + 1}T16:40'],
    },
  };

  testWidgets('天気：今の天気・1時間ごと・7日間を出し、場所を探して足せる', (t) async {
    final api = WeatherApi(
      client: MockClient((r) async {
        if (r.url.host.startsWith('geocoding')) {
          return _json({
            'results': [
              {
                'name': '札幌市',
                'latitude': 43.06,
                'longitude': 141.35,
                'admin1': '北海道',
                'country': '日本',
              },
            ],
          });
        }
        return _json(forecastJson);
      }),
    );
    await t.binding.setSurfaceSize(const Size(420, 1400));
    await t.pumpWidget(_app(WeatherToolPage(api: api)));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('weather-now')),
        matching: find.text('8°'),
      ),
      findsOneWidget,
    );
    expect(find.text('晴れ時々くもり'), findsOneWidget);
    expect(find.textContaining('北西'), findsOneWidget);
    expect(find.byKey(const ValueKey('weather-day-6')), findsOneWidget);
    expect(find.text('今'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('weather-add')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('weather-search')), '札幌');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    await t.tap(find.text('札幌市'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('weather-place-1')), findsOneWidget);
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList('tools_weather_places'), hasLength(2));
  });

  testWidgets('天気：つながらないときは、もう一度のボタン', (t) async {
    final api = WeatherApi(
      client: MockClient((_) async => http.Response('', 500)),
    );
    await t.pumpWidget(_app(WeatherToolPage(api: api)));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('weather-error')), findsOneWidget);
  });

  testWidgets('天気：ネットがないときは、前に取った予報を出す', (t) async {
    var online = true;
    final api = WeatherApi(
      client: MockClient((_) async {
        if (!online) throw Exception('offline');
        return _json(forecastJson);
      }),
    );
    await t.pumpWidget(_app(WeatherToolPage(api: api)));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('weather-offline')), findsNothing);
    online = false;
    await t.tap(find.byTooltip('新しくする'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('weather-offline')), findsOneWidget);
    expect(find.text('晴れ時々くもり'), findsOneWidget);
  });

  testWidgets('翻訳：ネットがないときは、端末の辞書で訳す', (t) async {
    final engine = MyMemoryEngine(
      client: MockClient((_) async => throw Exception('offline')),
    );
    await t.pumpWidget(
      _app(
        TranslatorPage(
          engine: engine,
          offline: (text, from, to) async => text == 'apple' ? 'りんご' : null,
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('trans-input')), 'apple');
    await t.tap(find.byKey(const ValueKey('trans-quick-ja')));
    await t.pumpAndSettle();
    expect(find.text('りんご'), findsOneWidget);
    expect(find.textContaining('端末の辞書'), findsOneWidget);
  });
}
