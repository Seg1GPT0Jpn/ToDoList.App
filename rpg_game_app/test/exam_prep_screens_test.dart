import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game_app/study/exam_prep_screens.dart';

import 'harness.dart';

void main() {
  testWidgets('苦手の演習：まだ答えていなければ案内を出す', (t) async {
    await openScreen(t, const WeakPracticeScreen());
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('weak-empty')), findsOneWidget);
  });

  testWidgets('志望校ごとの演習：タイプを選ぶと科目ごとの演習が出て、次も覚えている', (t) async {
    final s = await openScreen(
      t,
      const TargetSchoolScreen(),
      size: const Size(420, 1600),
    );
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('target-plan-math')), findsNothing);
    await t.tap(find.byKey(const ValueKey('target-preset-private_ri')));
    await t.pump(const Duration(milliseconds: 100));
    for (final id in ['english', 'math', 'science']) {
      expect(find.byKey(ValueKey('target-plan-$id')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('target-plan-japanese')), findsNothing);
    // 私立は共通テストを使わない
    expect(find.byKey(const ValueKey('target-common')), findsNothing);
    // 科目を足す
    await t.tap(find.byKey(const ValueKey('target-subject-japanese')));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('target-plan-japanese')), findsOneWidget);
    expect(s.personalBooks.prefs.getStringList('target_school_subjects'), [
      'english',
      'math',
      'japanese',
      'science',
    ]);
  });
}
