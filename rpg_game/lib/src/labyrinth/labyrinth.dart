import 'dart:math' as math;

import '../battle/cards.dart';
import '../models/enemy.dart';
import '../models/player_stats.dart';
import '../story/gear.dart';

/// ノートの迷宮：毎回ちがう地図を進む、くり返し遊べるモード（ローグライク）。
///
/// - 地図は階ごとに2〜4つの部屋が並び、つながった部屋だけに進める
/// - 部屋は「戦闘・強敵・休憩・宝箱・出来事・お店・ボス」
/// - 勝つたびにカードを選んでデッキを育て、強敵・宝箱で「お守り」（ずっと効く効果）を集める
/// - HP は部屋をまたいで持ちこす。HP が0になると、その回の挑戦はおしまい
/// - 最後のボスを倒すとクリア。クリアすると、次の「深さ」（敵が強くなる）に挑める
///
/// 問題は、えらんだ教科で「クリアしたエリア」の問題から出る（習った範囲で戦う）。
/// 乱数は、地図・報酬・出来事の結果にだけ使う。課金や有料の報酬には一切使わない。

/// 部屋の種類
enum LabyrinthRoom {
  battle('戦闘', '魔物と戦う。勝つとカードとインク'),
  elite('強敵', '手ごわい魔物。勝つとお守りがもらえる'),
  rest('休憩', 'HP を回復するか、カードを1枚手ばなす'),
  treasure('宝箱', 'お守りが1つ入っている'),
  event('出来事', '何かが起きる。えらび方しだい'),
  shop('お店', 'インクでカード・お守りを買う'),
  boss('ボス', '迷宮の主。倒せばクリア');

  const LabyrinthRoom(this.label, this.description);
  final String label;
  final String description;

  bool get isFight => this == battle || this == elite || this == boss;
}

/// 地図の1部屋
class LabyrinthNode {
  const LabyrinthNode({
    required this.floor,
    required this.lane,
    required this.room,
    required this.next,
  });

  /// 階（0始まり。最後の階がボス）
  final int floor;

  /// 横の位置（0〜[LabyrinthMap.lanes]-1）
  final int lane;
  final LabyrinthRoom room;

  /// つながっている次の階の部屋（横の位置）
  final List<int> next;

  String get key => '$floor:$lane';
}

/// 迷宮の地図（種から毎回同じものを作れる）
class LabyrinthMap {
  LabyrinthMap._(this.floors);

  /// 横の位置の数
  static const lanes = 5;

  /// ボスの前の階の数
  static const normalFloors = 12;

  /// 階ごとの部屋（横の位置 → 部屋）。最後の階はボス1部屋
  final List<Map<int, LabyrinthNode>> floors;

  int get bossFloor => floors.length - 1;

  LabyrinthNode? node(int floor, int lane) =>
      floor < 0 || floor >= floors.length ? null : floors[floor][lane];

  /// 種 [seed] から地図を作る
  factory LabyrinthMap.generate(int seed) {
    final rng = LabyrinthRng(seed ^ 0x5bd1e995);
    const n = normalFloors;
    // 4本の道を下から上へ引く（となりの位置へは移れる）
    final edges = List.generate(n, (_) => <int, Set<int>>{});
    final used = List.generate(n, (_) => <int>{});
    final starts = <int>{};
    for (var p = 0; p < 4; p++) {
      var lane = p == 0 ? rng.next(lanes) : rng.next(lanes);
      // はじめの2本は、ちがう位置から出す（えらべるように）
      if (p == 1) {
        while (starts.contains(lane)) {
          lane = rng.next(lanes);
        }
      }
      starts.add(lane);
      for (var f = 0; f < n; f++) {
        used[f].add(lane);
        if (f == n - 1) break;
        final step = rng.next(3) - 1;
        final to = (lane + step).clamp(0, lanes - 1);
        edges[f].putIfAbsent(lane, () => {}).add(to);
        lane = to;
      }
    }
    // 部屋の種類を決める
    final rooms = List.generate(n, (_) => <int, LabyrinthRoom>{});
    for (var f = 0; f < n; f++) {
      for (final lane in used[f]) {
        rooms[f][lane] = _roomFor(f, rng);
      }
    }
    // 同じ道すじで、休憩・お店・強敵が続かないようにする
    for (var f = 1; f < n; f++) {
      for (final lane in used[f]) {
        final r = rooms[f][lane]!;
        if (r != LabyrinthRoom.rest &&
            r != LabyrinthRoom.shop &&
            r != LabyrinthRoom.elite) {
          continue;
        }
        final fromSame = [
          for (final e in edges[f - 1].entries)
            if (e.value.contains(lane)) rooms[f - 1][e.key],
        ];
        if (fromSame.contains(r)) rooms[f][lane] = LabyrinthRoom.battle;
      }
    }
    final floors = <Map<int, LabyrinthNode>>[
      for (var f = 0; f < n; f++)
        {
          for (final lane in used[f].toList()..sort())
            lane: LabyrinthNode(
              floor: f,
              lane: lane,
              room: rooms[f][lane]!,
              // 最後の階からは、みなボスへ
              next: f == n - 1 ? const [0] : (edges[f][lane]!.toList()..sort()),
            ),
        },
      {
        0: const LabyrinthNode(
          floor: n,
          lane: 0,
          room: LabyrinthRoom.boss,
          next: [],
        ),
      },
    ];
    return LabyrinthMap._(floors);
  }

