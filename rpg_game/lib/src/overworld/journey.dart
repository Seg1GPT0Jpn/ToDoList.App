import '../models/rpg_progress.dart';
import 'overworld.dart';
import 'tsukumo.dart';

/// 町の主（勝つとバッジがもらえる）
class TownMaster {
  const TownMaster({
    required this.townId,
    required this.badge,
    required this.name,
    required this.look,
    required this.color,
    required this.greeting,
    required this.defeat,
  });

  final String townId;

  /// バッジの名前
  final String badge;

  /// 主の名前
  final String name;

  /// 主が連れている魔物の姿（バトルの相手）
  final String look;
  final int color;
  final List<String> greeting;
  final String defeat;

  OverworldArea get town => Overworld.area(townId);
}

/// ライバル（旅のとちゅうで3回あらわれる）
class RivalMeeting {
  const RivalMeeting({
    required this.id,
    required this.areaId,
    required this.minBadges,
    required this.look,
    required this.color,
    required this.lines,
    required this.after,
  });

  final String id;

  /// あらわれる場所
  final String areaId;

  /// これだけバッジを持っていると、あらわれる
  final int minBadges;
  final String look;
  final int color;
  final List<String> lines;

  /// 勝ったあとのひとこと
  final String after;

  String get flag => 'rival:$id';
}

/// 町の頼みごとの種類
enum TownQuestKind {
  /// その場所の魔物を何体かたおす
  defeat,

  /// 落とし物を何個か拾う
  items,

  /// レベルの高いつくもを連れてくる
  tsukumo,
}

/// 町の住人の頼みごと
class TownQuest {
  const TownQuest({
    required this.townId,
    required this.kind,
    required this.count,
    required this.ask,
    this.areaId,
  });

  final String townId;
  final TownQuestKind kind;

  /// 何体・何個・何レベル
  final int count;

  /// [TownQuestKind.defeat] で魔物をたおす場所
  final String? areaId;
  final String ask;

  String get flag => 'quest:$townId';

  /// ごほうびの経験値
  int get rewardExp => Overworld.area(townId).level * 30;
}

/// 旅の進み（バッジ・ライバル・頼みごと）。記録は [RpgProgress.fieldFlags] に入れる
abstract final class Journey {
  static const masters = <TownMaster>[
    TownMaster(
      townId: 'english_town',
      badge: 'ことばのバッジ',
      name: 'ことばの主 レキシ',
      look: 'book',
      color: 0xFF2E5AAC,
      greeting: [
        'わたしはこの町の主、レキシ。',
        '英語の力、見せてもらおう。勝てば「ことばのバッジ」をわたそう。',
      ],
      defeat: 'みごとだ。「ことばのバッジ」を受けとりなさい。',
    ),
    TownMaster(
      townId: 'japanese_town',
      badge: '言の葉のバッジ',
      name: '言の葉の主 ツムギ',
      look: 'brush',
      color: 0xFF6A994E,
      greeting: [
        'ようこそ、言の葉の町へ。わたしは主のツムギ。',
        'ことばを読みとく力をためさせてもらうよ。',
      ],
      defeat: 'よい読みだった。「言の葉のバッジ」だよ。',
    ),
    TownMaster(
      townId: 'science_town',
      badge: '理のバッジ',
      name: '理の主 ケイ',
      look: 'protractor',
      color: 0xFF4A90C2,
      greeting: ['理の町の主、ケイだ。', '仮説と実験の力、見せてみろ。'],
      defeat: '筋の通った答えだった。「理のバッジ」だ。',
    ),
    TownMaster(
      townId: 'math_town',
      badge: '数理のバッジ',
      name: '数理の主 カズミ',
      look: 'calculator',
      color: 0xFF8E6BB0,
      greeting: ['数理の町へようこそ。主のカズミです。', '計算と論理、どこまで正確かな？'],
      defeat: '正確でした。「数理のバッジ」をどうぞ。',
    ),
    TownMaster(
      townId: 'info_town',
      badge: '情報のバッジ',
      name: '情報の主 ビット',
      look: 'ufo',
      color: 0xFF3FA7A0,
      greeting: ['情報の町の主、ビット。', '手順を正しく組み立てられるか、ためしてみよう。'],
      defeat: 'すばらしい処理だ。「情報のバッジ」を送ろう。',
    ),
    TownMaster(
      townId: 'music_town',
      badge: '旋律のバッジ',
      name: '旋律の主 カノン',
      look: 'rainbow',
      color: 0xFFE07A9F,
      greeting: ['音楽の町へようこそ。主のカノンよ。', 'あなたの音、聞かせてちょうだい。'],
      defeat: 'きれいな響きだったわ。「旋律のバッジ」よ。',
    ),
    TownMaster(
      townId: 'social_town',
      badge: '時と地のバッジ',
      name: '時と地の主 クロノ',
      look: 'owl',
      color: 0xFF9C7A4E,
      greeting: ['時と地の町の主、クロノじゃ。', '歴史と地理の知恵、くらべてみようぞ。'],
      defeat: 'よく学んでおる。「時と地のバッジ」じゃ。',
    ),
  ];

