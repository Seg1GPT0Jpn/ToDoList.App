import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/study/grammar_course_screen.dart';

import 'harness.dart';

void main() {
  testWidgets('入試文法：単元の一覧と授業プリントが開ける', (t) async {
    await openScreen(
      t,
      const Scaffold(body: GrammarCourseTab()),
      size: const Size(420, 1400),
    );
    final first = GrammarCourse.units.first;
    expect(find.byKey(ValueKey('gx-unit-${first.key}')), findsOneWidget);
    await t.tap(find.byKey(ValueKey('gx-note-${first.key}')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text(first.summary), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('よくある間違い'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('よくある間違い'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('入試ではこう問われる'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('入試ではこう問われる'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('どの単元も問題が50問以上ある', () {
    for (final u in GrammarCourse.units) {
      expect(u.questionCount, greaterThanOrEqualTo(50), reason: u.key);
      expect(u.sections, isNotEmpty);
    }
  });
}