  static LabyrinthRoom _roomFor(int floor, LabyrinthRng rng) {
    // 決まった階：はじめは戦闘、まん中は宝箱、ボスの前は休憩
    if (floor == 0) return LabyrinthRoom.battle;
    if (floor == normalFloors ~/ 2) return LabyrinthRoom.treasure;
    if (floor == normalFloors - 1) return LabyrinthRoom.rest;
    final roll = rng.next(100);
    if (floor >= 4 && roll < 14) return LabyrinthRoom.elite;
    if (roll < 36) return LabyrinthRoom.event;
    if (floor >= 3 && roll < 46) return LabyrinthRoom.rest;
    if (floor >= 2 && roll < 55) return LabyrinthRoom.shop;
    return LabyrinthRoom.battle;
  }
}

/// 保存できる乱数（状態が整数1つなので、途中でやめても同じ続きになる）
class LabyrinthRng {
  LabyrinthRng(int seed) : state = (seed == 0 ? 0x2545F491 : seed) & _mask;

  static const _mask = 0x7fffffff;
  int state;

  /// 0〜[max]-1
  int next(int max) {
    // xorshift（31ビット）
    var x = state;
    x ^= (x << 13) & _mask;
    x ^= x >> 17;
    x ^= (x << 5) & _mask;
    state = x & _mask;
    if (state == 0) state = 0x2545F491;
    return state % max;
  }

  double nextDouble() => next(1 << 30) / (1 << 30);

  T pick<T>(List<T> list) => list[next(list.length)];
}

/// お守り（ずっと効く効果）
enum CharmEffect {
  attackRate,
  damageTaken,
  seconds,
  weakness,
  chain,
  maxHp,
  healAfterBattle,
  inkGain,
  handSize,
  moreCardChoices,
  lastStand,
  attack,
  defense,
  restHeal,
  shopDiscount,
  bossDamageTaken,
  startGuard,
  eliteInk,
}

class CharmDef {
  const CharmDef({
    required this.id,
    required this.name,
    required this.description,
    required this.effect,
    this.value = 0,
    this.minus,
    this.minusValue = 0,
    this.rare = false,
  });

  final String id;
  final String name;
  final String description;
  final CharmEffect effect;
  final double value;

  /// 代わりに悪くなるもの（強いお守りの代償）
  final CharmEffect? minus;
  final double minusValue;
  final bool rare;

