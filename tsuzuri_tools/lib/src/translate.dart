/// 文章の翻訳（エンジンは差しかえられる）。
///
/// ふだんは無料の MyMemory（https://mymemory.translated.net/ 、キー不要）を使う。
/// つづりでは Gemini（Firebase AI Logic）のエンジンを渡し、使えないときは MyMemory にもどる。
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

/// 翻訳できる言語
class TransLang {
  const TransLang(this.code, this.name);

  /// MyMemory の言語コード（ISO 639-1、中国語は zh-CN / zh-TW）
  final String code;
  final String name;

  static const auto = TransLang('auto', '自動で判定');

  static const all = [
    TransLang('ja', '日本語'),
    TransLang('en', '英語'),
    TransLang('zh-CN', '中国語（簡体字）'),
    TransLang('zh-TW', '中国語（繁体字）'),
    TransLang('ko', '韓国語'),
    TransLang('fr', 'フランス語'),
    TransLang('it', 'イタリア語'),
    TransLang('pt', 'ポルトガル語'),
    TransLang('es', 'スペイン語'),
    TransLang('de', 'ドイツ語'),
    TransLang('ru', 'ロシア語'),
    TransLang('ar', 'アラビア語'),
    TransLang('hi', 'ヒンディー語'),
    TransLang('id', 'インドネシア語'),
    TransLang('vi', 'ベトナム語'),
    TransLang('th', 'タイ語'),
    TransLang('tr', 'トルコ語'),
    TransLang('nl', 'オランダ語'),
    TransLang('pl', 'ポーランド語'),
    TransLang('sv', 'スウェーデン語'),
    TransLang('uk', 'ウクライナ語'),
    TransLang('el', 'ギリシャ語'),
    TransLang('he', 'ヘブライ語'),
    TransLang('ms', 'マレー語'),
    TransLang('tl', 'フィリピノ語'),
    TransLang('fi', 'フィンランド語'),
    TransLang('da', 'デンマーク語'),
    TransLang('no', 'ノルウェー語'),
    TransLang('cs', 'チェコ語'),
    TransLang('hu', 'ハンガリー語'),
  ];

  static TransLang of(String code) => code == 'auto'
      ? auto
      : all.firstWhere((l) => l.code == code, orElse: () => all[1]);

  @override
  bool operator ==(Object other) => other is TransLang && other.code == code;
  @override
  int get hashCode => code.hashCode;
}

/// 文字の種類から言語を推しはかる（ラテン文字だけのときは英語とみなす）
String detectLang(String text) {
  int n(RegExp r) => r.allMatches(text).length;
  final kana = n(RegExp(r'[\u3040-\u30ff]'));
  final hangul = n(RegExp(r'[\uac00-\ud7af\u1100-\u11ff]'));
  final han = n(RegExp(r'[\u4e00-\u9fff]'));
  if (kana > 0) return 'ja';
  if (hangul > 0) return 'ko';
  if (han > 0) {
    // 繁体字にしかない字がまざっていれば繁体字
    final trad = n(RegExp(r'[們這個來說時會對國學經為與後點]'));
    return trad > 0 ? 'zh-TW' : 'zh-CN';
  }
  if (n(RegExp(r'[\u0400-\u04ff]')) > 0) {
    return n(RegExp(r'[іїєґ]')) > 0 ? 'uk' : 'ru';
  }
  if (n(RegExp(r'[\u0600-\u06ff]')) > 0) return 'ar';
  if (n(RegExp(r'[\u0590-\u05ff]')) > 0) return 'he';
  if (n(RegExp(r'[\u0e00-\u0e7f]')) > 0) return 'th';
  if (n(RegExp(r'[\u0900-\u097f]')) > 0) return 'hi';
  if (n(RegExp(r'[\u0370-\u03ff]')) > 0) return 'el';
  final t = text.toLowerCase();
  bool has(String chars) => chars.split('').any(t.contains);
  if (has('ñ¿¡')) return 'es';
  if (has('ãõ')) return 'pt';
  if (has('äöüß')) return 'de';
  if (has('çœèêëàâîïû')) return 'fr';
  return 'en';
}

/// 翻訳できなかったとき
class TranslateError implements Exception {
  const TranslateError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 翻訳のエンジン
abstract class TranslateEngine {
  /// 画面に出す名前（「MyMemory」など）
  String get name;

  /// 入力した文を送る先の説明（画面の下に出す）
  String get notice;

