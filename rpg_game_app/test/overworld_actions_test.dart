import 'dart:convert';

import 'package:flame/components.dart' show Vector2;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:rpg_game_app/field/field_game.dart' show tileSize;
import 'package:rpg_game_app/overworld/overworld_game.dart';
import 'package:rpg_game_app/overworld/overworld_screen.dart';

import 'harness.dart';

Future<OverworldGame> _open(WidgetTester t, String area, (int, int) at) async {
  await openScreen(
    t,
    const OverworldScreen(),
    size: const Size(420, 900),
    prefs: {
      OverworldScreen.posKey: jsonEncode({'a': area, 'x': at.$1, 'y': at.$2}),
      // はじめの案内・ライバルは済ませておく（歩くのを止めないように）
      OverworldScreen.introKey: true,
      'rpg_progress_v1': jsonEncode(
        const RpgProgress(
          fieldFlags: {'rival:first', 'rival:second', 'rival:third'},
        ).toMap(),
      ),
    },
  );
  // 地面の絵を作り終えるまで待つ
  for (var i = 0; i < 20; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await t.pump(const Duration(milliseconds: 50));
  }
  final g = OverworldScreen.debugLastGame!;
  expect(g.isLoaded, isTrue);
  g.ambushChance = 0;
  return g;
}

Future<void> _frames(WidgetTester t, int n) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('段差の上から下へ飛びおりられる', (t) async {
    const id = 'south_road';
    final m = Overworld.mapOf(id);
    (int, int)? ledge;
    for (var y = 0; y < m.height && ledge == null; y++) {
      for (var x = 0; x < m.width; x++) {
        if (m.tileAt(x, y) == 'J' && m.tileAt(x, y - 1) != 'J') {
          ledge = (x, y);
          break;
        }
      }
    }
    final (lx, ly) = ledge!;
    final g = await _open(t, id, (lx, ly - 1));
    g.monsters.toList().forEach(g.defeat);
    g.stick = Vector2(0, 0.6);
    await _frames(t, 30);
    g.stick = Vector2.zero();
    await _frames(t, 4);
    expect(g.player.cell.$2, greaterThan(ly));
    expect(t.takeException(), isNull);
  });

  testWidgets('岩は押すと1マス動き、落とし物は歩くと拾える', (t) async {
    const id = 'south_road';
    final m = Overworld.mapOf(id);
    // 右から押せる岩（岩の右と左が歩ける）
    final rock = m.rocks.firstWhere(
      (r) => m.walkable(r.$1 + 1, r.$2) && m.walkable(r.$1 - 1, r.$2),
    );
    final g = await _open(t, id, (rock.$1 + 1, rock.$2));
    g.monsters.toList().forEach(g.defeat);
    g.stick = Vector2(-0.6, 0);
    await _frames(t, 30);
    g.stick = Vector2.zero();
    await _frames(t, 10);
    // 押しつづけると、左へ動いていく
    expect(
      g.rocks.any((r) => r.cell.$2 == rock.$2 && r.cell.$1 < rock.$1),
      isTrue,
    );
    expect(g.rocks.any((r) => r.cell == rock), isFalse);
    // 落とし物の上まで歩く
    final item = g.items.first;
    g.player.position = item.position + Vector2(tileSize * 0.2, 0);
    await _frames(t, 3);
    expect(g.items.contains(item), isFalse);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('水の中へ入ると泳げる', (t) async {
    const id = 'lakeside';
    final m = Overworld.mapOf(id);
    (int, int)? shore;
    for (var y = 1; y < m.height - 1 && shore == null; y++) {
      for (var x = 1; x < m.width - 3; x++) {
        if (m.walkable(x, y) &&
            m.tileAt(x + 1, y) == '~' &&
            m.tileAt(x + 2, y) == '~') {
          shore = (x, y);
          break;
        }
      }
    }
    final g = await _open(t, id, shore!);
    g.monsters.toList().forEach(g.defeat);
    g.stick = Vector2(0.6, 0);
    await _frames(t, 12);
    expect(g.player.swimming, isTrue);
    expect(g.player.cell.$1, greaterThan(shore.$1));
    expect(t.takeException(), isNull);
  });

  testWidgets('バッジが足りない場所へは出られず、必要な数を教えてくれる', (t) async {
    final m = Overworld.mapOf(Overworld.startId);
    final north = m.exits.firstWhere((e) => e.side == Side.north);
    final g = await _open(t, Overworld.startId, (north.middle, 1));
    expect(Overworld.area(north.target).level, greaterThan(8));
    g.stick = Vector2(0, -0.6);
    await _frames(t, 20);
    g.stick = Vector2.zero();
    await _frames(t, 4);
    expect(find.textContaining('町の人に止められた'), findsOneWidget);
    expect(g.player.cell.$2, greaterThanOrEqualTo(0));
    expect(t.takeException(), isNull);
  });

  testWidgets('洞くつ：岩をスイッチにのせると扉が開き、出ると入口の前にもどる', (t) async {
    final cave = CaveDef.all.first;
    final m = Overworld.mapOf(cave.id);
    final exit = m.exits.single;
    final g = await _open(t, cave.id, (exit.middle, m.height - 2));
    expect(g.doorOpen, isFalse);
    g.rocks.first.slideTo(m.find('P')!);
    await _frames(t, 40);
    expect(g.doorOpen, isTrue);
    expect(find.textContaining('ゴゴゴ'), findsOneWidget);
    // 会話を閉じてから、下の出口へ歩く
    for (var i = 0; i < 5; i++) {
      final talk = find.byKey(const ValueKey('ow-talk'));
      if (talk.evaluate().isEmpty) break;
      await t.tap(talk);
      await _frames(t, 4);
    }
    final cur = OverworldScreen.debugLastGame!;
    cur.stick = Vector2(0, 0.6);
    await _frames(t, 20);
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await t.pump(const Duration(milliseconds: 50));
    }
    final back = OverworldScreen.debugLastGame!;
    expect(back.data.area.id, cave.parentId);
    final mouth = back.data.find('C')!;
    expect(back.start, (mouth.$1, mouth.$2 + 1));
    expect(t.takeException(), isNull);
  });
}