  static const all = <CharmDef>[
    CharmDef(
      id: 'whetstone',
      name: '砥石のしおり',
      description: '与えるダメージ +15%',
      effect: CharmEffect.attackRate,
      value: 0.15,
    ),
    CharmDef(
      id: 'thick_cover',
      name: '厚い表紙',
      description: '受けるダメージ -15%',
      effect: CharmEffect.damageTaken,
      value: 0.15,
    ),
    CharmDef(
      id: 'hourglass',
      name: '小さな砂時計',
      description: '答える時間 +3秒',
      effect: CharmEffect.seconds,
      value: 3,
    ),
    CharmDef(
      id: 'magnifier',
      name: '虫めがね',
      description: '弱点をついたときのダメージがさらに +30%',
      effect: CharmEffect.weakness,
      value: 0.3,
    ),
    CharmDef(
      id: 'metronome',
      name: 'メトロノーム',
      description: '3連続正解から、ダメージがさらに +20%',
      effect: CharmEffect.chain,
      value: 0.2,
    ),
    CharmDef(
      id: 'apple',
      name: '赤いりんご',
      description: '最大HP +12（すぐ回復もする）',
      effect: CharmEffect.maxHp,
      value: 12,
    ),
    CharmDef(
      id: 'bandage',
      name: 'ばんそうこう',
      description: '戦いに勝つたびに、HP を最大の8%回復',
      effect: CharmEffect.healAfterBattle,
      value: 0.08,
    ),
    CharmDef(
      id: 'piggy',
      name: 'ブタの貯金箱',
      description: 'もらえるインク +40%',
      effect: CharmEffect.inkGain,
      value: 0.4,
    ),
    CharmDef(
      id: 'pocket',
      name: '予備のポケット',
      description: '手札が1枚ふえる',
      effect: CharmEffect.handSize,
      value: 1,
      rare: true,
    ),
    CharmDef(
      id: 'four_leaf',
      name: '四つ葉のクローバー',
      description: 'カードをえらぶとき、4枚から選べる',
      effect: CharmEffect.moreCardChoices,
      value: 1,
    ),
    CharmDef(
      id: 'cat_charm',
      name: 'ねこのお守り',
      description: '1戦に1回、やられる攻撃を HP1 で耐える',
      effect: CharmEffect.lastStand,
      value: 1,
      rare: true,
    ),
    CharmDef(
      id: 'fountain_pen',
      name: '金の万年筆',
      description: '攻撃 +3',
      effect: CharmEffect.attack,
      value: 3,
    ),
    CharmDef(
      id: 'pencil_board',
      name: '下じきの盾',
      description: '防御 +4',
      effect: CharmEffect.defense,
      value: 4,
    ),
    CharmDef(
      id: 'warm_tea',
      name: '温かいお茶',
      description: '休憩で回復する量が 30% → 50% になる',
      effect: CharmEffect.restHeal,
      value: 0.2,
    ),
    CharmDef(
      id: 'old_map',
      name: '古い地図',
      description: 'お店の値段 -25%',
      effect: CharmEffect.shopDiscount,
      value: 0.25,
    ),
    CharmDef(
      id: 'royal_seal',
      name: '王の印',
      description: 'ボスから受けるダメージ -30%',
      effect: CharmEffect.bossDamageTaken,
      value: 0.3,
    ),
    CharmDef(
      id: 'eraser_shield',
      name: '消しゴムの盾',
      description: '戦いのはじめに、手札に「守りの辞書」が1枚くる',
      effect: CharmEffect.startGuard,
      value: 1,
    ),
    CharmDef(
      id: 'hunter_badge',
      name: '狩人のバッジ',
      description: '強敵に勝つと、インクが2倍',
      effect: CharmEffect.eliteInk,
      value: 1,
    ),
    CharmDef(
      id: 'glass_pen',
      name: 'ガラスのペン',
      description: '与えるダメージ +40%。ただし受けるダメージ +25%',
      effect: CharmEffect.attackRate,
      value: 0.4,
      minus: CharmEffect.damageTaken,
      minusValue: -0.25,
      rare: true,
    ),
    CharmDef(
      id: 'headband',
      name: '集中ハチマキ',
      description: '答える時間 +5秒。ただし最大HP -10',
      effect: CharmEffect.seconds,
      value: 5,
      minus: CharmEffect.maxHp,
      minusValue: -10,
    ),
  ];

  static CharmDef? byId(String id) => all.where((c) => c.id == id).firstOrNull;
}

/// お店の品物
class ShopItem {
  const ShopItem({required this.kind, required this.id, required this.price});

  /// card / charm / remove / heal
  final String kind;
  final String id;
  final int price;

  Map<String, Object> toJson() => {'k': kind, 'i': id, 'p': price};
  static ShopItem fromJson(Map j) => ShopItem(
      kind: '${j['k']}', id: '${j['i']}', price: (j['p'] as num).toInt());
}

/// 勝ったあとにもらえるもの（えらぶまで残しておく）
class LabyrinthReward {
  const LabyrinthReward({
    this.ink = 0,
    this.cards = const [],
    this.charms = const [],
  });

  final int ink;

  /// えらべるカード（1枚えらぶ。えらばなくてもよい）
  final List<String> cards;

  /// えらべるお守り（1つえらぶ）
  final List<String> charms;

  bool get isEmpty => ink == 0 && cards.isEmpty && charms.isEmpty;

  LabyrinthReward copyWith({
    int? ink,
    List<String>? cards,
    List<String>? charms,
  }) =>
      LabyrinthReward(
        ink: ink ?? this.ink,
        cards: cards ?? this.cards,
        charms: charms ?? this.charms,
      );

  Map<String, Object> toJson() =>
      {'ink': ink, 'cards': cards, 'charms': charms};
  static LabyrinthReward fromJson(Map j) => LabyrinthReward(
        ink: (j['ink'] as num?)?.toInt() ?? 0,
        cards: [for (final c in (j['cards'] as List? ?? const [])) '$c'],
        charms: [for (final c in (j['charms'] as List? ?? const [])) '$c'],
      );
}

/// 出来事のえらび方
class EventChoice {
  const EventChoice(this.label, this.outcome);
  final String label;

  /// 結果（[LabyrinthRun.chooseEvent] で使う）
  final String outcome;
}

/// 出来事
class LabyrinthEvent {
  const LabyrinthEvent({
    required this.id,
    required this.title,
    required this.text,
    required this.choices,
  });