  Future<String> translate(
    String text, {
    required String from,
    required String to,
  });
}

/// MyMemory（無料・キー不要。1回 500 バイトまでなので、文ごとに分けて送る）
class MyMemoryEngine implements TranslateEngine {
  MyMemoryEngine({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  String get name => 'MyMemory';

  @override
  String get notice =>
      '入力した文は、翻訳サービス MyMemory（Translated社）に送られます。'
      '名前や住所など、人に知られたくないことは入れないでください。';

  static const _limit = 450;

  @override
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  }) async {
    if (from == to) return text;
    final out = StringBuffer();
    // 改行はそのまま残し、行ごと・文ごとに送る
    final lines = text.split('\n');
    for (var li = 0; li < lines.length; li++) {
      final line = lines[li];
      if (line.trim().isEmpty) {
        if (li < lines.length - 1) out.write('\n');
        continue;
      }
      final parts = splitForRequest(line, _limit);
      final done = <String>[];
      for (final p in parts) {
        done.add(await _one(p, from, to));
      }
      out.write(done.join(_joiner(to)));
      if (li < lines.length - 1) out.write('\n');
    }
    return out.toString();
  }

  static String _joiner(String lang) =>
      const {'ja', 'zh-CN', 'zh-TW', 'th'}.contains(lang) ? '' : ' ';

  Future<String> _one(String q, String from, String to) async {
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': q,
      'langpair': '$from|$to',
    });
    final http.Response res;
    try {
      res = await _client.get(uri).timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const TranslateError('翻訳サービスにつながりませんでした。ネットにつながっているか確かめてください。');
    }
    if (res.statusCode == 429) {
      throw const TranslateError('今日の無料の翻訳の量を使い切りました。明日また使えます。');
    }
    if (res.statusCode != 200) {
      throw TranslateError('翻訳できませんでした（${res.statusCode}）。');
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final status = j['responseStatus'];
    final data = j['responseData'] as Map<String, dynamic>?;
    final t = (data?['translatedText'] as String?)?.trim() ?? '';
    if ((status is num && status != 200) ||
        (status is String && status != '200') ||
        t.startsWith('MYMEMORY WARNING') ||
        t.startsWith('QUERY LENGTH LIMIT')) {
      if (t.contains('USED ALL AVAILABLE FREE TRANSLATIONS')) {
        throw const TranslateError('今日の無料の翻訳の量を使い切りました。明日また使えます。');
      }
      throw const TranslateError('翻訳できませんでした。少し時間をおいて、もう一度ためしてください。');
    }
    return _unescape(t);
  }

  static String _unescape(String s) => s
      .replaceAll('&#39;', "'")
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}

/// 文の切れ目で、[limit] バイト以下のかたまりに分ける
List<String> splitForRequest(String text, int limit) {
  int bytes(String s) => utf8.encode(s).length;
  if (bytes(text) <= limit) return [text];
  final sentences = RegExp(r'[^。．！？!?.]+[。．！？!?.]*\s*')
      .allMatches(text)
      .map((m) => m[0]!)
      .toList();
  final out = <String>[];
  var cur = '';
  for (final s in sentences) {
    if (bytes(cur + s) <= limit) {
      cur += s;
      continue;
    }
    if (cur.isNotEmpty) out.add(cur.trim());
    cur = '';
    if (bytes(s) <= limit) {
      cur = s;
      continue;
    }
    // 1文が長すぎるときは、文字数で切る
    var piece = '';
    for (final ch in s.runes.map(String.fromCharCode)) {
      if (bytes(piece + ch) > limit) {
        out.add(piece);
        piece = '';
      }
      piece += ch;
    }
    cur = piece;
  }
  if (cur.trim().isNotEmpty) out.add(cur.trim());
  return out;
}

/// 先に [primary] を使い、だめなら [fallback] を使う
class FallbackEngine implements TranslateEngine {
  FallbackEngine(this.primary, this.fallback);

  final TranslateEngine primary;
  final TranslateEngine fallback;
  String _used = '';

  @override
  String get name => _used.isEmpty ? primary.name : _used;

  @override
  String get notice => primary.notice;

  @override
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  }) async {
    try {
      final r = await primary.translate(text, from: from, to: to);
      _used = primary.name;
      return r;
    } catch (_) {
      final r = await fallback.translate(text, from: from, to: to);
      _used = fallback.name;
      return r;
    }
  }
}
