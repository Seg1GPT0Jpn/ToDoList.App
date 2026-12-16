import 'dart:math';

import '../vocab/fsrs.dart';
import '../vocab/similar_choices.dart';
import '../vocab/vocab_book.dart';
import '../vocab/vocab_progress.dart';

/// ワードシティ：英単語の問題を解いてお金をかせぎ、街を発展させるゲーム。
///
/// - 意味編（あてはまる意味をすべて選ぶ）・スペル編（例文の空欄に単語を入力）でお金をかせぐ
/// - お金と資材で建物を建て、人口と収入をふやす
/// - ライバル市長との対戦に勝つと、その市と有利な条件で貿易（資材の売り買い）ができる
/// - クリア条件のあるシナリオと、制限のない自由モードがある
///
/// ここは画面と切りはなした計算だけ（保存は JSON）。
enum CityBuildingType {
  house('住宅', coins: 60, materials: 0, pop: 40),
  apartment('マンション', coins: 180, materials: 15, pop: 140),
  shop('商店街', coins: 120, materials: 5, pop: 10, income: 25),
  factory('工場', coins: 160, materials: 0, pop: 15, produce: 6),
  school('学校', coins: 200, materials: 10, pop: 20, bonus: 10),
  park('公園', coins: 90, materials: 0, pop: 0, happy: 15),
  port('港', coins: 300, materials: 30, pop: 30, income: 15),
  tower('ランドマークタワー',
      coins: 900, materials: 120, pop: 200, income: 60, happy: 30),

  // ── 飾り・地面（レベルなし。人口の上乗せが少しある）
  road('道路', coins: 10, materials: 0, pop: 0, decor: true),
  water('川・池', coins: 20, materials: 0, pop: 0, happy: 1, decor: true),
  plaza('広場', coins: 30, materials: 0, pop: 0, happy: 2, decor: true),
  forest('森', coins: 25, materials: 0, pop: 0, happy: 3, decor: true),
  flowers('花畑', coins: 30, materials: 0, pop: 0, happy: 3, decor: true),
  farm('畑', coins: 40, materials: 0, pop: 0, income: 3, decor: true),
  fountain('噴水', coins: 80, materials: 0, pop: 0, happy: 6, decor: true),
  statue('銅像', coins: 150, materials: 10, pop: 0, happy: 10, decor: true),

  /// ブロックを積んで自由につくる建物（人口・上乗せはブロックの数と種類で決まる）
  custom('ブロック建築', coins: 50, materials: 0, pop: 0);

  const CityBuildingType(
    this.label, {
    required this.coins,
    required this.materials,
    required this.pop,
    this.income = 0,
    this.produce = 0,
    this.bonus = 0,
    this.happy = 0,
    this.decor = false,
  });

  final String label;

  /// 飾り・地面（建物の数には入れない）
  final bool decor;

  /// ブロック建築の人口の上限
  static const customMaxPop = 160;

  /// となりの同じものとつながって見えるもの（道路・川）
  bool get connects => this == road || this == water;

  /// 建てるのに必要なお金・資材（レベル1）
  final int coins;
  final int materials;

  /// レベル1の人口・1日の収入・1日にできる資材・問題の報酬の上乗せ（％）・人口の上乗せ（％）
  final int pop;
  final int income;
  final int produce;
  final int bonus;
  final int happy;

  /// 最大レベル（タワー・飾り・ブロック建築はレベル1のみ）
  int get maxLevel => this == tower || decor || this == custom ? 1 : 3;

  /// [level] にするための費用（建てるときは level=1）
  ({int coins, int materials}) costFor(int level) =>
      (coins: coins * level, materials: materials * level);

  String get effect => [
        if (this == custom)
          'ブロックを積んで自由につくる。ブロック3つで人口+1（最大$customMaxPop）・種類ごとに人口+1%',
        if (this == road) '道。となりの道路とつながる',
        if (this == water) 'となりの川・池とつながる',
        if (pop > 0) '人口+$pop',
        if (income > 0) '収入+$income/日',
        if (produce > 0) '資材+$produce/日',
        if (bonus > 0) '問題の報酬+$bonus%',
        if (happy > 0) '人口+$happy%',
      ].join('・');
}

/// 区画に建っている建物
class CityTile {
  const CityTile(this.type, [this.level = 1, this.flip = false, this.blocks]);
  final CityBuildingType type;
  final int level;

  /// 左右を反対向きにする
  final bool flip;

  /// ブロック建築のブロック（[CityBlocks] の形。ほかの建物は null）
  final String? blocks;

  CityTile copyWith({int? level, bool? flip, String? blocks}) => CityTile(
      type, level ?? this.level, flip ?? this.flip, blocks ?? this.blocks);

  /// ブロックの数と種類
  int get blockCount => CityBlocks.count(blocks);
  int get blockKinds => CityBlocks.kinds(blocks);

  int get pop => type == CityBuildingType.custom
      ? min(CityBuildingType.customMaxPop, blockCount ~/ 3)
      : type.pop * level;
  int get happy => type == CityBuildingType.custom
      ? min(12, blockKinds)
      : type.happy * level;
  int get income => type.income * level;
  int get produce => type.produce * level;
  int get bonus => type.bonus * level;