  final String id;
  final String title;
  final String text;
  final List<EventChoice> choices;

  static const all = <LabyrinthEvent>[
    LabyrinthEvent(
      id: 'library',
      title: '忘れられた図書室',
      text: 'ほこりをかぶった本棚がある。読みかけの本が1冊、開いたままだ。',
      choices: [
        EventChoice('じっくり読む（カードを1枚もらう）', 'card1'),
        EventChoice('ひと休みする（HP を15%回復）', 'heal15'),
      ],
    ),
    LabyrinthEvent(
      id: 'fountain',
      title: 'インクの泉',
      text: '青く光る泉がわいている。底にはインクのしずくが沈んでいる。',
      choices: [
        EventChoice('泉の水を飲む（HP を25%回復）', 'heal25'),
        EventChoice('しずくを拾う（インク +45。HP -6）', 'ink45hurt6'),
      ],
    ),
    LabyrinthEvent(
      id: 'lost_eraser',
      title: '迷子の消しゴム',
      text: '小さな消しゴムが、魔物に追われて震えている。',
      choices: [
        EventChoice('かばって戦う（HP -10。お守りを1つもらう）', 'hurt10charm'),
        EventChoice('そっと通りすぎる', 'none'),
      ],
    ),
    LabyrinthEvent(
      id: 'dice',
      title: '賭けのサイコロ',
      text: '「ふってみな。いい目なら大もうけだ」と、ふしぎな声がする。',
      choices: [
        EventChoice('ふる（半分の確率でインク +70、はずれると HP -12）', 'gamble'),
        EventChoice('ことわる', 'none'),
      ],
    ),
    LabyrinthEvent(
      id: 'pencil_case',
      title: '落ちていた筆箱',
      text: '中には、使いこまれたカードが何枚か入っている。',
      choices: [
        EventChoice('2枚もらう', 'card2'),
        EventChoice('デッキの「強打の構文」を1枚、置いていく（HP +10）', 'removeHeal'),
      ],
    ),
    LabyrinthEvent(
      id: 'swamp',
      title: '墨の沼',
      text: '黒い沼が道をふさいでいる。回り道もあるが、遠い。',
      choices: [
        EventChoice('つっきる（HP -8）', 'hurt8'),
        EventChoice('回り道をする（インク -30）', 'inkMinus30'),
      ],
    ),
    LabyrinthEvent(
      id: 'merchant',
      title: '旅の文房具屋',
      text: '「とっておきの品があるよ。安くしておくから」',
      choices: [
        EventChoice('お守りを買う（インク -60）', 'buyCharm60'),
        EventChoice('見るだけにする', 'none'),
      ],
    ),
    LabyrinthEvent(
      id: 'quiz_master',
      title: '小テストの番人',
      text: '「わたしに勝てたら、いいものをやろう」と、赤ペンの魔物が立ちはだかる。',
      choices: [
        EventChoice('受けて立つ（強敵と戦う。勝てばお守り）', 'fightElite'),
        EventChoice('今日はやめておく', 'none'),
      ],
    ),
    LabyrinthEvent(
      id: 'mirror',
      title: '写し鏡',
      text: '鏡にうつったカードが、本物のように光っている。',
      choices: [
        EventChoice('デッキのカードを1枚、写す（同じカードがふえる）', 'duplicate'),
        EventChoice('鏡をのぞきこむ（最大HP +5）', 'maxHp5'),
      ],
    ),
    LabyrinthEvent(
      id: 'break_time',
      title: '休み時間のチャイム',
      text: 'どこからかチャイムが聞こえる。少しだけ休めそうだ。',
      choices: [
        EventChoice('お茶を飲む（HP を20%回復）', 'heal20'),
        EventChoice('予習をする（カードを1枚もらう。HP -5）', 'card1hurt5'),
      ],
    ),
  ];

  static LabyrinthEvent? byId(String id) =>
      all.where((e) => e.id == id).firstOrNull;
}

/// 挑戦のようす
enum RunStatus { active, won, lost, abandoned }

/// 迷宮の1回の挑戦（途中でやめても、保存しておけば続きから遊べる）
class LabyrinthRun {
  LabyrinthRun._({
    required this.seed,
    required this.depth,
    required this.subjects,
    required this.baseMaxHp,
    required this.rng,
    required this.hp,
    required this.ink,
    required this.deck,
    required this.charms,
    required this.path,
    this.status = RunStatus.active,
    this.reward,
    this.shop,
    this.eventId,
    this.restDone = false,
    this.won = 0,
    this.correct = 0,
    this.answered = 0,
    this.bonusMaxHp = 0,
  }) : map = LabyrinthMap.generate(seed);

