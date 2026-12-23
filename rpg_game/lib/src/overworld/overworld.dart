import 'dart:collection';

import '../world/terrain.dart';
import 'cave.dart';

/// ツヅリ大陸：町・道・森がつながった広い世界（自由に歩いて探索する）。
///
/// - 大陸は、教科ごとの地方に分かれている。地方には町と、魔物の歩く道・森がある
/// - となりの場所へは、地図のはしの切れ目から歩いて行ける（行く順番は自由）
/// - 場所ごとに「目安のレベル」がある（敵の強さは固定。強い場所には、育ってから行く）
/// - 町には宿・住人・看板と、その教科の国（今までのエリア）へ入る「試練の門」がある
///
/// ここは地図の中身（純粋な Dart）。描き方・歩き方はアプリ側。

/// 場所の種類
enum AreaKind {
  town('町'),
  route('道'),
  forest('森'),
  valley('谷'),
  plateau('高原'),
  lakeside('湖畔'),
  hill('丘'),
  cave('洞くつ');

  const AreaKind(this.label);
  final String label;

  bool get isTown => this == town;
}

/// 地図のはし
enum Side {
  north('北'),
  south('南'),
  east('東'),
  west('西');

  const Side(this.label);
  final String label;

  Side get opposite => switch (this) {
        north => south,
        south => north,
        east => west,
        west => east,
      };
}

/// 大陸の1か所
class OverworldArea {
  const OverworldArea({
    required this.id,
    required this.name,
    required this.kind,
    required this.terrain,
    required this.col,
    required this.row,
    required this.level,
    this.worldId,
    this.intro = '',
  });

  final String id;
  final String name;
  final AreaKind kind;

  /// 地面の種類（見た目）
  final Terrain terrain;

  /// 大陸の地図での位置
  final int col;
  final int row;

  /// 目安のレベル（魔物の強さ）
  final int level;

  /// この場所の教科（魔物の種類・問題の教科・試練の門の行き先）。はじまりの町は null
  final String? worldId;

  /// 入ったときに出す説明
  final String intro;

  int get width => kind.isTown ? 34 : 44;
  int get height => kind.isTown ? 26 : 32;
}

/// 地図の上の住人
class OverworldNpc {
  const OverworldNpc(
      {required this.col, required this.row, required this.lines});
  final int col;
  final int row;

  /// 話しかけるたびに順に話すこと
  final List<String> lines;
}

/// 大きな目印（家・噴水など。アプリ側の LandmarkKind の名前）
class OverworldLandmark {
  const OverworldLandmark({
    required this.col,
    required this.row,
    required this.kind,
    required this.w,
    required this.h,
  });
  final int col;
  final int row;
  final String kind;
  final int w;
  final int h;
}

/// 地図のはしの切れ目（ここから、となりの場所へ行ける）
class OverworldExit {
  const OverworldExit({
    required this.side,
    required this.target,
    required this.from,
    required this.to,
  });
  final Side side;

  /// 行き先の場所
  final String target;

  /// 切れ目の範囲（北・南なら列、東・西なら行。両はしをふくむ）
  final int from;
  final int to;

  int get middle => (from + to) ~/ 2;
}

/// 1か所の地図（1文字 = 1マス）。
///
///   .  地面（歩ける）   T  木・岩など（地面の種類で変わる。通れない）
///   ~  水（通れない）   B  橋（歩ける）   #  がけ・壁（通れない）
///   L  目印（家・噴水など。通れない）   I  宿   O  試練の門   S  看板   N  住人
///   M  町の主（勝つとバッジ）
///   g  草むら（歩ける。魔物がひそんでいる）
///   C  洞くつの入口   P  床のスイッチ（洞くつ）   D  扉   K  ボス
///   J  段差（北から南へ飛びおりるだけ。のぼれない）
class OverworldMapData {
  OverworldMapData({
    required this.area,
    required this.rows,
    required this.terrain,
    required this.exits,
    required this.landmarks,
    required this.npcs,
    required this.spawnCells,
    required this.signText,
    this.rocks = const [],
    this.items = const [],
  });

  /// 押して動かせる岩（はじめの位置）
  final List<(int, int)> rocks;

  /// 地面に落ちている、きらきら光るもの
  final List<(int, int)> items;

  final OverworldArea area;
  final List<String> rows;
  final List<List<Terrain>> terrain;
  final List<OverworldExit> exits;
  final List<OverworldLandmark> landmarks;
  final List<OverworldNpc> npcs;

  /// 魔物が現れてよいマス（町にはいない）
  final List<(int, int)> spawnCells;
  final String signText;

  int get width => rows.first.length;
  int get height => rows.length;

  String tileAt(int col, int row) =>
      row < 0 || row >= height || col < 0 || col >= width
          ? '#'
          : rows[row][col];

  /// 歩けるマス
  bool walkable(int col, int row) =>
      const {'.', 'B', 'g', 'P'}.contains(tileAt(col, row));

  /// [side] の切れ目から来たときに立つマス（切れ目の少し内側）
  (int, int) entryFrom(Side side) {
    final e = exits.where((x) => x.side == side).firstOrNull;
    if (e == null) return center;
    final m = e.middle;
    return switch (side) {
      Side.north => (m, 1),
      Side.south => (m, height - 2),
      Side.west => (1, m),
      Side.east => (width - 2, m),
    };
  }