  List<Object> toJson() => [
        type.name,
        level,
        if (flip || blocks != null) flip ? 1 : 0,
        if (blocks != null) blocks!,
      ];

  static CityTile? fromJson(Object? j) {
    if (j is! List || j.length < 2) return null;
    final t = CityBuildingType.values.where((v) => v.name == j[0]).firstOrNull;
    final l = j[1];
    if (t == null || l is! int) return null;
    final b = j.length > 3 && j[3] is String ? j[3] as String : null;
    return CityTile(
      t,
      l.clamp(1, t.maxLevel),
      j.length > 2 && j[2] == 1,
      b == null ? null : CityBlocks.clean(b),
    );
  }
}

/// ブロック建築のブロック（1区画に 8×8、高さ 12）。
///
/// 文字列の1文字が1マス（'.' は空）。並びは 高さ k → 行 j → 列 i。
/// 列 i は盤の「列」と同じ向き（右下へ）、行 j は「行」と同じ向き（左下へ）。
enum CityBlock {
  grass('g', '草', 1),
  dirt('d', '土', 1),
  stone('s', '石', 1),
  cobble('c', '石れんが', 2),
  planks('p', '木の板', 2),
  log('l', '丸太', 2),
  leaves('f', '葉', 1),
  brick('b', 'レンガ', 2),
  roof('t', '屋根がわら', 2),
  white('w', '白', 2),
  black('k', '黒', 2),
  red('r', '赤', 2),
  orange('o', 'オレンジ', 2),
  yellow('y', '黄', 2),
  lime('e', '黄緑', 2),
  blue('u', '青', 2),
  pink('m', 'ピンク', 2),
  purple('v', 'むらさき', 2),
  sand('n', '砂', 1),
  water('a', '水', 3),
  glass('i', 'ガラス', 3),
  lamp('h', 'ランプ', 5),
  gold('x', '金', 10);

  const CityBlock(this.char, this.label, this.cost);
  final String char;
  final String label;

  /// 1つ置くのにかかるお金（取りのぞくともどる）
  final int cost;

  static final _byChar = {for (final b in values) b.char: b};
  static CityBlock? of(String c) => _byChar[c];
}

/// ブロック建築の計算
class CityBlocks {
  const CityBlocks._();
  static const w = 8;
  static const h = 12;
  static const length = w * w * h;

  static String get empty => List.filled(length, '.').join();

  static int index(int i, int j, int k) => (k * w + j) * w + i;

  /// 知らない文字や長さのちがいを直す
  static String clean(String s) {
    final b = StringBuffer();
    for (var x = 0; x < length; x++) {
      final c = x < s.length ? s[x] : '.';
      b.write(CityBlock.of(c) == null ? '.' : c);
    }
    return b.toString();
  }

  static int count(String? s) {
    if (s == null) return 0;
    var n = 0;
    for (var x = 0; x < s.length; x++) {
      if (s.codeUnitAt(x) != 46) n++;
    }
    return n;
  }

  static int kinds(String? s) {
    if (s == null) return 0;
    return {
      for (var x = 0; x < s.length; x++)
        if (s.codeUnitAt(x) != 46) s[x],
    }.length;
  }

  /// ブロックの代金の合計
  static int cost(String? s) {
    if (s == null) return 0;
    var n = 0;
    for (var x = 0; x < s.length; x++) {
      n += CityBlock.of(s[x])?.cost ?? 0;
    }
    return n;
  }

  /// 上から見て、右回りに90度まわす
  static String rotate(String s) {
    final out = List.filled(length, '.');
    for (var k = 0; k < h; k++) {
      for (var j = 0; j < w; j++) {
        for (var i = 0; i < w; i++) {
          out[index(w - 1 - j, i, k)] = s[index(i, j, k)];
        }
      }
    }
    return out.join();
  }

  /// ひな形：小さな家
  static String get house {
    final b = empty.split('');
    void put(int i, int j, int k, String c) => b[index(i, j, k)] = c;
    for (var i = 0; i < w; i++) {
      for (var j = 0; j < w; j++) {
        put(i, j, 0, 'g');
      }
    }
    for (var k = 1; k <= 3; k++) {
      for (var i = 1; i <= 6; i++) {
        for (var j = 1; j <= 6; j++) {
          final wall = i == 1 || i == 6 || j == 1 || j == 6;
          if (!wall) continue;
          final corner = (i == 1 || i == 6) && (j == 1 || j == 6);
          final window =
              k == 2 && !corner && (i == 3 || i == 4 || j == 3 || j == 4);
          put(
              i,
              j,
              k,
              corner
                  ? 'l'
                  : window
                      ? 'i'
                      : 'p');
        }
      }
    }
    put(3, 6, 1, '.');
    put(3, 6, 2, '.');
    for (var k = 4; k <= 6; k++) {
      final d = k - 4;
      for (var i = 1 + d; i <= 6 - d; i++) {
        for (var j = 1; j <= 6; j++) {
          put(i, j, k, 't');
        }
      }
    }
    put(6, 7, 1, 'h');
    return b.join();
  }
}

