import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game_app/money/pocket_money.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Future<void> _tapKeys(WidgetTester t, String keys) async {
  for (final k in keys.split('')) {
    await t.tap(find.byKey(ValueKey('pocket-key-$k')));
  }
  await t.pump();
}

void main() {
  test('残高・月の合計・合わせる・消す・元に戻す', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final s = PocketMoneyStore(prefs);
    await s.add(1000, at: DateTime(2026, 12, 1));
    final e = await s.add(-300, at: DateTime(2026, 12, 2));
    await s.add(-50, at: DateTime(2026, 11, 30));
    expect(s.balance, 650);
    expect(s.monthTotals(DateTime(2026, 12)), (1000, 300));
    await s.setBalance(2000);
    expect(s.balance, 2000);
    await s.remove(e.id);
    expect(s.balance, 2300);
    await s.restore(e);
    expect(s.balance, 2000);
    // 保存されていて、読みなおしても同じ
    final again = PocketMoneyStore(prefs);
    expect(again.balance, 2000);
    expect(again.entries.length, 3);
    expect(yen(-12345), '-12,345円');
  });

  testWidgets('金額を押して「使った」「もらった」を押すだけで記録される', (t) async {
    await openScreen(t, const PocketMoneyScreen(), size: const Size(420, 1400));
    await t.pump(const Duration(milliseconds: 100));
    // 金額がないうちは押せない
    expect(
      t
          .widget<ButtonStyleButton>(find.byKey(const ValueKey('pocket-spend')))
          .enabled,
      isFalse,
    );
    await _tapKeys(t, '1000');
    await t.tap(find.byKey(const ValueKey('pocket-get')));
    await t.pump(const Duration(milliseconds: 100));
    await _tapKeys(t, '250');
    await t.tap(find.byKey(const ValueKey('pocket-spend')));
    await t.pump(const Duration(milliseconds: 100));
    expect(
      t.widget<Text>(find.byKey(const ValueKey('pocket-balance-value'))).data,
      '750円',
    );
    expect(find.text('+1,000円'), findsOneWidget);
    expect(find.text('-250円'), findsOneWidget);
    // 打ちまちがいは消せる
    await _tapKeys(t, '12');
    await t.tap(find.byKey(const ValueKey('pocket-key-del')));
    await t.pump();
    expect(
      t.widget<Text>(find.byKey(const ValueKey('pocket-amount'))).data,
      '1円',
    );
  });
}
