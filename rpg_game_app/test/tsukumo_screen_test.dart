import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/overworld/tsukumo_ui.dart';

import 'harness.dart';

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('つくもの画面：連れている仲間をはずして、別の仲間を連れていける', (t) async {
    var p = RpgProgress.initial;
    for (final look in ['sticky', 'eraser', 'pencil', 'ruler']) {
      p = TsukumoBox.add(
        p,
        EnemyDef(id: look, name: '魔物$look', maxHp: 1, attack: 1, look: look),
      );
    }
    final s = await openScreen(
      t,
      const TsukumoScreen(),
      prefs: {'rpg_progress_v1': jsonEncode(p.toMap())},
      size: const Size(420, 1200),
    );
    await _frames(t);
    expect(find.text('仲間の箱（4/30）'), findsOneWidget);
    final first = p.tsukumoParty.first;
    final fourth = p.tsukumo.keys.firstWhere(
      (k) => !p.tsukumoParty.contains(k),
    );
    // 連れている1体目をはずす
    await t.tap(find.byKey(ValueKey('tk-party-$first')));
    await _frames(t);
    await t.tap(find.byKey(const ValueKey('tk-toggle')));
    await _frames(t);
    // 4体目を連れていく
    await t.tap(find.byKey(ValueKey('tk-box-$fourth')));
    await _frames(t);
    await t.tap(find.byKey(const ValueKey('tk-toggle')));
    await _frames(t);
    final saved = await s.repository.load();
    expect(saved.tsukumoParty, contains(fourth));
    expect(saved.tsukumoParty, isNot(contains(first)));
    expect(t.takeException(), isNull);
  });

  testWidgets('仲間になりたがる画面で「仲間にする」を選べる', (t) async {
    await openScreen(t, const SizedBox());
    final ctx = t.element(find.byType(SizedBox).first);
    bool? result;
    showBefriendDialog(
      ctx,
      const EnemyDef(
        id: 'x',
        name: 'フセンジャー',
        maxHp: 1,
        attack: 1,
        look: 'sticky',
      ),
      full: false,
    ).then((v) => result = v);
    await _frames(t);
    expect(find.textContaining('仲間になりたそうに'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('tk-yes')));
    await _frames(t);
    expect(result, isTrue);
  });
}