/// ライバル市長（対戦の相手）
enum RivalMayor {
  minato('ミナト市', 'やさしい', accuracy: 0.55, buy: 9, sell: 8, trades: 3, prize: 40),
  kasumi('カスミ市', 'ふつう', accuracy: 0.72, buy: 7, sell: 10, trades: 4, prize: 70),
  ryugu('リュウグウ市', 'つよい',
      accuracy: 0.88, buy: 5, sell: 12, trades: 5, prize: 120);

  const RivalMayor(
    this.city,
    this.level, {
    required this.accuracy,
    required this.buy,
    required this.sell,
    required this.trades,
    required this.prize,
  });

  final String city;
  final String level;

  /// 1問に正解する確率
  final double accuracy;

  /// 勝ったあとの貿易：資材1つを買う値段・売る値段、その条件で取引できる回数
  final int buy;
  final int sell;
  final int trades;

  /// 勝ったときの賞金
  final int prize;

  /// [n] 問の対戦で、相手が正解する数
  int play(int n, Random rng) {
    var c = 0;
    for (var i = 0; i < n; i++) {
      if (rng.nextDouble() < accuracy) c++;
    }
    return c;
  }
}

/// 有利な貿易の条件（対戦に勝ったときにもらえる）
class TradeDeal {
  const TradeDeal(this.rival, this.remaining);
  final RivalMayor rival;
  final int remaining;

  Map<String, Object> toJson() => {'r': rival.name, 'n': remaining};

  static TradeDeal? fromJson(Object? j) {
    if (j is! Map) return null;
    final r = RivalMayor.values.where((v) => v.name == j['r']).firstOrNull;
    final n = j['n'];
    if (r == null || n is! int || n <= 0) return null;
    return TradeDeal(r, n);
  }
}

/// シナリオ（クリア条件つき）
class CityScenario {
  const CityScenario({
    required this.id,
    required this.title,
    required this.goal,
    required this.days,
    required this.check,
    this.startCoins = 300,
    this.startMaterials = 10,
  });

  final String id;
  final String title;

  /// クリア条件の説明
  final String goal;

  /// この日数のうちに達成する
  final int days;
  final bool Function(WordCity c) check;
  final int startCoins;
  final int startMaterials;

  static final all = <CityScenario>[
    CityScenario(
      id: 's1',
      title: 'はじめての町',
      goal: '人口 300人',
      days: 10,
      check: (c) => c.population >= 300,
    ),
    CityScenario(
      id: 's2',
      title: '工業の町',
      goal: '工場を3つ建て、人口 600人',
      days: 15,
      check: (c) =>
          c.count(CityBuildingType.factory) >= 3 && c.population >= 600,
    ),
    CityScenario(
      id: 's3',
      title: '港町の貿易',
      goal: '港を建て、資材を 150 ためる',
      days: 18,
      check: (c) => c.count(CityBuildingType.port) >= 1 && c.materials >= 150,
    ),
    CityScenario(
      id: 's4',
      title: '学園都市',
      goal: '学校をレベル3にし、人口 1000人',
      days: 22,
      check: (c) =>
          c.tiles.values
              .any((t) => t.type == CityBuildingType.school && t.level >= 3) &&
          c.population >= 1000,
    ),
    CityScenario(
      id: 's5',
      title: 'ランドマークのある街',
      goal: 'ランドマークタワーを建て、人口 1500人',
      days: 30,
      check: (c) =>
          c.count(CityBuildingType.tower) >= 1 && c.population >= 1500,
    ),
  ];

  static CityScenario? byId(String? id) =>
      all.where((s) => s.id == id).firstOrNull;
}

/// 1つの街の状態
class WordCity {
  WordCity({
    required this.id,
    this.scenarioId,
    this.coins = 300,
    this.materials = 10,
    this.day = 1,
    Map<int, CityTile>? tiles,
    this.deal,
    this.solved = 0,
    this.wins = 0,
    this.clearedDay,
    this.bestCombo = 0,
    this.perfects = 0,
    Set<String>? claimed,
    this.size = startSize,
  })  : tiles = tiles ?? {},
        claimed = claimed ?? {};

  /// 自由モード
  factory WordCity.free() => WordCity(id: 'free');

  factory WordCity.scenario(CityScenario s) => WordCity(
        id: s.id,
        scenarioId: s.id,
        coins: s.startCoins,
        materials: s.startMaterials,
      );

  /// 土地の広さ：はじめは 6×6、広げると最大 12×12。
  /// 区画の番号は「行×12＋列」（広げても番号は変わらない）
  static const startSize = 6;
  static const maxSize = 12;
  static const stride = maxSize;
  static const cells = maxSize * maxSize;

  /// 次の広さにするための費用（もう広げられなければ null）
  ({int size, int coins, int materials})? get nextLand => switch (size) {
        6 => (size: 8, coins: 400, materials: 0),
        8 => (size: 10, coins: 1200, materials: 20),
        10 => (size: 12, coins: 3000, materials: 60),
        _ => null,
      };

  /// 1回の問題（ラウンド）の数
  static const roundSize = 10;