  /// 新しく始める。[depth] は深さ（1〜[maxDepth]。深いほど敵が強い）
  factory LabyrinthRun.start({
    required int seed,
    required int depth,
    required List<String> subjects,
    required int playerMaxHp,
  }) =>
      LabyrinthRun._(
        seed: seed,
        depth: depth.clamp(1, maxDepth),
        subjects: subjects,
        baseMaxHp: playerMaxHp,
        rng: LabyrinthRng(seed * 31 + depth),
        hp: playerMaxHp,
        ink: 40,
        deck: [...CardDef.starterDeck],
        charms: const [],
        path: const [],
      );

  /// 深さの上限
  static const maxDepth = 10;

  final int seed;
  final int depth;
  final List<String> subjects;
  final LabyrinthMap map;
  final LabyrinthRng rng;

  /// 冒険Lv から決まる最大HP（お守りでふえる分は [bonusMaxHp]）
  final int baseMaxHp;
  int bonusMaxHp;
  int hp;
  int ink;
  List<String> deck;
  List<String> charms;

  /// 通った部屋（'階:位置'）
  List<String> path;
  RunStatus status;

  /// まだ受け取っていない報酬
  LabyrinthReward? reward;

  /// いる部屋がお店なら、その品物（買ったものは消える）
  List<ShopItem>? shop;

  /// いる部屋が出来事なら、その出来事（えらぶと null）
  String? eventId;

  /// いる部屋が休憩なら、もう休んだか
  bool restDone;

  /// 勝った戦いの数・答えた問題の数
  int won;
  int correct;
  int answered;

  int get maxHp => math.max(1, baseMaxHp + bonusMaxHp);

  /// いる部屋（まだどこにも入っていなければ null）
  LabyrinthNode? get current {
    if (path.isEmpty) return null;
    final p = path.last.split(':');
    return map.node(int.parse(p[0]), int.parse(p[1]));
  }

  /// いまの部屋でやることが残っているか（報酬・お店・出来事は、進む前に済ませる）
  bool get busy => reward != null || eventId != null;

  /// 次に進める部屋
  List<LabyrinthNode> get reachable {
    if (status != RunStatus.active || busy) return const [];
    final c = current;
    if (c == null) return map.floors[0].values.toList();
    if (c.room.isFight && !_cleared(c)) return const [];
    return [
      for (final lane in c.next)
        if (map.node(c.floor + 1, lane) case final n?) n,
    ];
  }

  /// 戦いの部屋で、もう勝ったか（勝つと報酬ができ、[won] がふえる）
  final Set<String> _wonRooms = {};
  bool _cleared(LabyrinthNode n) => _wonRooms.contains(n.key);

  // ---------- お守り ----------

  double _sum(CharmEffect e) {
    var v = 0.0;
    for (final id in charms) {
      final c = CharmDef.byId(id);
      if (c == null) continue;
      if (c.effect == e) v += c.value;
      if (c.minus == e) v += c.minusValue;
    }
    return v;
  }

  bool has(CharmEffect e) => _sum(e) > 0;

  /// 戦いの補正（お守りから）
  BattleBonus bonusFor(LabyrinthRoom room) => BattleBonus(
        attack: _sum(CharmEffect.attack).round(),
        defense: _sum(CharmEffect.defense).round(),
        attackRate: 1 + _sum(CharmEffect.attackRate),
        damageTakenRate: math.max(
          0.3,
          (1 - _sum(CharmEffect.damageTaken)) *
              (room == LabyrinthRoom.boss
                  ? 1 - _sum(CharmEffect.bossDamageTaken)
                  : 1),
        ),
        weaknessBonus: _sum(CharmEffect.weakness),
        chainBonus: _sum(CharmEffect.chain),
        extraSeconds: _sum(CharmEffect.seconds).round(),
      );

  /// 手札の枚数
  int get handSize => 3 + _sum(CharmEffect.handSize).round();

  /// 1戦に1回、HP1 で耐える
  bool get lastStand => has(CharmEffect.lastStand);

  /// 戦いに持っていくデッキ（消しゴムの盾があれば、守りの辞書を先頭に）
  List<String> get battleDeck => [
        if (has(CharmEffect.startGuard)) 'guard',
        ...deck,
      ];

  /// 消しゴムの盾：はじめの手札に必ず入るカード
  String? get openingCard => has(CharmEffect.startGuard) ? 'guard' : null;

  void _addCharm(String id) {
    if (charms.contains(id)) return;
    charms = [...charms, id];
    final c = CharmDef.byId(id);
    if (c == null) return;
    // 最大HP がふえる・へるお守り
    final dHp = (c.effect == CharmEffect.maxHp ? c.value : 0) +
        (c.minus == CharmEffect.maxHp ? c.minusValue : 0);
    if (dHp != 0) {
      bonusMaxHp += dHp.round();
      hp = (hp + math.max(0, dHp.round())).clamp(1, maxHp).toInt();
    }
  }