  /// 地図のまん中あたりの歩けるマス
  (int, int) get center {
    final cx = width ~/ 2, cy = height ~/ 2;
    for (var d = 0; d < width; d++) {
      for (var dy = -d; dy <= d; dy++) {
        for (var dx = -d; dx <= d; dx++) {
          if (walkable(cx + dx, cy + dy)) return (cx + dx, cy + dy);
        }
      }
    }
    return (cx, cy);
  }

  (int, int)? find(String ch) {
    for (var r = 0; r < height; r++) {
      final c = rows[r].indexOf(ch);
      if (c >= 0) return (c, r);
    }
    return null;
  }
}

/// ツヅリ大陸
abstract final class Overworld {
  /// はじまりの場所
  static const startId = 'start_town';

  static const areas = <OverworldArea>[
    OverworldArea(
      id: 'start_town',
      name: 'はじまりの町',
      kind: AreaKind.town,
      terrain: Terrain.town,
      col: 2,
      row: 1,
      level: 1,
      intro: '大陸のまん中にある町。ここから、どの道へ進んでもいい。',
    ),
    OverworldArea(
      id: 'south_road',
      name: 'ことばの小道',
      kind: AreaKind.route,
      terrain: Terrain.meadow,
      col: 2,
      row: 2,
      level: 3,
      worldId: 'english',
      intro: '英語の魔物がのんびり歩く、やさしい草原の道。',
    ),
    OverworldArea(
      id: 'english_town',
      name: 'ことばの町',
      kind: AreaKind.town,
      terrain: Terrain.town,
      col: 2,
      row: 3,
      level: 4,
      worldId: 'english',
      intro: '英語の国の入口。門の先には、英語ワールドのエリアが続いている。',
    ),
    OverworldArea(
      id: 'leaf_forest',
      name: '言の葉の森',
      kind: AreaKind.forest,
      terrain: Terrain.forest,
      col: 1,
      row: 2,
      level: 6,
      worldId: 'japanese',
      intro: '古い言葉がささやく森。木が多く、道が入り組んでいる。',
    ),
    OverworldArea(
      id: 'japanese_town',
      name: '言の葉の町',
      kind: AreaKind.town,
      terrain: Terrain.town,
      col: 1,
      row: 3,
      level: 7,
      worldId: 'japanese',
      intro: '国語の国の入口。筆と和紙のにおいがする。',
    ),
    OverworldArea(
      id: 'west_road',
      name: '西の分かれ道',
      kind: AreaKind.route,
      terrain: Terrain.hill,
      col: 1,
      row: 1,
      level: 8,
      worldId: 'science',
      intro: '谷と高原へ分かれる道。少し強い魔物が出る。',
    ),
    OverworldArea(
      id: 'crystal_valley',
      name: '結晶の谷',
      kind: AreaKind.valley,
      terrain: Terrain.crystal,
      col: 0,
      row: 1,
      level: 12,
      worldId: 'science',
      intro: '光る結晶がならぶ谷。理科の魔物の住みか。',
    ),
    OverworldArea(
      id: 'science_town',
      name: '理の町',
      kind: AreaKind.town,
      terrain: Terrain.workshop,
      col: 0,
      row: 2,
      level: 12,
      worldId: 'science',
      intro: '理科の国の入口。実験の音がひびいている。',
    ),
    OverworldArea(
      id: 'number_plateau',
      name: '数の高原',
      kind: AreaKind.plateau,
      terrain: Terrain.desert,
      col: 2,
      row: 0,
      level: 10,
      worldId: 'math',
      intro: '乾いた風がふく高原。数の魔物が群れている。',
    ),
    OverworldArea(
      id: 'math_town',
      name: '数理の町',
      kind: AreaKind.town,
      terrain: Terrain.town,
      col: 1,
      row: 0,
      level: 11,
      worldId: 'math',
      intro: '数学の国の入口。石畳に数式がきざまれている。',
    ),
    OverworldArea(
      id: 'info_town',
      name: '情報の町',
      kind: AreaKind.town,
      terrain: Terrain.workshop,
      col: 3,
      row: 0,
      level: 10,
      worldId: 'information',
      intro: '情報の国の入口。歯車と光の線が町をめぐる。',
    ),
    OverworldArea(
      id: 'east_road',
      name: '東の工房路',
      kind: AreaKind.route,
      terrain: Terrain.meadow,
      col: 3,
      row: 1,
      level: 7,
      worldId: 'information',
      intro: '工房へ続く道。からくりの魔物が出る。',
    ),
    OverworldArea(
      id: 'music_town',
      name: '音楽の町',
      kind: AreaKind.town,
      terrain: Terrain.town,
      col: 4,
      row: 1,
      level: 8,
      worldId: 'music',
      intro: '音楽の国の入口。どこからか歌が聞こえる。',
    ),
    OverworldArea(
      id: 'melody_hill',
      name: '旋律の丘',
      kind: AreaKind.hill,
      terrain: Terrain.flower,
      col: 4,
      row: 2,
      level: 6,
      worldId: 'music',
      intro: '花がゆれる丘。音楽の魔物が歌っている。',
    ),
    OverworldArea(
      id: 'lakeside',
      name: '湖畔の道',
      kind: AreaKind.lakeside,
      terrain: Terrain.river,
      col: 3,
      row: 2,
      level: 8,
      worldId: 'social',
      intro: '大きな湖のほとり。橋をわたって進む。',
    ),
    OverworldArea(
      id: 'social_town',
      name: '時と地の町',
      kind: AreaKind.town,
      terrain: Terrain.town,
      col: 3,
      row: 3,
      level: 9,
      worldId: 'social',
      intro: '社会の国の入口。古い地図と年表が飾られている。',
    ),
  ];