  /// 市場の値段（資材1つ）：対戦に勝つと、もっと有利な値段で取引できる
  static const marketBuy = 12;
  static const marketSell = 6;

  /// 1問正解したときのお金（意味編・スペル編）
  static const meaningReward = 20;
  static const spellingReward = 35;

  /// 1回目で全問正解したときのボーナス
  static const perfectBonus = 100;

  /// コンボの倍率：3コンボで×1.2、5コンボで FEVER ×1.5、8コンボで ×2
  static double comboRate(int combo) => combo >= 8
      ? 2.0
      : combo >= 5
          ? 1.5
          : combo >= 3
              ? 1.2
              : 1.0;

  /// FEVER（5コンボ以上）
  static bool fever(int combo) => combo >= 5;

  /// コンボの倍率をかけた1問のお金
  static int comboReward(int reward, int combo) =>
      (reward * comboRate(combo)).round();

  /// 街の規模（人口の目安と名前）
  static const ranks = [
    (0, '村'),
    (300, '町'),
    (800, '都市'),
    (1500, '大都市'),
    (3000, 'メガシティ'),
  ];

  final String id;

  /// シナリオ（自由モードは null）
  final String? scenarioId;
  int coins;
  int materials;
  int day;

  /// 区画の番号（0〜35）→ 建物
  final Map<int, CityTile> tiles;
  TradeDeal? deal;

  /// 正解した問題の数・対戦で勝った数
  int solved;
  int wins;

  /// クリアした日（まだなら null）
  int? clearedDay;

  /// いちばん長いコンボ・1回目で全問正解した回数
  int bestCombo;
  int perfects;

  /// 受け取ったミッションの id
  final Set<String> claimed;

  /// いまの土地の広さ（size×size）
  int size;

  /// 区画が土地の中か
  bool inside(int cell) =>
      cell >= 0 &&
      cell < cells &&
      cell % stride < size &&
      cell ~/ stride < size;

  /// 土地を広げる（できなければ理由）
  String? expand() {
    final n = nextLand;
    if (n == null) return 'これ以上広げられません';
    if (coins < n.coins) return 'お金が足りません（${n.coins}）';
    if (materials < n.materials) return '資材が足りません（${n.materials}）';
    coins -= n.coins;
    materials -= n.materials;
    size = n.size;
    return null;
  }

  /// 建物の数（飾り・地面は入れない）
  int get buildings => tiles.values.where((t) => !t.type.decor).length;

  /// 道路・川のつながり（1＝奥右、2＝手前右、4＝手前左、8＝奥左）
  int connections(int cell) {
    final t = tiles[cell]?.type;
    if (t == null || !t.connects) return 0;
    final c = cell % stride, r = cell ~/ stride;
    bool same(int cc, int rr) =>
        cc >= 0 &&
        rr >= 0 &&
        cc < size &&
        rr < size &&
        tiles[rr * stride + cc]?.type == t;
    return (same(c, r - 1) ? 1 : 0) |
        (same(c + 1, r) ? 2 : 0) |
        (same(c, r + 1) ? 4 : 0) |
        (same(c - 1, r) ? 8 : 0);
  }

  /// 向きを変える
  void flip(int cell) {
    final t = tiles[cell];
    if (t != null) tiles[cell] = t.copyWith(flip: !t.flip);
  }

  /// ブロック建築のブロックを保存する。ふえたブロックの代金をはらい、へったらもどす
  String? saveBlocks(int cell, String blocks) {
    final t = tiles[cell];
    if (t == null || t.type != CityBuildingType.custom) return 'ブロック建築がありません';
    final b = CityBlocks.clean(blocks);
    final diff = CityBlocks.cost(b) - CityBlocks.cost(t.blocks);
    if (diff > coins) return 'お金が足りません（あと${diff - coins}）';
    coins -= diff;
    tiles[cell] = t.copyWith(blocks: b);
    _checkClear();
    return null;
  }

  CityScenario? get scenario => CityScenario.byId(scenarioId);
  bool get isFree => scenarioId == null;
  bool get cleared => clearedDay != null;

  /// シナリオで、日数を使い切ってクリアできなかった
  bool get failed {
    final s = scenario;
    return s != null && !cleared && day > s.days;
  }

  int count(CityBuildingType t) =>
      tiles.values.where((x) => x.type == t).length;

  int _sum(int Function(CityTile t) f) =>
      tiles.values.fold(0, (a, t) => a + f(t));

  /// 人口の上乗せ（公園・飾りなど、％。最大 +150%）
  int get happiness => min(150, _sum((t) => t.happy));

  int get population => _sum((t) => t.pop) * (100 + happiness) ~/ 100;
  int get income => _sum((t) => t.income) + population ~/ 20;
  int get production => _sum((t) => t.produce);

  /// 問題の報酬の上乗せ（学校。最大 +60%）
  int get bonus => min(60, _sum((t) => t.bonus));

  /// 港があると、市場でも少し安く買える
  int get buyPrice =>
      deal?.rival.buy ?? (marketBuy - min(3, count(CityBuildingType.port) * 2));
  int get sellPrice => deal?.rival.sell ?? marketSell;