  static const rivals = <RivalMeeting>[
    RivalMeeting(
      id: 'first',
      areaId: 'south_road',
      minBadges: 0,
      look: 'pencil',
      color: 0xFF4A6FA5,
      lines: [
        'よう！ おまえも冒険に出たのか。おれはカイ。',
        'どっちが先に全部のバッジを集めるか、勝負しようぜ！',
        'まずは、おれのつくもと戦ってみな！',
      ],
      after: 'くっ…やるじゃん。次は負けないからな！',
    ),
    RivalMeeting(
      id: 'second',
      areaId: 'lakeside',
      minBadges: 1,
      look: 'griffin',
      color: 0xFF8A6A3A,
      lines: [
        'お、バッジを手に入れたんだな。おれも1つ取ったぜ。',
        'つくもも進化したんだ。今度はどうかな！',
      ],
      after: 'また負けた…。でも、おまえと戦うと強くなれる気がする！',
    ),
    RivalMeeting(
      id: 'third',
      areaId: 'west_road',
      minBadges: 3,
      look: 'wyvern',
      color: 0xFF5A4AA0,
      lines: [
        'バッジ3つか。ここまで来たな。',
        'この先はもっと手ごわい場所ばかりだ。本気でいくぞ！',
      ],
      after: '完敗だ。…全部のバッジ、おまえなら集められるよ。応援してる！',
    ),
  ];

  static const quests = <TownQuest>[
    TownQuest(
      townId: 'start_town',
      kind: TownQuestKind.defeat,
      count: 3,
      areaId: 'south_road',
      ask: '南の「ことばの小道」で、魔物を3体たおしてきてくれないかい？ 道が歩きやすくなるんだ。',
    ),
    TownQuest(
      townId: 'english_town',
      kind: TownQuestKind.items,
      count: 2,
      ask: '道に落ちている、きらきら光る「ことばの欠片」を2つ集めてほしいの。',
    ),
    TownQuest(
      townId: 'japanese_town',
      kind: TownQuestKind.tsukumo,
      count: 5,
      ask: 'Lv5以上のつくもを連れているところを見せておくれ。育てるのは大事なことさ。',
    ),
    TownQuest(
      townId: 'social_town',
      kind: TownQuestKind.defeat,
      count: 4,
      areaId: 'lakeside',
      ask: '「湖畔の道」の魔物が多くて困っている。4体たおしてくれないか。',
    ),
    TownQuest(
      townId: 'music_town',
      kind: TownQuestKind.items,
      count: 4,
      ask: '光る欠片は、音を鳴らす材料になるの。4つ集めてくれる？',
    ),
    TownQuest(
      townId: 'info_town',
      kind: TownQuestKind.tsukumo,
      count: 10,
      ask: '進化したつくも（Lv10以上）を見てみたい！ 連れてきてよ。',
    ),
    TownQuest(
      townId: 'math_town',
      kind: TownQuestKind.defeat,
      count: 5,
      areaId: 'number_plateau',
      ask: '「数の高原」の魔物を5体たおしてくれ。計算の研究ができないんだ。',
    ),
    TownQuest(
      townId: 'science_town',
      kind: TownQuestKind.tsukumo,
      count: 20,
      ask: 'Lv20以上のつくもを連れた人に、研究を手伝ってほしいんだ。',
    ),
  ];

  static TownMaster? masterOf(String townId) =>
      masters.where((m) => m.townId == townId).firstOrNull;

  static TownQuest? questOf(String townId) =>
      quests.where((q) => q.townId == townId).firstOrNull;

  static String badgeFlag(String townId) => 'badge:$townId';

  static bool hasBadge(RpgProgress p, String townId) =>
      p.fieldFlags.contains(badgeFlag(townId));

  static int badgeCount(RpgProgress p) =>
      masters.where((m) => hasBadge(p, m.townId)).length;

  static RpgProgress awardBadge(RpgProgress p, String townId) =>
      p.copyWith(fieldFlags: {...p.fieldFlags, badgeFlag(townId)});

  /// その場所に入るのに必要なバッジの数（強い魔物のいる場所ほど多い）
  static int requiredBadges(OverworldArea area) => area.level <= 6
      ? 0
      : area.level <= 8
          ? 1
          : area.level <= 10
              ? 2
              : 3;

  static bool canEnter(RpgProgress p, OverworldArea area) =>
      badgeCount(p) >= requiredBadges(area);

  /// その場所で、まだ戦っていないライバル
  static RivalMeeting? rivalAt(RpgProgress p, String areaId) {
    for (final r in rivals) {
      if (p.fieldFlags.contains(r.flag)) continue;
      // 前のライバル戦が終わっていないと、次はあらわれない
      final i = rivals.indexOf(r);
      if (i > 0 && !p.fieldFlags.contains(rivals[i - 1].flag)) return null;
      if (r.areaId == areaId && badgeCount(p) >= r.minBadges) return r;
      return null;
    }
    return null;
  }

  static RpgProgress beatRival(RpgProgress p, RivalMeeting r) =>
      p.copyWith(fieldFlags: {...p.fieldFlags, r.flag});

  static bool questDone(RpgProgress p, TownQuest q) =>
      p.fieldFlags.contains(q.flag);

  /// 頼みごとの進み（今いくつ）。[wins] は場所ごとの勝った数、[items] は拾った数
  static int questProgress(
    RpgProgress p,
    TownQuest q, {
    required Map<String, int> wins,
    required int items,
  }) =>
      switch (q.kind) {
        TownQuestKind.defeat => wins[q.areaId] ?? 0,
        TownQuestKind.items => items,
        TownQuestKind.tsukumo => TsukumoBox.party(p).fold(
            0,
            (best, t) => t.level > best ? t.level : best,
          ),
      };

  static RpgProgress finishQuest(RpgProgress p, TownQuest q) =>
      p.copyWith(fieldFlags: {...p.fieldFlags, q.flag});
}