  // ---------- 敵 ----------

  /// 部屋の敵の強さを決める。[base] は見た目・能力・名前のもとにする敵、
  /// [player] は冒険Lv の能力値
  EnemyDef enemyFor(LabyrinthNode node, EnemyDef base, PlayerStats player) {
    final f = node.floor;
    final d = depth - 1;
    // 倒すのに必要な、ふつうの正解の数
    final hits = switch (node.room) {
          LabyrinthRoom.elite => 7.0 + f * 0.35,
          LabyrinthRoom.boss => 16.0,
          _ => 3.5 + f * 0.3,
        } *
        (1 + d * 0.1);
    // まちがえたときに受けるダメージ（最大HP に対する割合）
    final bite = switch (node.room) {
          LabyrinthRoom.elite => 0.17,
          LabyrinthRoom.boss => 0.18,
          _ => 0.11 + f * 0.004,
        } *
        (1 + d * 0.07);
    final ability = node.room == LabyrinthRoom.boss
        ? EnemyAbility.normal
        : base.effectiveAbility == EnemyAbility.rare ||
                base.effectiveAbility == EnemyAbility.swarm
            ? EnemyAbility.normal
            : base.ability;
    return EnemyDef(
      id: 'labyrinth_${node.key}_${base.id}',
      name: switch (node.room) {
        LabyrinthRoom.elite => '強敵・${base.name}',
        LabyrinthRoom.boss => '迷宮の主・${base.name}',
        _ => base.name,
      },
      maxHp: math.max(1, (player.attack * hits).round()),
      attack: math.max(
        1,
        (player.maxHp * bite + player.defense / 2).round(),
      ),
      description: base.description,
      look: base.look,
      color: base.color,
      weakness: base.weakness,
      armorCategory: base.armorCategory,
      armor: node.room == LabyrinthRoom.battle ? 0 : base.armor,
      introLine: base.introLine,
      defeatLine: base.defeatLine,
      ability: ability,
    );
  }

  // ---------- 進む ----------

  /// 部屋に入る。入れない部屋なら false
  bool enter(LabyrinthNode node) {
    if (!reachable.any((n) => n.key == node.key)) return false;
    path = [...path, node.key];
    shop = null;
    restDone = false;
    switch (node.room) {
      case LabyrinthRoom.treasure:
        reward = LabyrinthReward(charms: _charmChoices(1));
      case LabyrinthRoom.event:
        eventId = rng.pick(LabyrinthEvent.all).id;
      case LabyrinthRoom.shop:
        shop = _makeShop();
      default:
        break;
    }
    return true;
  }

  /// 戦いが終わった。[remainingHp] は戦いのあとの HP
  void finishBattle({
    required bool victory,
    required int remainingHp,
    required int correctCount,
    required int answeredCount,
  }) {
    final node = current;
    if (node == null || !node.room.isFight) return;
    correct += correctCount;
    answered += answeredCount;
    if (!victory || remainingHp <= 0) {
      hp = 0;
      status = RunStatus.lost;
      reward = null;
      return;
    }
    hp = remainingHp.clamp(1, maxHp).toInt();
    won++;
    _wonRooms.add(node.key);
    final heal = (maxHp * _sum(CharmEffect.healAfterBattle)).round();
    if (heal > 0) hp = math.min(maxHp, hp + heal);
    if (node.room == LabyrinthRoom.boss) {
      status = RunStatus.won;
      reward = null;
      return;
    }
    final elite = node.room == LabyrinthRoom.elite;
    var gain = elite ? 30 + rng.next(15) : 14 + rng.next(10) + node.floor;
    if (elite && has(CharmEffect.eliteInk)) gain *= 2;
    reward = LabyrinthReward(
      ink: _inkWithBonus(gain),
      cards: _cardChoices(),
      charms: elite ? _charmChoices(3) : const [],
    );
  }

  /// 出来事で戦うとき（強敵として戦う）
  bool get eventFight => _eventFight;
  bool _eventFight = false;

  int _inkWithBonus(int v) => (v * (1 + _sum(CharmEffect.inkGain))).round();

  List<String> _cardChoices() {
    final n = 3 + _sum(CharmEffect.moreCardChoices).round();
    final out = <String>[];
    var guard = 0;
    while (out.length < n && guard++ < 50) {
      final rare = rng.next(100) < 22;
      final pool = [
        for (final c in CardDef.all)
          if ((c.rarity == CardRarity.rare) == rare) c.id,
      ];
      final id = rng.pick(pool);
      if (!out.contains(id)) out.add(id);
    }
    return out;
  }