  /// 街の規模（0＝村 … 4＝メガシティ）
  int get rankLevel {
    final p = population;
    var l = 0;
    for (var i = 0; i < ranks.length; i++) {
      if (p >= ranks[i].$1) l = i;
    }
    return l;
  }

  String get rank => ranks[rankLevel].$2;

  /// 次の規模（いちばん上なら null）
  (int, String)? get nextRank =>
      rankLevel + 1 < ranks.length ? ranks[rankLevel + 1] : null;

  /// 問題に正解したときのお金（学校の上乗せこみ）
  int reward(int base) => base * (100 + bonus) ~/ 100;

  /// 正解した問題の報酬を受け取る
  ///
  /// [partial] は意味編の部分点（正解の一部だけ選べた問題の割合の合計）、
  /// [combo] はコンボで上乗せされたお金、[best] はその回のいちばん長いコンボ。
  /// 1回目で全問正解なら PERFECT ボーナスも入る
  int earn(
    int base,
    int correct, {
    double partial = 0,
    int combo = 0,
    int best = 0,
  }) {
    final perfect = correct >= roundSize;
    final got = reward(base) * correct +
        (reward(base) * partial).round() +
        combo +
        (perfect ? perfectBonus : 0);
    coins += got;
    solved += correct;
    if (perfect) perfects++;
    bestCombo = max(bestCombo, best);
    return got;
  }

  /// まだ受け取っていない、達成したミッション
  List<CityMission> get claimable => [
        for (final m in CityMission.all)
          if (!claimed.contains(m.id) && m.done(this)) m,
      ];

  /// ミッションのごほうびを受け取る（できなければ理由）
  String? claim(CityMission m) {
    if (claimed.contains(m.id)) return 'もう受け取りました';
    if (!m.done(this)) return 'まだ達成していません';
    claimed.add(m.id);
    coins += m.coins;
    materials += m.materials;
    return null;
  }

  /// 建てられるか（できなければ理由）
  String? canBuild(int cell, CityBuildingType t) {
    if (!inside(cell)) return '区画がありません';
    if (tiles.containsKey(cell)) return 'もう建物があります';
    if (t == CityBuildingType.tower && count(t) > 0) return 'タワーは1つだけです';
    final c = t.costFor(1);
    if (coins < c.coins) return 'お金が足りません（${c.coins}）';
    if (materials < c.materials) return '資材が足りません（${c.materials}）';
    return null;
  }

  String? build(int cell, CityBuildingType t) {
    final e = canBuild(cell, t);
    if (e != null) return e;
    final c = t.costFor(1);
    coins -= c.coins;
    materials -= c.materials;
    tiles[cell] = CityTile(
      t,
      1,
      false,
      t == CityBuildingType.custom ? CityBlocks.empty : null,
    );
    _checkClear();
    return null;
  }

  String? canUpgrade(int cell) {
    final t = tiles[cell];
    if (t == null) return '建物がありません';
    if (t.level >= t.type.maxLevel) return 'これ以上あげられません';
    final c = t.type.costFor(t.level + 1);
    if (coins < c.coins) return 'お金が足りません（${c.coins}）';
    if (materials < c.materials) return '資材が足りません（${c.materials}）';
    return null;
  }

  String? upgrade(int cell) {
    final e = canUpgrade(cell);
    if (e != null) return e;
    final t = tiles[cell]!;
    final c = t.type.costFor(t.level + 1);
    coins -= c.coins;
    materials -= c.materials;
    tiles[cell] = t.copyWith(level: t.level + 1);
    _checkClear();
    return null;
  }

  /// とりこわす（費用の半分のお金がもどる）
  void demolish(int cell) {
    final t = tiles.remove(cell);
    if (t == null) return;
    var back = 0;
    for (var l = 1; l <= t.level; l++) {
      back += t.type.costFor(l).coins;
    }
    // ブロックの代金は全部もどる
    coins += back ~/ 2 + CityBlocks.cost(t.blocks);
  }

  /// 資材を [n] 個買う
  String? buy(int n) {
    if (n <= 0) return null;
    final cost = buyPrice * n;
    if (coins < cost) return 'お金が足りません（$cost）';
    coins -= cost;
    materials += n;
    _useDeal();
    _checkClear();
    return null;
  }

  /// 資材を [n] 個売る
  String? sell(int n) {
    if (n <= 0) return null;
    if (materials < n) return '資材が足りません';
    coins += sellPrice * n;
    materials -= n;
    _useDeal();
    return null;
  }

  void _useDeal() {
    final d = deal;
    if (d == null) return;
    deal = d.remaining <= 1 ? null : TradeDeal(d.rival, d.remaining - 1);
  }

  /// 対戦の結果。勝てば賞金と、有利な貿易の条件をもらう
  ({bool win, int prize}) battle(RivalMayor r, int mine, int theirs) {
    final win = mine > theirs;
    var prize = 0;
    if (win) {
      prize = r.prize;
      coins += prize;
      wins++;
      deal = TradeDeal(r, r.trades);
    } else {
      // 負けても、正解した分だけ少しもらえる
      prize = mine * 2;
      coins += prize;
    }
    return (win: win, prize: prize);
  }