  /// つながり（どの場所のどのはしから、どこへ行けるか）
  static const _links = <(String, Side, String)>[
    ('start_town', Side.south, 'south_road'),
    ('start_town', Side.west, 'west_road'),
    ('start_town', Side.east, 'east_road'),
    ('start_town', Side.north, 'number_plateau'),
    ('south_road', Side.south, 'english_town'),
    ('south_road', Side.west, 'leaf_forest'),
    ('south_road', Side.east, 'lakeside'),
    ('english_town', Side.west, 'japanese_town'),
    ('english_town', Side.east, 'social_town'),
    ('leaf_forest', Side.south, 'japanese_town'),
    ('leaf_forest', Side.north, 'west_road'),
    ('leaf_forest', Side.west, 'science_town'),
    ('west_road', Side.west, 'crystal_valley'),
    ('west_road', Side.north, 'math_town'),
    ('crystal_valley', Side.south, 'science_town'),
    ('number_plateau', Side.west, 'math_town'),
    ('number_plateau', Side.east, 'info_town'),
    ('east_road', Side.north, 'info_town'),
    ('east_road', Side.east, 'music_town'),
    ('east_road', Side.south, 'lakeside'),
    ('music_town', Side.south, 'melody_hill'),
    ('lakeside', Side.south, 'social_town'),
    ('lakeside', Side.east, 'melody_hill'),
  ];

  static OverworldArea area(String id) => areaOrNull(id) ?? areas.first;

  /// 場所（洞くつもふくむ）
  static OverworldArea? areaOrNull(String id) =>
      areas.where((a) => a.id == id).firstOrNull ?? CaveDef.byId(id)?.area;

  /// 場所 [id] の、はし → 行き先
  static Map<Side, String> linksOf(String id) => {
        for (final (a, side, b) in _links)
          if (a == id) side: b,
        for (final (a, side, b) in _links)
          if (b == id) side.opposite: a,
      };

  static final Map<String, OverworldMapData> _cache = {};

  /// 場所の地図（毎回同じ形になる）
  static OverworldMapData mapOf(String id) => _cache.putIfAbsent(
        id,
        () => CaveDef.byId(id)?.build() ?? _Generator(area(id)).build(),
      );
}

/// 地図を作る（場所の ID から決まる種で、毎回同じ形）
class _Generator {
  _Generator(this.area)
      : w = area.width,
        h = area.height,
        _seed = area.id.codeUnits.fold(17, (s, c) => (s * 31 + c) & 0x7fffffff);

  final OverworldArea area;
  final int w;
  final int h;
  int _seed;
  late final List<List<String>> g = List.generate(
    h,
    (_) => List.filled(w, '.'),
  );
  late final List<List<Terrain>> t = List.generate(
    h,
    (_) => List.filled(w, area.terrain),
  );
  final List<OverworldLandmark> landmarks = [];
  final List<OverworldNpc> npcs = [];
  final List<OverworldExit> exits = [];
  final List<(int, int)> rocks = [];
  final List<(int, int)> items = [];

  bool _nearExit(int x, int y, int d) => exits.any((e) {
        final (ex, ey) = _exitCell(e);
        return (ex - x).abs() + (ey - y).abs() < d;
      });

