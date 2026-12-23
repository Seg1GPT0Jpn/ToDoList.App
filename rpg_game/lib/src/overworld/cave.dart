import '../world/terrain.dart';
import 'overworld.dart';

/// 洞くつ（道のとちゅうの入口から入る。岩を押して床のスイッチにのせると扉が開き、奥にボス）
///
/// 地図の文字：
///   #  岩のかべ   .  地面   R  押せる岩   P  床のスイッチ   D  扉（スイッチで開く）
///   K  ボス       *  落とし物   いちばん下の行の「.」が出口
class CaveDef {
  const CaveDef({
    required this.id,
    required this.parentId,
    required this.name,
    required this.rows,
    required this.bossName,
    required this.bossLook,
    required this.bossColor,
    required this.bossLines,
    required this.bossDefeat,
  });

  final String id;

  /// 入口のある道
  final String parentId;
  final String name;
  final List<String> rows;
  final String bossName;
  final String bossLook;
  final int bossColor;
  final List<String> bossLines;
  final String bossDefeat;

  OverworldArea get parent => Overworld.area(parentId);

  /// ボスの強さ（入口のある道より強い）
  int get level => parent.level + 5;

  OverworldArea get area => OverworldArea(
        id: id,
        name: name,
        kind: AreaKind.cave,
        terrain: Terrain.cave,
        col: parent.col,
        row: parent.row,
        level: level,
        worldId: parent.worldId,
        intro: '奥から、つめたい風がふいてくる…。',
      );

  /// 扉を開けた・ボスを倒した記録（RpgProgress.fieldFlags）
  String get doorFlag => 'cavedoor:$id';
  String get bossFlag => 'cave:$id';

  static const _a = [
    '####################',
    '#..*...#.......K...#',
    '#......#...........#',
    '#......#####D#######',
    '#..................#',
    '#..###......###....#',
    '#..#P#..R...#......#',
    '#..#.#......#..##..#',
    '#.......##.........#',
    '#.R.....##....*....#',
    '#..........###.....#',
    '####.......#.......#',
    '#..........#.......#',
    '#########...########',
  ];

  static const _b = [
    '####################',
    '#...K..............#',
    '#..................#',
    '#########D##########',
    '#.....#......#.....#',
    '#.R...#..P...#..*..#',
    '#.....#......#.....#',
    '#..#..###.####.....#',
    '#..#...............#',
    '#..#####..R..#####.#',
    '#..................#',
    '#.###.#######.###..#',
    '#..................#',
    '########...#########',
  ];

  static List<String> _mirror(List<String> rows) => [
        for (final r in rows) String.fromCharCodes(r.codeUnits.reversed),
      ];

  static final all = <CaveDef>[
    const CaveDef(
      id: 'cave_whisper',
      parentId: 'leaf_forest',
      name: 'ささやきの洞くつ',
      rows: _a,
      bossName: 'ささやく大辞典',
      bossLook: 'book',
      bossColor: 0xFF4A2E5A,
      bossLines: [
        'ページのすきまから、ひくい声がひびく。',
        '「わが ことばの迷路に まよいこんだ者よ…ためしてやろう」',
      ],
      bossDefeat: '大辞典はしずかに閉じ、光る欠片をのこした。',
    ),
    const CaveDef(
      id: 'cave_drop',
      parentId: 'lakeside',
      name: 'しずくの洞くつ',
      rows: _b,
      bossName: '湖の主',
      bossLook: 'leviathan',
      bossColor: 0xFF2B6F9E,
      bossLines: ['水面が大きくもり上がった！', '「ここは わたしの すみかだ…出ていけ！」'],
      bossDefeat: '湖の主は水の底へ帰っていった。',
    ),
    CaveDef(
      id: 'cave_crystal',
      parentId: 'west_road',
      name: '結晶の洞くつ',
      rows: _mirror(_a),
      bossName: '結晶の番人',
      bossLook: 'golem',
      bossColor: 0xFF5FB8D0,
      bossLines: ['結晶がきしみ、巨大な影が立ち上がる。', '「この先へは…通さぬ」'],
      bossDefeat: '番人はくずれ、きらめく結晶だけがのこった。',
    ),
  ];

  static CaveDef? byId(String id) => all.where((c) => c.id == id).firstOrNull;

  static CaveDef? inParent(String parentId) =>
      all.where((c) => c.parentId == parentId).firstOrNull;

  /// 洞くつの地図
  OverworldMapData build() {
    final rocks = <(int, int)>[];
    final items = <(int, int)>[];
    final rows = <String>[];
    for (var y = 0; y < this.rows.length; y++) {
      final b = StringBuffer();
      for (var x = 0; x < this.rows[y].length; x++) {
        final ch = this.rows[y][x];
        switch (ch) {
          case 'R':
            rocks.add((x, y));
            b.write('.');
          case '*':
            items.add((x, y));
            b.write('.');
          case '#':
            b.write('T');
          default:
            b.write(ch);
        }
      }
      rows.add(b.toString());
    }
    final h = rows.length, w = rows.first.length;
    final bottom = rows.last;
    final from = bottom.indexOf('.'), to = bottom.lastIndexOf('.');
    return OverworldMapData(
      area: area,
      rows: rows,
      terrain: List.generate(h, (_) => List.filled(w, Terrain.cave)),
      exits: [
        OverworldExit(side: Side.south, target: parentId, from: from, to: to),
      ],
      landmarks: const [],
      npcs: const [],
      spawnCells: const [],
      signText: name,
      rocks: rocks,
      items: items,
    );
  }
}