  /// 1日が終わる（問題を1ラウンド解くか、対戦すると1日進む）。収入と資材が入る
  ({int income, int produced}) endDay() {
    final i = income, p = production;
    coins += i;
    materials += p;
    day++;
    _checkClear();
    return (income: i, produced: p);
  }

  void _checkClear() {
    final s = scenario;
    if (s == null || cleared || day > s.days) return;
    if (s.check(this)) clearedDay = day;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        's': scenarioId,
        'c': coins,
        'm': materials,
        'd': day,
        't': {for (final e in tiles.entries) '${e.key}': e.value.toJson()},
        'deal': deal?.toJson(),
        'ok': solved,
        'w': wins,
        'clr': clearedDay,
        'bc': bestCombo,
        'pf': perfects,
        'cl': claimed.toList(),
        'v': 2,
        'sz': size,
      };

  static WordCity? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'];
    if (id is! String) return null;
    final tiles = <int, CityTile>{};
    final t = j['t'];
    // 前の形（6×6、区画の番号は 行×6＋列）は、いまの番号になおす
    final old = j['v'] == null;
    if (t is Map) {
      for (final e in t.entries) {
        var k = int.tryParse('${e.key}');
        final v = CityTile.fromJson(e.value);
        if (k == null || v == null) continue;
        if (old) {
          if (k < 0 || k >= 36) continue;
          k = k ~/ 6 * stride + k % 6;
        }
        if (k >= 0 && k < cells) tiles[k] = v;
      }
    }
    int n(String k, int d) => (j[k] as num?)?.toInt() ?? d;
    return WordCity(
      id: id,
      scenarioId: j['s'] as String?,
      coins: n('c', 0),
      materials: n('m', 0),
      day: n('d', 1),
      tiles: tiles,
      deal: TradeDeal.fromJson(j['deal']),
      solved: n('ok', 0),
      wins: n('w', 0),
      clearedDay: (j['clr'] as num?)?.toInt(),
      size: n('sz', startSize).clamp(startSize, maxSize),
      bestCombo: n('bc', 0),
      perfects: n('pf', 0),
      claimed: {
        if (j['cl'] case final List l)
          for (final x in l)
            if (x is String) x,
      },
    );
  }
}

/// ミッション：達成するとごほうび（コイン・資材）を受け取れる
class CityMission {
  const CityMission(
    this.id,
    this.title,
    this.target,
    this._value, {
    this.coins = 0,
    this.materials = 0,
  });

  final String id;
  final String title;
  final int target;
  final int Function(WordCity c) _value;
  final int coins;
  final int materials;

  /// いまの値（目標で頭打ち）
  int value(WordCity c) => min(target, _value(c));
  bool done(WordCity c) => _value(c) >= target;

  static int _lv3(WordCity c) =>
      c.tiles.values.where((t) => t.level >= 3).length;

  static final all = <CityMission>[
    CityMission('build1', 'はじめての建物を建てる', 1, (c) => c.buildings, coins: 50),
    CityMission('build5', '建物を5つ建てる', 5, (c) => c.buildings, coins: 150),
    CityMission('build12', '建物を12こ建てる', 12, (c) => c.buildings,
        coins: 300, materials: 10),
    CityMission('build24', '建物を24こ建てる', 24, (c) => c.buildings,
        coins: 800, materials: 20),
    CityMission('lv3', 'Lv.3の建物をつくる', 1, _lv3, coins: 200),
    CityMission('lv3x5', 'Lv.3の建物を5つ', 5, _lv3, coins: 600, materials: 15),
    CityMission('tower', 'タワーを建てる', 1, (c) => c.count(CityBuildingType.tower),
        coins: 500),
    CityMission('town', '町になる（人口300）', 300, (c) => c.population, coins: 200),
    CityMission('city', '都市になる（人口800）', 800, (c) => c.population,
        coins: 400, materials: 10),
    CityMission('metro', '大都市になる（人口1500）', 1500, (c) => c.population,
        coins: 800, materials: 20),
    CityMission('mega', 'メガシティになる（人口3000）', 3000, (c) => c.population,
        coins: 1500, materials: 30),
    CityMission('solve30', '30問正解する', 30, (c) => c.solved, coins: 100),
    CityMission('solve100', '100問正解する', 100, (c) => c.solved, coins: 300),
    CityMission('solve300', '300問正解する', 300, (c) => c.solved,
        coins: 800, materials: 20),
    CityMission('solve1000', '1000問正解する', 1000, (c) => c.solved,
        coins: 2000, materials: 50),
    CityMission('combo5', '5コンボ（FEVER）を出す', 5, (c) => c.bestCombo, coins: 100),
    CityMission('combo10', '10コンボを出す', 10, (c) => c.bestCombo, coins: 300),
    CityMission('perfect1', 'PERFECT（1回目で全問正解）', 1, (c) => c.perfects,
        coins: 200),
    CityMission('perfect5', 'PERFECTを5回', 5, (c) => c.perfects,
        coins: 600, materials: 10),
    CityMission('win1', '対戦で1回勝つ', 1, (c) => c.wins, coins: 100),
    CityMission('win5', '対戦で5回勝つ', 5, (c) => c.wins, coins: 400, materials: 10),
    CityMission(
        'decor10', '飾り・道路を10こ置く', 10, (c) => c.tiles.length - c.buildings,
        coins: 100),
    CityMission(
        'decor40', '飾り・道路を40こ置く', 40, (c) => c.tiles.length - c.buildings,
        coins: 400),
    CityMission('blocks50', 'ブロック建築でブロックを50こ積む', 50,
        (c) => c.tiles.values.fold(0, (a, t) => a + t.blockCount),
        coins: 150),
    CityMission('blocks300', 'ブロックを300こ積む', 300,
        (c) => c.tiles.values.fold(0, (a, t) => a + t.blockCount),
        coins: 500, materials: 10),
    CityMission('land8', '土地を 8×8 に広げる', 8, (c) => c.size, coins: 150),
    CityMission('land12', '土地を 12×12 に広げる', 12, (c) => c.size,
        coins: 1000, materials: 30),
  ];
}

