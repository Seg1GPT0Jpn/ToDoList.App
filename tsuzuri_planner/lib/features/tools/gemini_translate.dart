import 'package:firebase_ai/firebase_ai.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart';

import '../../planner_firebase.dart';

/// Gemini（Firebase AI Logic、無料枠）で翻訳する。使えないときは MyMemory にもどる
class GeminiTranslateEngine implements TranslateEngine {
  @override
  String get name => 'Gemini';

  @override
  String get notice =>
      '入力した文は、翻訳のために Google の生成AI（Gemini）に送られます。'
      '名前や住所など、人に知られたくないことは入れないでください。';

  static const _english = {
    'ja': 'Japanese',
    'en': 'English',
    'zh-CN': 'Simplified Chinese',
    'zh-TW': 'Traditional Chinese',
    'ko': 'Korean',
    'fr': 'French',
    'it': 'Italian',
    'pt': 'Portuguese',
    'es': 'Spanish',
    'de': 'German',
    'ru': 'Russian',
    'ar': 'Arabic',
    'hi': 'Hindi',
    'id': 'Indonesian',
    'vi': 'Vietnamese',
    'th': 'Thai',
    'tr': 'Turkish',
    'nl': 'Dutch',
    'pl': 'Polish',
    'sv': 'Swedish',
    'uk': 'Ukrainian',
    'el': 'Greek',
    'he': 'Hebrew',
    'ms': 'Malay',
    'tl': 'Filipino',
    'fi': 'Finnish',
    'da': 'Danish',
    'no': 'Norwegian',
    'cs': 'Czech',
    'hu': 'Hungarian',
  };

  @override
  Future<String> translate(
    String text, {
    required String from,
    required String to,
  }) async {
    final app = PlannerFirebase.app;
    if (app == null) throw const TranslateError('Gemini を使えません');
    final model = FirebaseAI.googleAI(app: app).generativeModel(
      model: 'gemini-3.8-flash',
      systemInstruction: Content.system(
        'You are a professional translator. Translate the user text from '
        '${_english[from] ?? from} to ${_english[to] ?? to}. '
        'Keep the meaning, tone and line breaks. Output only the translation, '
        'with no notes, quotes or explanations.',
      ),
    );
    final r = await model
        .generateContent([Content.text(text)])
        .timeout(const Duration(seconds: 30));
    final t = r.text?.trim();
    if (t == null || t.isEmpty) throw const TranslateError('翻訳できませんでした');
    return t;
  }
}
