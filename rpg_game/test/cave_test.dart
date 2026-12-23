import 'package:rpg_game/rpg_game.dart';
import 'package:test/test.dart';

/// 岩を押してスイッチにのせられるか（倉庫番の探索）
bool _solvable(OverworldMapData m) {
  final w = m.width, h = m.height;
  final plate = m.find('P')!;
  final exit = m.exits.single;
  final start = (exit.middle, h - 1);
  bool floor((int, int) c) {
    final t = m.tileAt(c.$1, c.$2);
    return t == '.' || t == 'P';
  }

  String key((int, int) p, List<(int, int)> rocks) => '${p.$1},${p.$2}|${([
        ...rocks
      ]..sort((a, b) => a.$1 * 100 + a.$2 - b.$1 * 100 - b.$2)).join(';')}';
  final seen = <String>{};
  final q = <((int, int), List<(int, int)>)>[(start, m.rocks)];
  while (q.isNotEmpty) {
    final (p, rocks) = q.removeLast();
    if (rocks.contains(plate)) return true;
    if (!seen.add(key(p, rocks))) continue;
    if (seen.length > 200000) return false;
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final n = (p.$1 + dx, p.$2 + dy);
      if (n.$1 < 0 || n.$2 < 0 || n.$1 >= w || n.$2 >= h || !floor(n)) continue;
      final i = rocks.indexOf(n);
      if (i < 0) {
        q.add((n, rocks));
        continue;
      }
      final to = (n.$1 + dx, n.$2 + dy);
      if (!floor(to) || rocks.contains(to)) continue;
      q.add((n, [...rocks]..[i] = to));
    }
  }
  return false;
}

void main() {
  test('どの洞くつも形がそろい、岩を押してスイッチにのせられる', () {
    for (final c in CaveDef.all) {
      final m = Overworld.mapOf(c.id);
      expect(m.rows.every((r) => r.length == m.width), isTrue, reason: c.id);
      expect(m.find('P'), isNotNull, reason: c.id);
      expect(m.find('D'), isNotNull, reason: c.id);
      expect(m.find('K'), isNotNull, reason: c.id);
      expect(m.rocks, isNotEmpty, reason: c.id);
      expect(m.exits.single.target, c.parentId);
      expect(_solvable(m), isTrue, reason: c.id);
      expect(Overworld.area(c.id).kind, AreaKind.cave);
    }
  });

  test('洞くつのある道には入口があり、歩いて行ける', () {
    for (final c in CaveDef.all) {
      final m = Overworld.mapOf(c.parentId);
      final mouth = m.find('C');
      expect(mouth, isNotNull, reason: c.parentId);
      expect(m.walkable(mouth!.$1, mouth.$2 + 1), isTrue, reason: c.parentId);
    }
  });
}