/// 意味編の問題：あてはまる意味をすべて選ぶ
class CityMeaningQuestion {
  const CityMeaningQuestion(this.card, this.options, this.correct);
  final VocabCard card;
  final List<String> options;

  /// 正しい選択肢の番号
  final Set<int> correct;

  bool check(Set<int> chosen) =>
      chosen.length == correct.length && chosen.containsAll(correct);

  /// 点数（0〜1）。まちがいを1つでも選んだら 0。
  /// まちがいがなければ、選べた正解の割合（部分点）
  double score(Set<int> chosen) {
    if (chosen.isEmpty || !correct.containsAll(chosen)) return 0;
    return chosen.length / correct.length;
  }
}

/// スペル編の問題：意味と例文（空欄つき）を見て単語を入力する
class CitySpellingQuestion {
  const CitySpellingQuestion({
    required this.card,
    required this.meaning,
    this.cloze,
    this.ja = '',
    this.surface,
  });

  final VocabCard card;

  /// 出す意味（例文の語義、なければ短い意味）
  final String meaning;

  /// 空欄にした例文（なければ null）
  final String? cloze;
  final String ja;

  /// 例文の中の形（活用したもの）
  final String? surface;

  /// 見出しの形でも、例文の中の形でも正解
  bool check(String input) {
    final a = input.trim().toLowerCase();
    if (a.isEmpty) return false;
    if (card.spellingMatches(a)) return true;
    final s = surface?.toLowerCase();
    return s != null && s == a;
  }

  /// 答え（例文があれば例文の中の形）
  String get answer => surface ?? card.term;

  /// ヒント：頭文字と文字数
  String get hint {
    final w = answer;
    return '${w[0]}${List.filled(w.length - 1, '＿').join()}（${w.length}文字）';
  }
}

/// 単語帳から問題を作る
class CityQuiz {
  CityQuiz(this.cards, {Random? random}) : rng = random ?? Random();

  /// 出題する範囲の単語
  final List<VocabCard> cards;
  final Random rng;

  static final _sense = RegExp(r'[①-⑳]');
  static final _pos = RegExp(r'[\[［][^\]］]*[\]］]');