  List<String> _charmChoices(int n) {
    final pool = [
      for (final c in CharmDef.all)
        if (!charms.contains(c.id)) c,
    ];
    final out = <String>[];
    var guard = 0;
    while (out.length < n && pool.isNotEmpty && guard++ < 50) {
      final c = rng.pick(pool);
      // めずらしいお守りは出にくい
      if (c.rare && rng.next(100) >= 45) continue;
      pool.remove(c);
      out.add(c.id);
    }
    return out;
  }

  /// 報酬を受け取る（[card]・[charm] は null ならえらばない）
  void claimReward({String? card, String? charm}) {
    final r = reward;
    if (r == null) return;
    ink += r.ink;
    if (card != null && r.cards.contains(card)) deck = [...deck, card];
    if (charm != null && r.charms.contains(charm)) _addCharm(charm);
    reward = null;
  }

  // ---------- 休憩 ----------

  /// 休憩で回復する割合
  double get restRate => 0.3 + _sum(CharmEffect.restHeal);

  /// 休む（HP を回復）
  void rest() {
    if (current?.room != LabyrinthRoom.rest || restDone) return;
    hp = math.min(maxHp, hp + (maxHp * restRate).round());
    restDone = true;
  }

  /// 休憩のかわりにカードを1枚手ばなす
  void restRemove(String card) {
    if (current?.room != LabyrinthRoom.rest || restDone) return;
    if (_removeOne(card)) restDone = true;
  }

  bool _removeOne(String card) {
    final i = deck.indexOf(card);
    if (i < 0 || deck.length <= 3) return false;
    deck = [...deck]..removeAt(i);
    return true;
  }

  // ---------- お店 ----------

  double get _discount => 1 - _sum(CharmEffect.shopDiscount);

  int _price(int base) => math.max(1, (base * _discount).round());

  List<ShopItem> _makeShop() {
    final cards = <String>[];
    while (cards.length < 3) {
      final c = _cardChoices().first;
      if (!cards.contains(c)) cards.add(c);
    }
    return [
      for (final c in cards)
        ShopItem(
          kind: 'card',
          id: c,
          price: _price(
            CardDef.byId(c).rarity == CardRarity.rare ? 55 : 35,
          ),
        ),
      for (final c in _charmChoices(2))
        ShopItem(
          kind: 'charm',
          id: c,
          price: _price(CharmDef.byId(c)!.rare ? 140 : 95),
        ),
      ShopItem(kind: 'remove', id: '', price: _price(50)),
      ShopItem(kind: 'heal', id: '', price: _price(40)),
    ];
  }

  /// 買う。[removeCard] は「カードを手ばなす」を買うときに手ばなすカード
  bool buy(ShopItem item, {String? removeCard}) {
    final s = shop;
    if (s == null || !s.contains(item) || ink < item.price) return false;
    switch (item.kind) {
      case 'card':
        deck = [...deck, item.id];
      case 'charm':
        _addCharm(item.id);
      case 'remove':
        if (removeCard == null || !_removeOne(removeCard)) return false;
      case 'heal':
        hp = math.min(maxHp, hp + (maxHp * 0.3).round());
    }
    ink -= item.price;
    shop = [...s]..remove(item);
    return true;
  }

  // ---------- 出来事 ----------

  LabyrinthEvent? get event =>
      eventId == null ? null : LabyrinthEvent.byId(eventId!);

  /// 出来事のえらび方を決める。戦いになるときは true（強敵として戦う）
  bool chooseEvent(int index) {
    final e = event;
    if (e == null || index < 0 || index >= e.choices.length) return false;
    final outcome = e.choices[index].outcome;
    eventId = null;
    void heal(double r) => hp = math.min(maxHp, hp + (maxHp * r).round());
    void hurt(int v) => hp = math.max(1, hp - v);
    switch (outcome) {
      case 'card1':
        deck = [...deck, _cardChoices().first];
      case 'card2':
        final c = _cardChoices();
        deck = [...deck, c[0], c[1]];
      case 'card1hurt5':
        deck = [...deck, _cardChoices().first];
        hurt(5);
      case 'heal15':
        heal(0.15);
      case 'heal20':
        heal(0.2);
      case 'heal25':
        heal(0.25);
      case 'ink45hurt6':
        ink += _inkWithBonus(45);
        hurt(6);
      case 'hurt10charm':
        hurt(10);
        final c = _charmChoices(1);
        if (c.isNotEmpty) _addCharm(c.first);
      case 'gamble':
        if (rng.next(2) == 0) {
          ink += _inkWithBonus(70);
        } else {
          hurt(12);
        }
      case 'removeHeal':
        if (_removeOne('power')) heal(0);
        hp = math.min(maxHp, hp + 10);
      case 'hurt8':
        hurt(8);
      case 'inkMinus30':
        if (ink >= 30) {
          ink -= 30;
        } else {
          hurt(8);
        }
      case 'buyCharm60':
        if (ink >= 60) {
          final c = _charmChoices(1);
          if (c.isNotEmpty) {
            ink -= 60;
            _addCharm(c.first);
          }
        }
      case 'duplicate':
        if (deck.isNotEmpty) deck = [...deck, rng.pick(deck)];
      case 'maxHp5':
        bonusMaxHp += 5;
        hp = math.min(maxHp, hp + 5);
      case 'fightElite':
        _eventFight = true;
        return true;
      default:
        break;
    }
    return false;
  }

