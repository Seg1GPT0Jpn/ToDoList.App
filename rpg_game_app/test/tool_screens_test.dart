import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game_app/meta/tool_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('便利グッズの道具：電卓・翻訳・文書・表計算・プレゼンを開ける', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    for (final (k, title) in [
      (ToolKind.calculator, '電卓'),
      (ToolKind.translator, '翻訳'),
      (ToolKind.doc, '文書（Word）'),
      (ToolKind.sheet, '表計算（Excel）'),
      (ToolKind.slides, 'プレゼン（PowerPoint）'),
    ]) {
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: ToolScreen(k)));
      await t.pumpAndSettle();
      expect(find.widgetWithText(AppBar, title), findsOneWidget, reason: k.name);
    }
  });
}
