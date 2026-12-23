import 'dart:collection';

import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

Set<(int, int)> _reach(OverworldMapData m, (int, int) from) {
  final seen = <(int, int)>{from};
  final q = Queue<(int, int)>()..add(from);
  while (q.isNotEmpty) {
    final (x, y) = q.removeFirst();
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final n = (x + dx, y + dy);
      if (m.walkable(n.$1, n.$2) && seen.add(n)) q.add(n);
    }
  }
  return seen;
}

void main() {
  test('場所の ID・位置が重ならず、つながりは両方向', () {
    expect(Overworld.areas.map((a) => a.id).toSet().length,
        Overworld.areas.length);
    expect(
      Overworld.areas.map((a) => (a.col, a.row)).toSet().length,
      Overworld.areas.length,
    );
    for (final a in Overworld.areas) {
      final links = Overworld.linksOf(a.id);
      expect(links, isNotEmpty, reason: a.id);
      for (final e in links.entries) {
        final b = Overworld.area(e.value);
        expect(Overworld.linksOf(b.id)[e.key.opposite], a.id,
            reason: '${a.id}→${b.id}');
        // 大陸の地図でも、となりどうし
        final (dx, dy) = switch (e.key) {
          Side.north => (0, -1),
          Side.south => (0, 1),
          Side.east => (1, 0),
          Side.west => (-1, 0),
        };
        expect((b.col, b.row), (a.col + dx, a.row + dy),
            reason: '${a.id}→${b.id}');
      }
      if (a.worldId != null) RpgCatalog.world(a.worldId!);
    }
    // はじまりの町から、すべての場所へ行ける
    final seen = {Overworld.startId};
    final q = Queue.of([Overworld.startId]);
    while (q.isNotEmpty) {
      for (final n in Overworld.linksOf(q.removeFirst()).values) {
        if (seen.add(n)) q.add(n);
      }
    }
    expect(seen.length, Overworld.areas.length);
  });

  test('どの地図も、切れ目・宿・門・看板・住人へ歩いて行ける', () {
    for (final a in Overworld.areas) {
      final m = Overworld.mapOf(a.id);
      expect(m.width, a.width);
      expect(m.height, a.height);
      final reach = _reach(m, m.center);
      for (final e in m.exits) {
        for (var i = e.from; i <= e.to; i++) {
          final cell = switch (e.side) {
            Side.north => (i, 0),
            Side.south => (i, m.height - 1),
            Side.west => (0, i),
            Side.east => (m.width - 1, i),
          };
          expect(m.walkable(cell.$1, cell.$2), isTrue,
              reason: '${a.id} ${e.side} $i');
        }
        final (ex, ey) = m.entryFrom(e.side);
        expect(
            reach.contains((ex, ey)) ||
                reach.any((c) => (c.$1 - ex).abs() + (c.$2 - ey).abs() <= 1),
            isTrue,
            reason: '${a.id} ${e.side}');
      }
      for (var y = 0; y < m.height; y++) {
        for (var x = 0; x < m.width; x++) {
          if (!const {'I', 'O', 'S', 'N', 'M'}.contains(m.tileAt(x, y)))
            continue;
          final near = [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)];
          expect(near.any(reach.contains), isTrue,
              reason: '${a.id} ${m.tileAt(x, y)} ($x,$y)');
        }
      }
      // 歩ける地面は、みなつながっている（閉じこめられる場所がない）
      for (var y = 0; y < m.height; y++) {
        for (var x = 0; x < m.width; x++) {
          if (m.walkable(x, y))
            expect(reach.contains((x, y)), isTrue, reason: '${a.id} ($x,$y)');
        }
      }
      if (a.kind.isTown) {
        expect(m.find('I'), isNotNull, reason: a.id);
        expect(m.spawnCells, isEmpty);
        if (a.worldId != null) expect(m.find('O'), isNotNull, reason: a.id);
      } else {
        expect(m.spawnCells.length, greaterThan(100), reason: a.id);
      }
    }
  });

  test('同じ場所は毎回同じ地図', () {
    final a = Overworld.mapOf('leaf_forest').rows.join('\n');
    expect(a, isNotEmpty);
    expect(Overworld.mapOf('leaf_forest').rows.join('\n'), a);
  });

  test('道には草むら・段差・押せる岩・落とし物があり、岩をどかさなくても進める', () {
    var grass = 0, ledges = 0;
    for (final a in Overworld.areas.where((a) => !a.kind.isTown)) {
      final m = Overworld.mapOf(a.id);
      grass += m.rows.join().split('g').length - 1;
      for (var y = 0; y < m.height; y++) {
        for (var x = 0; x < m.width; x++) {
          if (m.tileAt(x, y) != 'J') continue;
          ledges++;
          // 段差の上と下は歩ける
          expect(m.walkable(x, y - 1), isTrue, reason: '${a.id} $x,$y');
          expect(m.walkable(x, y + 1), isTrue, reason: '${a.id} $x,$y');
        }
      }
      for (final (x, y) in [...m.rocks, ...m.items]) {
        expect(m.walkable(x, y), isTrue, reason: '${a.id} $x,$y');
      }
      expect(m.items, isNotEmpty, reason: a.id);
      // 岩を通れないものとしても、すべての地面がつながっている
      final rocks = m.rocks.toSet();
      final start = m.center;
      final seen = {start};
      final q = [start];
      while (q.isNotEmpty) {
        final (x, y) = q.removeLast();
        for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final n = (x + dx, y + dy);
          if (m.walkable(n.$1, n.$2) && !rocks.contains(n) && seen.add(n)) {
            q.add(n);
          }
        }
      }
      var floor = 0;
      for (var y = 0; y < m.height; y++) {
        for (var x = 0; x < m.width; x++) {
          if (m.walkable(x, y) && !rocks.contains((x, y))) floor++;
        }
      }
      expect(seen.length, floor, reason: a.id);
    }
    expect(grass, greaterThan(100));
    expect(ledges, greaterThan(5));
  });
}