  /// 出来事の戦いが終わった
  void finishEventFight({
    required bool victory,
    required int remainingHp,
    required int correctCount,
    required int answeredCount,
  }) {
    if (!_eventFight) return;
    _eventFight = false;
    correct += correctCount;
    answered += answeredCount;
    if (!victory || remainingHp <= 0) {
      hp = 0;
      status = RunStatus.lost;
      return;
    }
    hp = remainingHp.clamp(1, maxHp).toInt();
    won++;
    reward = LabyrinthReward(
      ink: _inkWithBonus(25),
      charms: _charmChoices(1),
    );
  }

  /// 出来事の戦いの相手の部屋（強敵として強さを決める）
  LabyrinthNode get eventFightNode {
    final c = current!;
    return LabyrinthNode(
      floor: c.floor,
      lane: c.lane,
      room: LabyrinthRoom.elite,
      next: c.next,
    );
  }

  /// あきらめる
  void abandon() {
    if (status == RunStatus.active) status = RunStatus.abandoned;
  }

  // ---------- 結果 ----------

  /// 進んだ階の数
  int get floorsCleared {
    final c = current;
    if (c == null) return 0;
    if (status == RunStatus.won) return map.floors.length;
    return c.room.isFight && !_cleared(c) ? c.floor : c.floor + 1;
  }

  /// 冒険の経験値（終わったときにもらえる）
  int get expReward {
    final base = floorsCleared * 12 + won * 6;
    final clear = status == RunStatus.won ? 120 : 0;
    return ((base + clear) * (1 + (depth - 1) * 0.15)).round();
  }

  // ---------- 保存 ----------

  Map<String, Object?> toJson() => {
        'v': 1,
        'seed': seed,
        'depth': depth,
        'subjects': subjects,
        'baseMaxHp': baseMaxHp,
        'bonusMaxHp': bonusMaxHp,
        'rng': rng.state,
        'hp': hp,
        'ink': ink,
        'deck': deck,
        'charms': charms,
        'path': path,
        'wonRooms': _wonRooms.toList(),
        'status': status.name,
        'reward': reward?.toJson(),
        'shop': shop == null ? null : [for (final s in shop!) s.toJson()],
        'event': eventId,
        'restDone': restDone,
        'eventFight': _eventFight,
        'won': won,
        'correct': correct,
        'answered': answered,
      };

  static LabyrinthRun? fromJson(Map<String, Object?> j) {
    try {
      final run = LabyrinthRun._(
        seed: (j['seed'] as num).toInt(),
        depth: (j['depth'] as num).toInt(),
        subjects: [for (final s in j['subjects'] as List) '$s'],
        baseMaxHp: (j['baseMaxHp'] as num).toInt(),
        bonusMaxHp: (j['bonusMaxHp'] as num?)?.toInt() ?? 0,
        rng: LabyrinthRng((j['rng'] as num).toInt()),
        hp: (j['hp'] as num).toInt(),
        ink: (j['ink'] as num).toInt(),
        deck: [for (final s in j['deck'] as List) '$s'],
        charms: [for (final s in j['charms'] as List) '$s'],
        path: [for (final s in j['path'] as List) '$s'],
        status:
            RunStatus.values.where((s) => s.name == j['status']).firstOrNull ??
                RunStatus.active,
        reward: j['reward'] is Map
            ? LabyrinthReward.fromJson(j['reward'] as Map)
            : null,
        shop: j['shop'] is List
            ? [for (final s in j['shop'] as List) ShopItem.fromJson(s as Map)]
            : null,
        eventId: j['event'] as String?,
        restDone: j['restDone'] == true,
        won: (j['won'] as num?)?.toInt() ?? 0,
        correct: (j['correct'] as num?)?.toInt() ?? 0,
        answered: (j['answered'] as num?)?.toInt() ?? 0,
      );
      run._wonRooms.addAll([
        for (final s in (j['wonRooms'] as List? ?? const [])) '$s',
      ]);
      run._eventFight = j['eventFight'] == true;
      return run;
    } catch (_) {
      return null;
    }
  }
}
