import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/app/settings.dart';
import 'package:rpg_game_app/meta/home_feature_store.dart';
import 'package:rpg_game_app/meta/home_sections.dart';
import 'package:rpg_game_app/world/world_map_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'harness.dart';

Future<void> _frames(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// まとまりのタイルを画面に出してから押す
Future<void> _open(WidgetTester t, String key) async {
  final f = find.byKey(ValueKey(key));
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
}

void main() {
  testWidgets('はじめての人：機能は少しだけ。クリアすると「NEW」つきで増える', (t) async {
    final s = await openScreen(
      t,
      const WorldMapScreen(),
      size: const Size(420, 2400),
    );
    await _frames(t);
    // ホームの下に、6つのまとまりが並ぶ（最初は RPG）
    for (final sec in HomeSection.values) {
      expect(find.byKey(ValueKey('home-section-${sec.name}')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('home-section-body-rpg')), findsOneWidget);
    // 記録・設定のまとまりに、クラスルームと設定
    await _open(t, 'home-section-records');
    await _frames(t, 4);
    expect(
      find.byKey(const ValueKey('home-feature-classroom')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('home-feature-settings')), findsOneWidget);
    // 対戦・ゲームに、週替わり単語バトルとワードシティ
    await _open(t, 'home-section-play');
    await _frames(t, 4);
    expect(find.byKey(const ValueKey('home-feature-contest')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-feature-versus')), findsNothing);
    expect(find.byKey(const ValueKey('home-wordcity')), findsOneWidget);
    // 便利グッズに、オフライン検索
    await _open(t, 'home-section-tools');
    await _frames(t, 4);
    expect(
      find.byKey(const ValueKey('home-feature-offline_search')),
      findsOneWidget,
    );
    // つづり（学校生活アプリ）も、便利グッズから開ける
    expect(
      find.byKey(const ValueKey('home-feature-tsuzuri_planner')),
      findsOneWidget,
    );
    // まだ出ていない機能しかないまとまりは、次に何が出るかを案内する
    await _open(t, 'home-section-common');
    await _frames(t, 4);
    expect(find.byKey(const ValueKey('home-feature-commonTest')), findsNothing);
    expect(find.textContaining('「共通テスト遺跡」が出ます'), findsOneWidget);
    expect(find.text('模擬試験の空'), findsNothing);
    expect(find.textContaining('エリアをあと 1 つクリアすると「復習の塔」'), findsOneWidget);
    // クエストは、まだ遊んでいない教科（音楽など）を出さない
    expect(find.textContaining('音楽で'), findsNothing);
    expect(find.textContaining('音楽のバトル'), findsNothing);
    // はじめから出ている機能は NEW にしない
    expect(find.byKey(const ValueKey('home-new-classroom')), findsNothing);

    final english = RpgCatalog.world(RpgCatalog.englishWorldId);
    await s.repository.save(
      RpgProgress.initial.copyWith(clearedStageIds: {english.stages.first.id}),
    );
    await _frames(t);
    // 新しく出た機能のあるまとまりには、印がつく
    expect(find.byKey(const ValueKey('home-section-dot-rpg')), findsOneWidget);
    await _open(t, 'home-section-rpg');
    await _frames(t, 2);
    expect(find.byKey(const ValueKey('home-new-reviewTower')), findsOneWidget);
    await s.homeFeatures.markSeen(HomeFeature.reviewTower);
    await _frames(t);
    expect(find.byKey(const ValueKey('home-new-reviewTower')), findsNothing);
    expect(find.byKey(const ValueKey('home-new-story')), findsOneWidget);
  });

  test('前から遊んでいた人：いま出ている機能は NEW にしない', () async {
    SharedPreferences.setMockInitialValues({});
    final store = HomeFeatureStore(await SharedPreferences.getInstance());
    store.prepare(HomeFeature.values.where((f) => f.clears <= 3));
    expect(store.isNew(HomeFeature.library), isFalse);
    expect(store.isNew(HomeFeature.versus), isTrue);
    // 2回目からは上書きしない
    store.prepare(HomeFeature.values);
    expect(store.isNew(HomeFeature.versus), isTrue);
  });

  testWidgets('「すべての機能を表示」にすると全部出る', (t) async {
    final s = await openScreen(
      t,
      const WorldMapScreen(),
      size: const Size(420, 2400),
    );
    await s.settings.update(const AppSettings(allFeatures: true));
    await _frames(t);
    final seen = <String>{};
    for (final g in HomeSection.values) {
      await _open(t, 'home-section-${g.name}');
      await _frames(t, 2);
      for (final f in HomeFeature.values) {
        if (find
            .byKey(ValueKey('home-feature-${f.name}'))
            .evaluate()
            .isNotEmpty) {
          seen.add(f.name);
        }
      }
    }
    expect(seen, {for (final f in HomeFeature.values) f.name});
    expect(find.byKey(const ValueKey('home-next-feature')), findsNothing);
    expect(find.byKey(const ValueKey('home-section-next')), findsNothing);
    await _open(t, 'home-section-exam');
    await _frames(t, 2);
    expect(find.text('模擬試験の空'), findsWidgets);
  });
}
