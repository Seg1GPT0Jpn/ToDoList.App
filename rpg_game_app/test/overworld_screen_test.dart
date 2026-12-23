import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game_app/overworld/overworld_screen.dart';

import 'harness.dart';

void main() {
  testWidgets('ツヅリ大陸：はじまりの町から始まり、大陸の地図が開ける', (t) async {
    await openScreen(t, const OverworldScreen(), size: const Size(420, 900));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(
      t.widget<Text>(find.byKey(const ValueKey('ow-area-name'))).data,
      'はじまりの町',
    );
    expect(find.byKey(const ValueKey('ow-stick')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('ow-map')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('ow-area-start_town')), findsOneWidget);
    expect(find.text('？？？'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