  /// 語義の一覧（例文の語義があればそれを、なければ ①② で区切る）
  static List<String> senses(VocabCard c) {
    final out = <String>[];
    void add(String s) {
      final t = s
          .replaceAll(_pos, '')
          .replaceAll(RegExp(r'（[①-⑳]+は[^）]*）'), '')
          .replaceAll(RegExp(r'〈[^〉]*〉'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim()
          .replaceAll(RegExp(r'^[,，、;；]+|[,，、;；]+$'), '')
          .trim();
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }

    for (final x in c.examples) {
      if (x.sense.trim().isNotEmpty) add(x.sense);
    }
    if (out.isEmpty) {
      final parts = c.meaning.split(_sense);
      if (parts.length > 1) {
        for (final p in parts.skip(1)) {
          add(p);
        }
      } else {
        add(c.meaning);
      }
    }
    return out.take(4).toList();
  }

  /// 出題する単語を選ぶ。
  ///
  /// 学習記録（[progress]）があれば、研究でいちばん効果の大きい「間隔をあけた復習」になるよう、
  /// ① 忘れかけている語（復習の時期が来た語。思い出せる見込みの低い順）
  /// ② まちがえたままの語 ③ まだ練習していない語（1回に [maxNew] 語まで）④ そのほか
  /// の順に選ぶ。スペル編（[skill] が spelling）は、意味を一度練習した語を先にする
  /// （意味がわかる → 書ける、の順に）。
  List<VocabCard> pick(
    int n, {
    BookProgress? progress,
    DateTime? now,
    VocabSkill skill = VocabSkill.meaning,
    int maxNew = 4,
  }) {
    final list = [...cards]..shuffle(rng);
    if (progress == null) return list.take(n).toList();
    final t = now ?? DateTime.now();
    final due = <(VocabCard, double)>[];
    final missed = <VocabCard>[];
    final fresh = <VocabCard>[];
    final rest = <VocabCard>[];
    for (final c in list) {
      final p = progress.cards[c.id];
      final st = p?.skills[skill];
      if (st == null) {
        // スペル編では、意味を練習した語を「新しい語」より先に出す
        final knowsMeaning = (p?.skills[VocabSkill.meaning]?.reps ?? 0) > 0;
        (skill == VocabSkill.spelling && knowsMeaning ? missed : fresh).add(c);
      } else if (!st.due.isAfter(t)) {
        due.add((c, Fsrs.retrievabilityAt(st, t)));
      } else if (st.streak == 0) {
        missed.add(c);
      } else {
        rest.add(c);
      }
    }
    due.sort((a, b) => a.$2.compareTo(b.$2));
    final out = <VocabCard>[
      for (final d in due) d.$1,
      ...missed,
    ].take(n).toList();
    if (out.length < n) out.addAll(fresh.take(min(maxNew, n - out.length)));
    if (out.length < n) out.addAll(rest.take(n - out.length));
    if (out.length < n) {
      out.addAll(fresh.skip(maxNew).take(n - out.length));
    }
    return out..shuffle(rng);
  }

  /// まぎらわしい（品詞・番号・漢字が近い）単語から順に
  List<VocabCard> _similar(VocabCard c) {
    final ranked = SimilarChoices.rank(c, cards, random: rng);
    // 近い順を保ったまま、3語ずつの中で入れかえる（毎回まったく同じ選択肢にならないように）
    return [
      for (var i = 0; i < ranked.length; i += 3)
        ...(ranked.sublist(i, min(i + 3, ranked.length))..shuffle(rng)),
    ];
  }

  CityMeaningQuestion meaning(VocabCard c) {
    final right = senses(c);
    final total = max(5, min(6, right.length + 3));
    // まちがいの選択肢は、意味の近い（まぎらわしい）単語の語義から。
    // まぎらわしい選択肢のほうが、見分ける力と関連する知識が強まる（Little ほか 2012）
    final wrong = <String>[];
    for (final o in [
      ..._similar(c),
      ...([...cards]..shuffle(rng))
    ]) {
      if (o.id == c.id) continue;
      final ss = senses(o)..shuffle(rng);
      for (final x in ss.take(1)) {
        if (!right.contains(x) && !wrong.contains(x)) wrong.add(x);
      }
      if (wrong.length >= total - right.length) break;
    }
    final options = [...right, ...wrong]..shuffle(rng);
    return CityMeaningQuestion(c, options, {
      for (final (i, o) in options.indexed)
        if (right.contains(o)) i,
    });
  }

  CitySpellingQuestion spelling(VocabCard c) {
    final ex = [
      for (final x in c.examples)
        if (VocabCard.clozeOf(x.en, c.term) != null) x,
    ]..shuffle(rng);
    if (ex.isEmpty) {
      if (c.example.isNotEmpty &&
          VocabCard.clozeOf(c.example, c.term) != null) {
        return CitySpellingQuestion(
          card: c,
          meaning: c.shortMeaning,
          cloze: VocabCard.clozeOf(c.example, c.term),
          ja: c.exampleJa,
          surface: VocabCard.clozeWord(c.example, c.term),
        );
      }
      return CitySpellingQuestion(card: c, meaning: c.shortMeaning);
    }
    final x = ex.first;
    return CitySpellingQuestion(
      card: c,
      meaning: x.sense.trim().isEmpty ? c.shortMeaning : x.sense,
      cloze: VocabCard.clozeOf(x.en, c.term),
      ja: x.ja,
      surface: VocabCard.clozeWord(x.en, c.term),
    );
  }

  /// 対戦用：意味を1つ選ぶ4択（速さ勝負なので1つだけ選ぶ）
  ({VocabCard card, List<String> choices, int answer}) duel(VocabCard c) {
    final right = c.shortMeaning;
    final wrong = <String>[];
    for (final o in [
      ..._similar(c),
      ...([...cards]..shuffle(rng))
    ]) {
      final m = o.shortMeaning;
      if (o.id == c.id || m == right || wrong.contains(m)) continue;
      wrong.add(m);
      if (wrong.length == 3) break;
    }
    final choices = [right, ...wrong]..shuffle(rng);
    return (card: c, choices: choices, answer: choices.indexOf(right));
  }
}

/// 1回（ラウンド）の出題の順番。まちがえた語は、少しあとでもう一度出す
/// （同じ回の中で、もう一度思い出す練習をすると定着しやすい。Nakata 2017・Karpicke & Roediger 2008）
class CityRound<Q> {
  CityRound(List<Q> first) : items = [for (final q in first) (q, false)];

  /// 問題と、出し直しかどうか
  final List<(Q, bool)> items;

  /// 出し直すのは1回に何問まで
  static const maxRetries = 3;
  var _retries = 0;

  /// [index] 番目をまちがえたとき、あとでもう一度出す（出し直しの出し直しはしない）
  void missed(int index) {
    final (q, retry) = items[index];
    if (retry || _retries >= maxRetries) return;
    // 少し間をあけて出す。最後の問題のときは、すぐ後になってしまうので出し直さない
    final at = VocabTask.retrySlot(items.length, index) ??
        (index + 1 < items.length ? items.length : null);
    if (at == null) return;
    items.insert(at, (q, true));
    _retries++;
  }
}