  /// 歩ける地面がすべてつながっているか（[blocked] は通れないものとして調べる）
  bool _allConnected([Set<(int, int)> blocked = const {}]) {
    (int, int)? start;
    var total = 0;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final c = g[y][x];
        if ((c == '.' || c == 'B' || c == 'g') && !blocked.contains((x, y))) {
          total++;
          start ??= (x, y);
        }
      }
    }
    if (start == null) return true;
    final seen = <(int, int)>{start};
    final q = Queue<(int, int)>()..add(start);
    while (q.isNotEmpty) {
      final (x, y) = q.removeFirst();
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final n = (x + dx, y + dy);
        if (n.$1 < 0 || n.$2 < 0 || n.$1 >= w || n.$2 >= h) continue;
        final c = g[n.$2][n.$1];
        if ((c == '.' || c == 'B' || c == 'g') &&
            !blocked.contains(n) &&
            seen.add(n)) {
          q.add(n);
        }
      }
    }
    return seen.length == total;
  }

  /// 道の楽しみ：草むら・段差・押せる岩・落とし物
  void _extras() {
    // 草むら（魔物がひそむ）
    final patches = 3 + _r(4);
    for (var i = 0; i < patches; i++) {
      final cx = 4 + _r(w - 8), cy = 4 + _r(h - 8);
      final rx = 2 + _r(3), ry = 1 + _r(3);
      for (var y = cy - ry; y <= cy + ry; y++) {
        for (var x = cx - rx; x <= cx + rx; x++) {
          if (x < 1 || y < 1 || x >= w - 1 || y >= h - 1) continue;
          final dx = (x - cx) / (rx + 0.5), dy = (y - cy) / (ry + 0.5);
          if (dx * dx + dy * dy > 1 || g[y][x] != '.') continue;
          if (_nearExit(x, y, 4)) continue;
          g[y][x] = 'g';
        }
      }
    }
    // 段差（飛びおりられる。まわり道があるところだけ）
    var ledges = 0;
    for (var tries = 0; tries < 40 && ledges < 3; tries++) {
      final y = 4 + _r(h - 9), x0 = 2 + _r(w - 9), len = 3 + _r(3);
      final cells = [for (var x = x0; x < x0 + len; x++) (x, y)];
      final ok = cells.every((c) {
        final (x, yy) = c;
        bool floor(int a, int b) => g[b][a] == '.' || g[b][a] == 'g';
        return floor(x, yy) && floor(x, yy - 1) && floor(x, yy + 1);
      });
      if (!ok || cells.any((c) => _nearExit(c.$1, c.$2, 5))) continue;
      for (final (x, yy) in cells) {
        g[yy][x] = 'J';
      }
      if (_allConnected()) {
        ledges++;
      } else {
        for (final (x, yy) in cells) {
          g[yy][x] = '.';
        }
      }
    }
    // 押せる岩（どかさなくても先へ進める場所だけ）
    for (var tries = 0; tries < 60 && rocks.length < 3; tries++) {
      final x = 3 + _r(w - 6), y = 3 + _r(h - 6);
      if (g[y][x] != '.' || _nearExit(x, y, 6) || rocks.contains((x, y))) {
        continue;
      }
      if (_allConnected({...rocks, (x, y)})) rocks.add((x, y));
    }
    // 落とし物（きらきら光る）
    for (var tries = 0; tries < 80 && items.length < 5; tries++) {
      final x = 2 + _r(w - 4), y = 2 + _r(h - 4);
      if (g[y][x] != '.' && g[y][x] != 'g') continue;
      if (_nearExit(x, y, 8) || rocks.contains((x, y))) continue;
      if (items.any((i) => (i.$1 - x).abs() + (i.$2 - y).abs() < 8)) continue;
      items.add((x, y));
    }
  }

  int _r(int n) {
    _seed = (_seed * 1103515245 + 12345) & 0x7fffffff;
    return (_seed >> 8) % n;
  }

  /// まわりの地面（町のまわりは草原など）
  Terrain get _outer => switch (area.terrain) {
        Terrain.town || Terrain.workshop => switch (area.worldId) {
            'japanese' => Terrain.forest,
            'science' => Terrain.crystal,
            'math' => Terrain.desert,
            'social' => Terrain.river,
            'music' => Terrain.flower,
            _ => Terrain.meadow,
          },
        final x => x,
      };

  OverworldMapData build() {
    final links = Overworld.linksOf(area.id);
    // まわりは木・岩などでかこむ（切れ目だけあける）
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (x == 0 || y == 0 || x == w - 1 || y == h - 1) g[y][x] = 'T';
      }
    }
    for (final e in links.entries) {
      final along = e.key == Side.north || e.key == Side.south ? w : h;
      final mid = along ~/ 2 + _r(5) - 2;
      final ex = OverworldExit(
        side: e.key,
        target: e.value,
        from: mid - 1,
        to: mid + 1,
      );
      exits.add(ex);
      for (var i = ex.from; i <= ex.to; i++) {
        switch (e.key) {
          case Side.north:
            g[0][i] = '.';
          case Side.south:
            g[h - 1][i] = '.';
          case Side.west:
            g[i][0] = '.';
          case Side.east:
            g[i][w - 1] = '.';
        }
      }
    }
    if (area.kind.isTown) {
      _town();
    } else {
      _wild();
    }
    _connect();
    if (!area.kind.isTown) _extras();
    // 最後に、行けなくなった地面があれば森にもどす（閉じこめられる場所をつくらない）
    final reach = _reach(_exitCell(exits.first));
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final t = g[y][x];
        if ((t == '.' || t == 'B' || t == 'g') && !reach.contains((x, y))) {
          g[y][x] = 'T';
        }
      }
    }
    // 森にうもれた落とし物は消す
    items.removeWhere((c) {
      final t = g[c.$2][c.$1];
      return t != '.' && t != 'g';
    });
    final spawn = <(int, int)>[];
    if (!area.kind.isTown) {
      for (var y = 2; y < h - 2; y++) {
        for (var x = 2; x < w - 2; x++) {
          if (g[y][x] != '.' && g[y][x] != 'g') continue;
          if (rocks.contains((x, y))) continue;
          // 入口のすぐそばには出さない
          final nearExit = exits.any((e) {
            final (ex, ey) = _exitCell(e);
            return (ex - x).abs() + (ey - y).abs() < 6;
          });
          if (!nearExit) spawn.add((x, y));
        }
      }
    }
    return OverworldMapData(
      area: area,
      rows: [for (final r in g) r.join()],
      terrain: t,
      exits: exits,
      landmarks: landmarks,
      npcs: npcs,
      spawnCells: spawn,
      signText: _signText(links),
      rocks: rocks,
      items: items,
    );
  }

  (int, int) _exitCell(OverworldExit e) => switch (e.side) {
        Side.north => (e.middle, 0),
        Side.south => (e.middle, h - 1),
        Side.west => (0, e.middle),
        Side.east => (w - 1, e.middle),
      };

  String _signText(Map<Side, String> links) {
    final parts = [
      for (final s in Side.values)
        if (links[s] case final id?)
          '${s.label}：${Overworld.area(id).name}（目安Lv${Overworld.area(id).level}）',
    ];
    return '${area.name}\n${parts.join('\n')}';
  }

  void _put(int x, int y, String ch) {
    if (x > 0 && y > 0 && x < w - 1 && y < h - 1) g[y][x] = ch;
  }

  bool _free(int x, int y, int bw, int bh, {int margin = 1}) {
    for (var yy = y - margin; yy < y + bh + margin; yy++) {
      for (var xx = x - margin; xx < x + bw + margin; xx++) {
        if (xx < 1 || yy < 1 || xx >= w - 1 || yy >= h - 1) return false;
        if (g[yy][xx] != '.') return false;
      }
    }
    return true;
  }

  void _landmark(String kind, int x, int y, int bw, int bh) {
    for (var yy = y; yy < y + bh; yy++) {
      for (var xx = x; xx < x + bw; xx++) {
        g[yy][xx] = 'L';
      }
    }
    landmarks.add(OverworldLandmark(col: x, row: y, kind: kind, w: bw, h: bh));
  }

  /// 町：まん中に広場と噴水、まわりに家。宿・試練の門・看板・住人
  void _town() {
    final outer = _outer;
    // 町の外がわ（3マス）は外の地面、内がわは町の地面
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final edge = x < 4 || y < 4 || x >= w - 4 || y >= h - 4;
        t[y][x] = edge ? outer : area.terrain;
        if (edge && g[y][x] == '.' && _r(100) < 30) _put(x, y, 'T');
      }
    }
    final cx = w ~/ 2, cy = h ~/ 2;
    _landmark('fountain', cx - 1, cy - 1, 2, 2);
    // 宿（広場の北）と試練の門（広場の南）
    _put(cx - 4, cy - 5, 'I');
    if (area.worldId != null) _put(cx + 4, cy + 5, 'O');
    _put(cx + 2, cy - 2, 'S');
    // 町の主（教科の町だけ。宿の向かい）
    if (area.worldId != null) _put(cx + 4, cy - 5, 'M');
    // 家
    final spots = [
      (cx - 12, cy - 8),
      (cx + 7, cy - 8),
      (cx - 12, cy + 4),
      (cx + 8, cy + 3),
      (cx - 4, cy + 7),
      (cx + 2, cy - 9),
    ];
    for (final (x, y) in spots) {
      if (_free(x, y, 3, 2)) _landmark('house', x, y, 3, 2);
    }
    // 町の飾り（木・街灯がわりの木）
    for (var i = 0; i < 10; i++) {
      final x = 5 + _r(w - 10), y = 5 + _r(h - 10);
      if (_free(x, y, 1, 1, margin: 1) &&
          ((x - cx).abs() > 3 || (y - cy).abs() > 3)) {
        _put(x, y, 'T');
      }
    }
    // 住人
    final lines = _townLines();
    for (var i = 0; i < lines.length; i++) {
      for (var tries = 0; tries < 40; tries++) {
        final x = 5 + _r(w - 10), y = 5 + _r(h - 10);
        if (_free(x, y, 1, 1, margin: 1)) {
          _put(x, y, 'N');
          npcs.add(OverworldNpc(col: x, row: y, lines: lines[i]));
          break;
        }
      }
    }
  }

  List<List<String>> _townLines() {
    final world = area.worldId;
    final gate = world == null
        ? '町の外には、魔物の歩く道が4方向にのびているよ。行く順番は自由！'
        : '広場の南にある「試練の門」から、この国のエリアに入れるよ。';
    return [
      [gate, '道の魔物にぶつかると戦いになる。よけて通ってもいいんだ。'],
      [
        '場所ごとに「目安のレベル」があるよ。強い魔物がいたら、ほかの道で育ってからおいで。',
        '看板を見ると、となりの場所と目安のレベルが分かるよ。',
      ],
      [
        '宿で休むと、そこが次の出発点になるよ。',
        '負けても宿からやり直せるから、安心して冒険しよう。',
      ],
    ];
  }

  /// 道・森など：地面の種類に合わせて、木・岩・水を置く
  /// 道の場所：森をくりぬいて、くねった本道・広場・寄り道・川をつくる。
  /// （ただ木を散らすと、どこも同じ景色の広い原っぱになってしまうため）
  void _wild() {
    // 1) まずは全部を森（木・岩）にする
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        g[y][x] = 'T';
      }
    }
    // 2) 本道：出口どうしを、寄り道しながらくねくねつなぐ
    final hub = (w ~/ 2 + _r(9) - 4, h ~/ 2 + _r(7) - 3);
    final path = <(int, int)>[];
    for (final e in exits) {
      final (ex, ey) = _exitCell(e);
      final inner = switch (e.side) {
        Side.north => (ex, 2),
        Side.south => (ex, h - 3),
        Side.west => (2, ey),
        Side.east => (w - 3, ey),
      };
      _carveLine((ex, ey), inner, 1, path);
      final mid = (
        ((inner.$1 + hub.$1) ~/ 2 + _r(11) - 5).clamp(4, w - 5),
        ((inner.$2 + hub.$2) ~/ 2 + _r(9) - 4).clamp(4, h - 5),
      );
      final width = 1 + _r(2);
      _carveWander(inner, mid, width, path);
      _carveWander(mid, hub, width, path);
    }
    _carveBlob(hub.$1, hub.$2, 3 + _r(2), 2 + _r(2));
    // 3) 広場：本道のわきに、いろいろな広場をつくる
    final features = <String>['pond', 'meadow', 'landmark', 'grove', 'plain'];
    if (area.kind == AreaKind.lakeside) features.insert(0, 'lake');
    final clearings = <(int, int, String)>[];
    for (var i = 0, tries = 0; i < 5 && tries < 60; tries++) {
      final (px, py) = path[_r(path.length)];
      final ang = _r(8);
      const dirs = [
        (1, 0),
        (1, 1),
        (0, 1),
        (-1, 1),
        (-1, 0),
        (-1, -1),
        (0, -1),
        (1, -1)
      ];
      final dist = 4 + _r(4);
      final cx = px + dirs[ang].$1 * dist, cy = py + dirs[ang].$2 * dist;
      final rx = 3 + _r(3), ry = 2 + _r(3);
      if (cx - rx < 2 || cy - ry < 2 || cx + rx > w - 3 || cy + ry > h - 3) {
        continue;
      }
      if (clearings.any((c) => (c.$1 - cx).abs() + (c.$2 - cy).abs() < 8)) {
        continue;
      }
      final kind = features[i % features.length];
      _carveBlob(cx, cy, rx, ry);
      _carveLine((px, py), (cx, cy), 1, null);
      clearings.add((cx, cy, kind));
      i++;
    }
    // 4) 寄り道：細い道の先の小部屋に、落とし物
    for (var i = 0, tries = 0; i < 3 && tries < 40; tries++) {
      final (sx, sy) = path[_r(path.length)];
      const dirs = [(1, 0), (-1, 0), (0, 1), (0, -1)];
      final (dx, dy) = dirs[_r(4)];
      final len = 4 + _r(4);
      final ex = sx + dx * len, ey = sy + dy * len;
      if (ex < 3 || ey < 3 || ex > w - 4 || ey > h - 4) continue;
      if (_nearExit(ex, ey, 8)) continue;
      // 行き止まりの先が、まだ森の中であること
      if (g[ey][ex] != 'T') continue;
      _carveLine((sx, sy), (ex, ey), 0, null);
      _carveBlob(ex, ey, 1, 1);
      items.add((ex, ey));
      i++;
    }
    // 5) 川：水辺の場所は、地図を横切る川と橋
    if (area.terrain == Terrain.river ||
        area.terrain == Terrain.forest ||
        area.kind == AreaKind.lakeside) {
      _river();
    }
    // 6) 広場の中身
    for (final (cx, cy, kind) in clearings) {
      switch (kind) {
        case 'lake':
          _lake(cx, cy, 4, 3);
        case 'pond':
          if (area.kind != AreaKind.plateau) _lake(cx, cy, 2, 1 + _r(2));
        case 'meadow':
          // 一面の草むら（魔物がひそむ）
          for (var y = cy - 4; y <= cy + 4; y++) {
            for (var x = cx - 5; x <= cx + 5; x++) {
              if (x < 1 || y < 1 || x >= w - 1 || y >= h - 1) continue;
              if (g[y][x] == '.' && _r(6) > 0) g[y][x] = 'g';
            }
          }
        case 'grove':
          // 木立の中の小道
          for (var k = 0; k < 6; k++) {
            final x = cx + _r(7) - 3, y = cy + _r(5) - 2;
            if (g[y][x] == '.' && (x - cx).abs() + (y - cy).abs() > 1) {
              _put(x, y, 'T');
            }
          }
          if (g[cy][cx] == '.') items.add((cx, cy));
        default:
          break;
      }
    }
    _clearingKinds = clearings;
    // 洞くつの入口：本道に面した森のふち（入口の下が地面）
    if (CaveDef.inParent(area.id) != null) {
      for (var tries = 0; tries < 200; tries++) {
        final (px, py) = path[_r(path.length)];
        final y = py - 1 - _r(3);
        if (y < 3 || y > h - 4 || px < 3 || px > w - 4) continue;
        if (g[y][px] != 'T' || g[y + 1][px] != '.') continue;
        if (g[y][px - 1] != 'T' || g[y][px + 1] != 'T') continue;
        if (_nearExit(px, y, 6)) continue;
        g[y][px] = 'C';
        break;
      }
    }
    // 道の目印（大きな木・地面に合う目印）
    final kinds = switch (area.terrain) {
      Terrain.forest => ['ancientTree'],
      Terrain.desert => ['pyramid'],
      Terrain.crystal => ['crystals'],
      Terrain.flower => ['blossomTree'],
      Terrain.river => ['windmill'],
      _ => ['bigTree', 'windmill'],
    };
    final spots = [
      for (final c in _clearingKinds)
        if (c.$3 == 'landmark' || c.$3 == 'plain') (c.$1, c.$2),
    ];
    for (var i = 0; i < 2; i++) {
      final kind = kinds[_r(kinds.length)];
      final bw = kind == 'pyramid' ? 3 : 2;
      // 広場のまん中に置く（なければ、空いているところ）
      if (i < spots.length) {
        final (sx, sy) = spots[i];
        if (_free(sx - 1, sy - 1, bw, 2, margin: 0)) {
          _landmark(kind, sx - 1, sy - 1, bw, 2);
          continue;
        }
      }
      for (var tries = 0; tries < 30; tries++) {
        final x = 3 + _r(w - 6 - bw), y = 3 + _r(h - 8);
        if (_free(x, y, bw, 2)) {
          _landmark(kind, x, y, bw, 2);
          break;
        }
      }
    }
    // 看板（入口の近く）
    final e = exits.isEmpty ? null : exits.first;
    if (e != null) {
      final (ex, ey) = _exitCell(e);
      final sx = (ex +
              (e.side == Side.west
                  ? 3
                  : e.side == Side.east
                      ? -3
                      : 2))
          .clamp(2, w - 3);
      final sy = (ey +
              (e.side == Side.north
                  ? 3
                  : e.side == Side.south
                      ? -3
                      : 2))
          .clamp(2, h - 3);
      _put(sx, sy, 'S');
    }
    // 旅人
    for (var tries = 0; tries < 40; tries++) {
      final x = 4 + _r(w - 8), y = 4 + _r(h - 8);
      if (_free(x, y, 1, 1)) {
        _put(x, y, 'N');
        npcs.add(
          OverworldNpc(
            col: x,
            row: y,
            lines: [
              'この${area.kind.label}の魔物は、目安Lv${area.level}くらいの強さだよ。',
              '魔物に近づくと気づかれることがある。にげたいときは、遠回りしよう。',
            ],
          ),
        );
        break;
      }
    }
  }

  List<(int, int, String)> _clearingKinds = const [];

  /// まるく地面をくりぬく
  void _carveBlob(int cx, int cy, int rx, int ry) {
    for (var y = cy - ry - 1; y <= cy + ry + 1; y++) {
      for (var x = cx - rx - 1; x <= cx + rx + 1; x++) {
        if (x < 1 || y < 1 || x >= w - 1 || y >= h - 1) continue;
        final dx = (x - cx) / (rx + 0.5), dy = (y - cy) / (ry + 0.5);
        if (dx * dx + dy * dy <= 1.0 + (_r(10) - 5) / 30) g[y][x] = '.';
      }
    }
  }

  /// [r] の太さで地面をくりぬく
  void _carveAt(int x, int y, int r, List<(int, int)>? out) {
    for (var dy = -r; dy <= r; dy++) {
      for (var dx = -r; dx <= r; dx++) {
        final xx = x + dx, yy = y + dy;
        if (xx < 1 || yy < 1 || xx >= w - 1 || yy >= h - 1) continue;
        if (dx * dx + dy * dy > r * r + r) continue;
        g[yy][xx] = '.';
      }
    }
    out?.add((x, y));
  }

  /// まっすぐ（ななめもふくむ）くりぬく
  void _carveLine((int, int) a, (int, int) b, int r, List<(int, int)>? out) {
    var (x, y) = a;
    _carveAt(x, y, r, out);
    while ((x, y) != b) {
      if (x != b.$1 && (y == b.$2 || _r(2) == 0)) {
        x += (b.$1 - x).sign;
      } else {
        y += (b.$2 - y).sign;
      }
      _carveAt(x, y, r, out);
    }
  }

  /// 寄り道しながら、くねくねとくりぬく
  void _carveWander((int, int) a, (int, int) b, int r, List<(int, int)> out) {
    var (x, y) = a;
    var guard = 0;
    while ((x - b.$1).abs() + (y - b.$2).abs() > 1 && guard++ < 400) {
      final dx = (b.$1 - x).sign, dy = (b.$2 - y).sign;
      final roll = _r(10);
      if (roll < 6) {
        // 目的地へ
        if ((b.$1 - x).abs() > (b.$2 - y).abs()) {
          x += dx;
        } else {
          y += dy;
        }
      } else if (roll < 8) {
        // 横へそれる
        if ((b.$1 - x).abs() > (b.$2 - y).abs()) {
          y += _r(2) == 0 ? 1 : -1;
        } else {
          x += _r(2) == 0 ? 1 : -1;
        }
      } else {
        if (dx != 0) x += dx;
        if (dy != 0) y += dy;
      }
      x = x.clamp(2, w - 3);
      y = y.clamp(2, h - 3);
      // ところどころ太く・細く
      _carveAt(x, y, (r + (_r(5) == 0 ? 1 : 0)).clamp(0, 3), out);
    }
    _carveLine((x, y), b, r, out);
  }

  /// 地図を横切る川（道と交わるところは橋）
  void _river() {
    final vertical = _r(2) == 0;
    final len = vertical ? h : w;
    var c = (vertical ? w : h) ~/ 3 + _r((vertical ? w : h) ~/ 3);
    for (var i = 1; i < len - 1; i++) {
      if (_r(3) == 0) c += _r(3) - 1;
      c = c.clamp(4, (vertical ? w : h) - 5);
      for (var k = 0; k < 2 + (_r(4) == 0 ? 1 : 0); k++) {
        final x = vertical ? c + k : i, y = vertical ? i : c + k;
        if (x < 1 || y < 1 || x >= w - 1 || y >= h - 1) continue;
        if (_nearExit(x, y, 3)) continue;
        // 橋は、あとで道をつなぐときに必要なところだけにかける
        g[y][x] = '~';
      }
    }
    // 川岸の森を少しひらいて、水辺を見せる
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        if (g[y][x] != 'T') continue;
        final nearWater = [
          g[y][x - 1],
          g[y][x + 1],
          g[y - 1][x],
          g[y + 1][x],
        ].contains('~');
        if (nearWater && _r(3) > 0) g[y][x] = '.';
      }
    }
  }

  void _lake(int cx, int cy, int rx, int ry) {
    for (var y = cy - ry; y <= cy + ry; y++) {
      for (var x = cx - rx; x <= cx + rx; x++) {
        final dx = (x - cx) / rx, dy = (y - cy) / ry;
        if (dx * dx + dy * dy <= 1.0 + _r(10) / 40) _put(x, y, '~');
      }
    }
  }

  /// どの切れ目からも、ほかの切れ目・宿・門・住人へ歩いて行けるようにする。
  /// 行けない地面は木でうめる（閉じこめられる場所をなくす）
  void _connect() {
    final targets = <(int, int)>[
      for (final e in exits) _exitCell(e),
      for (var y = 0; y < h; y++)
        for (var x = 0; x < w; x++)
          if (const {'I', 'O', 'S', 'N', 'M', 'C'}.contains(g[y][x])) (x, y),
      // 寄り道の先の落とし物にも行けるように
      ...items,
    ];
    if (targets.isEmpty) return;
    final hub = (w ~/ 2, h ~/ 2 + (area.kind.isTown ? 2 : 0));
    // まん中の近くの地面を広場にする
    if (g[hub.$2][hub.$1] != '.' && g[hub.$2][hub.$1] != 'B') {
      if (g[hub.$2][hub.$1] == 'T' || g[hub.$2][hub.$1] == '~') {
        g[hub.$2][hub.$1] = g[hub.$2][hub.$1] == '~' ? 'B' : '.';
      }
    }
    for (final target in targets) {
      _dig(hub, target);
    }
    // 行けない地面をうめる
    final seen = _reach(hub);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if ((g[y][x] == '.' || g[y][x] == 'B') && !seen.contains((x, y))) {
          g[y][x] = (x == 0 || y == 0 || x == w - 1 || y == h - 1) ? 'T' : 'T';
        }
      }
    }
  }

  Set<(int, int)> _reach((int, int) from) {
    final seen = <(int, int)>{from};
    final q = Queue<(int, int)>()..add(from);
    while (q.isNotEmpty) {
      final (x, y) = q.removeFirst();
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final n = (x + dx, y + dy);
        if (n.$1 < 0 || n.$2 < 0 || n.$1 >= w || n.$2 >= h) continue;
        final c = g[n.$2][n.$1];
        if ((c == '.' || c == 'B' || c == 'g') && seen.add(n)) q.add(n);
      }
    }
    return seen;
  }

  /// [a] から [b]（建物・住人ならそのとなり）まで道を掘る。
  /// 木は切り、水には橋をかける。建物・住人は回りこむ。少しだけゆらぎを入れて、まっすぐすぎない道にする
  void _dig((int, int) a, (int, int) b) {
    const blocked = {'L', 'I', 'O', 'S', 'N', 'M', 'C'};
    final goalIsThing = blocked.contains(g[b.$2][b.$1]);
    bool isGoal((int, int) p) =>
        goalIsThing ? (p.$1 - b.$1).abs() + (p.$2 - b.$2).abs() == 1 : p == b;
    final noise = List.generate(h, (_) => List.generate(w, (_) => _r(3)));
    final dist = List.generate(h, (_) => List.filled(w, 1 << 30));
    final prev = <(int, int), (int, int)>{};
    final open = SplayTreeSet<(int, int, int)>(
      (p, q) => p.$1 != q.$1
          ? p.$1 - q.$1
          : p.$2 != q.$2
              ? p.$2 - q.$2
              : p.$3 - q.$3,
    );
    dist[a.$2][a.$1] = 0;
    open.add((0, a.$1, a.$2));
    (int, int)? end;
    while (open.isNotEmpty) {
      final (d, x, y) = open.first;
      open.remove(open.first);
      if (d > dist[y][x]) continue;
      if (isGoal((x, y))) {
        end = (x, y);
        break;
      }
      for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = x + dx, ny = y + dy;
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        final c = g[ny][nx];
        if (blocked.contains(c)) continue;
        // はしの木は、切れ目でなければ切らない
        final border = nx == 0 || ny == 0 || nx == w - 1 || ny == h - 1;
        if (border && c != '.' && (nx, ny) != b) continue;
        final cost = switch (c) {
              '.' || 'B' => 2,
              'T' || '#' => 6,
              _ => 9,
            } +
            noise[ny][nx];
        final nd = d + cost;
        if (nd < dist[ny][nx]) {
          dist[ny][nx] = nd;
          prev[(nx, ny)] = (x, y);
          open.add((nd, nx, ny));
        }
      }
    }
    var p = end;
    while (p != null && p != a) {
      final c = g[p.$2][p.$1];
      if (c == 'T' || c == '#') {
        g[p.$2][p.$1] = '.';
      } else if (c == '~') {
        g[p.$2][p.$1] = 'B';
      }
      p = prev[p];
    }
  }
}
