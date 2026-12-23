import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/services.dart';
import '../app/theme.dart';
import '../audio/music_director.dart';
import '../audio/music_scope.dart';
import '../battle/battle_screen.dart';
import '../world/world_map_screen.dart' show openWorldField;
import '../field/move_stick.dart';
import 'overworld_game.dart';
import 'tsukumo_ui.dart';

/// ツヅリ大陸を歩く画面（スティック・十字キー・タップで自由に歩く）
class OverworldScreen extends StatefulWidget {
  const OverworldScreen({super.key});

  /// 立っている場所（保存用）
  static const posKey = 'overworld_pos_v1';

  /// 行ったことのある場所
  static const seenKey = 'overworld_seen_v1';

  /// 最後に休んだ宿の場所（負けたらここから）
  static const innKey = 'overworld_inn_v1';

  /// 場所ごとに道の魔物に勝った数（頼みごと用）
  static const winsKey = 'overworld_wins_v1';

  /// はじめの案内を見た
  static const introKey = 'overworld_intro_v1';

  /// テスト用：最後に作ったゲーム
  @visibleForTesting
  static OverworldGame? debugLastGame;

  /// 拾った落とし物（場所:列:行）
  static const itemsKey = 'overworld_items_v1';

  @override
  State<OverworldScreen> createState() => _OverworldScreenState();
}

class _OverworldScreenState extends State<OverworldScreen> {
  late RpgServices _services;
  late String _areaId;
  late (int, int) _start;
  OverworldGame? _game;
  final _focus = FocusNode();

  /// 話していること（順に出す）
  final List<String> _lines = [];

  /// 場所に入ったときの名前の帯
  bool _banner = true;
  Timer? _bannerTimer;
  bool _ready = false;

  OverworldArea get _area => Overworld.area(_areaId);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _services = RpgServices.of(context);
    final prefs = _services.personalBooks.prefs;
    try {
      final j = jsonDecode(prefs.getString(OverworldScreen.posKey) ?? '');
      final a = Overworld.areaOrNull('${j['a']}');
      if (a == null) throw const FormatException();
      _areaId = a.id;
      final m = Overworld.mapOf(a.id);
      final x = (j['x'] as num).toInt(), y = (j['y'] as num).toInt();
      _start = m.walkable(x, y) ? (x, y) : m.center;
    } catch (_) {
      _areaId = Overworld.startId;
      _start = Overworld.mapOf(_areaId).center;
    }
    _enter();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _arrivalTimer?.cancel();
    _savePos();
    _focus.dispose();
    super.dispose();
  }

  Set<String> get _seen => {
    ...(_services.personalBooks.prefs.getStringList(OverworldScreen.seenKey) ??
        const []),
  };

  void _savePos() {
    final g = _game;
    if (g == null || !g.isLoaded) return;
    final (x, y) = g.player.cell;
    final m = Overworld.mapOf(_areaId);
    final (sx, sy) = m.walkable(x, y) ? (x, y) : _start;
    _services.personalBooks.prefs.setString(
      OverworldScreen.posKey,
      jsonEncode({'a': _areaId, 'x': sx, 'y': sy}),
    );
  }

  /// いまの場所の地図とゲームを作る
  void _enter() {
    final prefs = _services.personalBooks.prefs;
    final seen = _seen..add(_areaId);
    prefs.setStringList(OverworldScreen.seenKey, seen.toList());
    final data = Overworld.mapOf(_areaId);
    _game = OverworldScreen.debugLastGame = OverworldGame(
      data: data,
      kinds: _kindsFor(_area),
      start: _start,
      onExit: _onExit,
      onEncounter: _onEncounter,
      onThing: _onThing,
      party: _partyLooks(_progressCache),
      takenItems: {
        for (final k
            in prefs.getStringList(OverworldScreen.itemsKey) ??
                const <String>[])
          if (k.split(':') case [final a, final x, final y] when a == _areaId)
            (int.tryParse(x) ?? -1, int.tryParse(y) ?? -1),
      },
      onItem: _onItem,
      allowExit: (e) =>
          Journey.canEnter(_progressCache, Overworld.area(e.target)),
      onBlockedExit: (e) {
        final next = Overworld.area(e.target);
        final need = Journey.requiredBadges(next);
        _say([
          'この先は「${next.name}」。強い魔物がいるので、町の人に止められた。',
          'バッジが$need個あれば通れる。（いま${Journey.badgeCount(_progressCache)}個）',
        ]);
      },
      lockedExits: {
        for (final e in data.exits)
          if (!Journey.canEnter(_progressCache, Overworld.area(e.target)))
            e.side: Journey.requiredBadges(Overworld.area(e.target)),
      },
      questNpc: switch (Journey.questOf(_areaId)) {
        final q?
            when !Journey.questDone(_progressCache, q) &&
                data.npcs.isNotEmpty =>
          (data.npcs.first.col, data.npcs.first.row),
        _ => null,
      },
      masterColor: Journey.masterOf(_areaId)?.color,
      doorOpen: switch (CaveDef.byId(_areaId)) {
        final c? => _progressCache.fieldFlags.contains(c.doorFlag),
        null => false,
      },
      bossDefeated: switch (CaveDef.byId(_areaId)) {
        final c? => _progressCache.fieldFlags.contains(c.bossFlag),
        null => false,
      },
      bossLook: switch (CaveDef.byId(_areaId)) {
        final c? => (look: c.bossLook, color: c.bossColor),
        null => null,
      },
      onDoorOpened: _doorOpened,
    );
    _banner = true;
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _banner = false);
    });
    prefs.setString(
      OverworldScreen.posKey,
      jsonEncode({'a': _areaId, 'x': _start.$1, 'y': _start.$2}),
    );
  }

  /// この場所に出る魔物（その教科のエリアの敵。問題は、クリアしたエリアから出す）
  List<WildKind> _kindsFor(OverworldArea area) {
    final worldId = area.worldId;
    if (worldId == null || area.kind.isTown) return const [];
    final world = RpgCatalog.world(worldId);
    final progress = _progressNow;
    final stages = [
      for (final s in world.stages)
        if (!s.isBoss) s,
    ];
    if (stages.isEmpty) return const [];
    // 見た目：目安のレベルに近いエリアの敵
    final near = [
      for (final s in stages)
        if ((s.recommendedLevel - area.level).abs() <= 5) s,
    ];
    final looks = (near.length >= 3 ? near : stages.take(6).toList());
    // 問題：クリアしたエリア（なければ最初の2つのエリア）
    final cleared = [
      for (final s in stages)
        if (progress.clearedStageIds.contains(s.id)) s,
    ];
    final sources = cleared.isNotEmpty
        ? cleared
        : stages.where((s) => s.order <= 2).toList();
    final rnd = Random(area.id.hashCode);
    final picked = <WildKind>[];
    final seenLooks = <String>{};
    for (final s in [...looks]..shuffle(rnd)) {
      if (!seenLooks.add(s.enemy.look)) continue;
      picked.add(
        WildKind(enemy: s.enemy, source: sources[rnd.nextInt(sources.length)]),
      );
      if (picked.length >= 4) break;
    }
    return picked;
  }

  RpgProgress _progressCache = RpgProgress.initial;

  static List<FollowerLook> _partyLooks(RpgProgress p) => [
    for (final t in TsukumoBox.party(p))
      (look: t.look, color: t.color, form: t.form),
  ];

  /// つくもの画面を開き、もどったら連れている仲間を入れかえる
  Future<void> _openTsukumo() async {
    _game?.frozen = true;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const TsukumoScreen()));
    if (!mounted) return;
    _progressCache = await _services.repository.load();
    _game?.setParty(_partyLooks(_progressCache));
    _game?.resume();
    _focus.requestFocus();
  }

  /// 落とし物を拾った：冒険の経験値と、連れているつくもの経験値
  Future<void> _onItem((int, int) cell) async {
    final prefs = _services.personalBooks.prefs;
    final taken = prefs.getStringList(OverworldScreen.itemsKey) ?? <String>[];
    await prefs.setStringList(OverworldScreen.itemsKey, [
      ...taken,
      '$_areaId:${cell.$1}:${cell.$2}',
    ]);
    _services.music.se('se_correct');
    var p = await _services.repository.load();
    final exp = _area.level * 10;
    p = Progression.addExp(p, exp).progress;
    final (grown, growth) = TsukumoBox.gainExp(p, exp);
    p = grown;
    await _services.repository.save(p);
    _progressCache = p;
    if (!mounted) return;
    _game?.setParty(_partyLooks(p));
    _say([
      'きらきら光る「ことばの欠片」を拾った！',
      growth.isEmpty ? '冒険の経験値 +$exp' : '冒険の経験値 +$exp　つくもも経験値 +$exp',
    ]);
    if (growth.any((g) => g.leveledUp)) {
      await showGrowthDialog(context, growth);
    }
  }

  /// 勝ったあと：連れている仲間が育ち、倒した魔物が仲間になりたがることがある
  Future<void> _afterWin(WildMonster m, BattleSummary s) async {
    final wins = _wins();
    wins[_areaId] = (wins[_areaId] ?? 0) + 1;
    await _services.personalBooks.prefs.setString(
      OverworldScreen.winsKey,
      jsonEncode(wins),
    );
    var p = await _services.repository.load();
    final (grown, growth) = TsukumoBox.gainExp(
      p,
      TsukumoBox.expFor(_area.level, s),
    );
    p = grown;
    if (growth.isNotEmpty) await _services.repository.save(p);
    if (!mounted) return;
    await showGrowthDialog(context, growth);
    if (!mounted) return;
    if (Random().nextDouble() < TsukumoBox.befriendChance(s)) {
      final full = TsukumoBox.isFull(p);
      final yes = await showBefriendDialog(context, m.kind.enemy, full: full);
      if (yes && !full) {
        p = TsukumoBox.add(p, m.kind.enemy, level: max(1, _area.level - 2));
        await _services.repository.save(p);
        if (mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: Text(
                TsukumoBox.party(p).any((t) => t.id == p.tsukumo.keys.last)
                    ? '${m.kind.enemy.name}が仲間になった！ いっしょに歩いてくれる。'
                    : '${m.kind.enemy.name}が仲間になった！（つくもの画面で連れていける）',
              ),
            ),
          );
        }
      }
    }
    _progressCache = p;
    _game?.setParty(_partyLooks(p));
  }

  RpgProgress get _progressNow => _progressCache;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final p = await _services.repository.load();
      if (!mounted) return;
      _progressCache = p;
      // 進み具合を読んだので、魔物を作りなおす
      setState(() {
        final g = _game;
        if (g != null && g.isLoaded) {
          final (x, y) = g.player.cell;
          if (Overworld.mapOf(_areaId).walkable(x, y)) _start = (x, y);
        }
        _enter();
        _banner = true;
      });
      _arrival();
    });
  }

  /// 場所に着いたときの出来事（はじめの案内・ライバル）
  Timer? _arrivalTimer;

  void _arrival([int tries = 0]) {
    _arrivalTimer?.cancel();
    _arrivalTimer = Timer(const Duration(milliseconds: 900), () async {
      if (!mounted || _lines.isNotEmpty) return;
      // 地図の準備ができるまで待つ
      if (!(_game?.isLoaded ?? false)) {
        if (tries < 10) _arrival(tries + 1);
        return;
      }
      final prefs = _services.personalBooks.prefs;
      if (_areaId == Overworld.startId &&
          !(prefs.getBool(OverworldScreen.introKey) ?? false)) {
        await prefs.setBool(OverworldScreen.introKey, true);
        _game?.showVisitor(0xFF3F7A6A);
        _sayThen([
          'ようこそ、ツヅリ大陸へ。わたしは旅の案内人、シオリ。',
          'この大陸には7つの町があって、それぞれに「町の主」がいるの。',
          '主に勝つとバッジがもらえる。バッジが多いほど、強い魔物のいる遠くの場所へ行けるわ。',
          '道の魔物に勝つと、仲間の「つくも」になってくれることもある。',
          'まずは南の「ことばの小道」を通って、「ことばの町」の主に会いに行ってみて！',
        ], () => _game?.hideVisitor());
        return;
      }
      final rival = Journey.rivalAt(_progressCache, _areaId);
      if (rival != null) _meetRival(rival);
    });
  }

  /// 話し終わったら [then] をする
  VoidCallback? _afterLines;

  void _sayThen(List<String> lines, VoidCallback then) {
    _say(lines);
    _afterLines = then;
  }

  /// 町の主・ライバルとのバトル（問題はその国の、クリアしたエリアから）
  Future<BattleSummary?> _fight({
    required String worldId,
    required EnemyDef enemy,
    required int level,
    double hpRate = 1,
  }) async {
    final world = RpgCatalog.world(worldId);
    final progress = await _services.repository.load();
    if (!mounted) return null;
    final stages = world.stages.where((s) => s.order > 0).toList();
    if (stages.isEmpty) return null;
    final cleared = [
      for (final s in stages)
        if (progress.clearedStageIds.contains(s.id)) s,
    ];
    final sources = cleared.isNotEmpty
        ? cleared
        : stages.where((s) => s.order <= 2).toList();
    final src = sources[Random().nextInt(sources.length)];
    final base = PlayerStats.forLevel(level);
    final stage = _wildStage(
      Overworld.area(_areaId),
      WildKind(
        enemy: enemy.copyWith(
          maxHp: max(1, (base.attack * (3.2 + level / 25) * hpRate).round()),
          attack: max(1, (base.maxHp * 0.12 + base.defense / 2).round()),
        ),
        source: src,
      ),
      keepEnemy: true,
      worldId: worldId,
      level: level,
    );
    final pool = await _services.loadStagePool(stage);
    if (!mounted || pool == null || pool.questions.isEmpty) return null;
    BattleSummary? summary;
    _game?.frozen = true;
    _services.music.se('se_boss_appear');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BattleScreen(
          world: world,
          stage: stage,
          questions: pool.questions,
          progress: progress,
          mode: BattleMode.wild,
          relativePower: true,
          onFinished: (s) => summary = s,
        ),
      ),
    );
    return summary;
  }

  bool _playable(String worldId) =>
      _services.unlock.availabilityOf(
        _progressCache,
        RpgCatalog.world(worldId),
      ) ==
      WorldAvailability.playable;

  Future<void> _meetRival(RivalMeeting r) async {
    _game?.showVisitor(0xFF2E5AAC);
    _sayThen(['？？？「おーい！」', ...r.lines], () async {
      final worldId = _area.worldId != null && _playable(_area.worldId!)
          ? _area.worldId!
          : 'english';
      final s = await _fight(
        worldId: worldId,
        enemy: EnemyDef(
          id: 'rival_${r.id}',
          name: 'カイのつくも',
          maxHp: 1,
          attack: 1,
          look: r.look,
          color: r.color,
          introLine: 'いけっ、おれのつくも！',
          defeatLine: 'うそだろ…！',
        ),
        level: _area.level + 1,
        hpRate: 1.3,
      );
      if (!mounted) return;
      _game?.hideVisitor();
      if (s?.won ?? false) {
        var p = await _services.repository.load();
        p = Journey.beatRival(p, r);
        p = Progression.addExp(p, _area.level * 20).progress;
        await _services.repository.save(p);
        _progressCache = p;
        if (mounted) _say(['カイ「${r.after}」', '冒険の経験値 +${_area.level * 20}']);
      } else {
        _game?.resume();
        if (mounted) _say(['カイ「へへっ、おれの勝ち！ また勝負しような！」']);
      }
    });
  }

  Future<void> _doorOpened() async {
    final cave = CaveDef.byId(_areaId);
    if (cave == null) return;
    var p = await _services.repository.load();
    p = p.copyWith(fieldFlags: {...p.fieldFlags, cave.doorFlag});
    await _services.repository.save(p);
    _progressCache = p;
    _services.music.se('se_thud');
    if (mounted) _say(['ゴゴゴゴ…', '岩がスイッチを押して、奥の扉が開いた！']);
  }

  /// 洞くつのボス
  Future<void> _talkBoss() async {
    final cave = CaveDef.byId(_areaId);
    if (cave == null) return;
    _sayThen(cave.bossLines, () async {
      final worldId =
          cave.parent.worldId != null && _playable(cave.parent.worldId!)
          ? cave.parent.worldId!
          : 'english';
      final s = await _fight(
        worldId: worldId,
        enemy: EnemyDef(
          id: 'boss_${cave.id}',
          name: cave.bossName,
          maxHp: 1,
          attack: 1,
          look: cave.bossLook,
          color: cave.bossColor,
          introLine: '…ためしてやろう。',
          defeatLine: 'み、みごと…。',
        ),
        level: cave.level,
        hpRate: 2.2,
      );
      if (!mounted) return;
      if (s?.won ?? false) {
        var p = await _services.repository.load();
        p = p.copyWith(fieldFlags: {...p.fieldFlags, cave.bossFlag});
        final exp = cave.level * 30;
        p = Progression.addExp(p, exp).progress;
        final (grown, growth) = TsukumoBox.gainExp(p, exp);
        p = grown;
        await _services.repository.save(p);
        _progressCache = p;
        if (!mounted) return;
        _game?.defeatBoss();
        _services.music.jingle('levelup');
        _say([
          cave.bossDefeat,
          '「${cave.name}」を制覇した！',
          '冒険の経験値 +$exp${growth.isEmpty ? '' : '　つくもの経験値 +$exp'}',
        ]);
        if (growth.any((g) => g.leveledUp)) {
          await showGrowthDialog(context, growth);
        }
      } else {
        _game?.resume();
        _say(['ボスの力に押しもどされた…。', '力をつけて、また来よう。']);
      }
    });
  }

  /// 町の主に話しかけた
  Future<void> _talkMaster() async {
    final m = Journey.masterOf(_areaId);
    if (m == null) return;
    final worldId = _area.worldId!;
    if (Journey.hasBadge(_progressCache, m.townId)) {
      _say(['${m.name}「${m.badge}を持つ者よ。ほかの町の主にも挑んでみなさい。」']);
      return;
    }
    if (!_playable(worldId)) {
      final world = RpgCatalog.world(worldId);
      _say([
        '${m.name}「わたしと戦うには、「${world.name}」の問題を解けるようにしておいで。」',
        '（ホームから「${world.name}」を開く：購入・コード）',
      ]);
      return;
    }
    _sayThen([for (final l in m.greeting) '${m.name}「$l」'], () async {
      final s = await _fight(
        worldId: worldId,
        enemy: EnemyDef(
          id: 'master_${m.townId}',
          name: '${m.name}のつくも',
          maxHp: 1,
          attack: 1,
          look: m.look,
          color: m.color,
          introLine: 'さあ、来なさい！',
          defeatLine: 'みごとだ…！',
        ),
        level: _area.level + 4,
        hpRate: 1.8,
      );
      if (!mounted) return;
      if (s?.won ?? false) {
        var p = await _services.repository.load();
        p = Journey.awardBadge(p, m.townId);
        final exp = _area.level * 25;
        p = Progression.addExp(p, exp).progress;
        await _services.repository.save(p);
        _progressCache = p;
        if (!mounted) return;
        _services.music.jingle('levelup');
        _sayThen(
          [
            '${m.name}「${m.defeat}」',
            '「${m.badge}」を手に入れた！（バッジ ${Journey.badgeCount(p)}/${Journey.masters.length}）',
            '冒険の経験値 +$exp',
          ],
          () {
            // 出口の札（必要なバッジ）を新しくする
            setState(() {
              _start = _game?.player.cell ?? _start;
              _enter();
            });
          },
        );
      } else {
        _game?.resume();
        _say(['${m.name}「まだまだだね。力をつけて、また来なさい。」']);
      }
    });
  }

  /// 頼みごとのある住人に話しかけた
  Future<void> _talkQuest(TownQuest q) async {
    final prefs = _services.personalBooks.prefs;
    final wins = _wins();
    final items =
        (prefs.getStringList(OverworldScreen.itemsKey) ?? const []).length;
    final now = Journey.questProgress(
      _progressCache,
      q,
      wins: wins,
      items: items,
    );
    if (now < q.count) {
      final unit = switch (q.kind) {
        TownQuestKind.defeat => '体',
        TownQuestKind.items => '個',
        TownQuestKind.tsukumo => 'Lv',
      };
      _say([
        q.ask,
        q.kind == TownQuestKind.tsukumo
            ? '（いま連れている中でいちばん高いのは Lv$now）'
            : '（いま $now / ${q.count}$unit）',
      ]);
      return;
    }
    var p = await _services.repository.load();
    p = Journey.finishQuest(p, q);
    p = Progression.addExp(p, q.rewardExp).progress;
    final (grown, growth) = TsukumoBox.gainExp(p, q.rewardExp ~/ 2);
    p = grown;
    await _services.repository.save(p);
    _progressCache = p;
    if (!mounted) return;
    _services.music.jingle('levelup');
    _sayThen(
      [
        'ありがとう！ 本当に助かったよ！',
        'お礼に、冒険の経験値 +${q.rewardExp}${growth.isEmpty ? '' : '　つくもの経験値 +${q.rewardExp ~/ 2}'}',
      ],
      () {
        setState(() {
          _start = _game?.player.cell ?? _start;
          _enter();
        });
      },
    );
    if (growth.any((g) => g.leveledUp)) {
      await showGrowthDialog(context, growth);
    }
  }

  Map<String, int> _wins() {
    try {
      final m = jsonDecode(
        _services.personalBooks.prefs.getString(OverworldScreen.winsKey) ??
            '{}',
      ) as Map<String, dynamic>;
      return {for (final e in m.entries) e.key: (e.value as num).toInt()};
    } catch (_) {
      return {};
    }
  }

  /// 次にやること（画面の上に出す）
  String _goal() {
    final p = _progressCache;
    final n = Journey.badgeCount(p);
    final total = Journey.masters.length;
    if (!p.fieldFlags.contains(Journey.rivals.first.flag) && n == 0) {
      return '南の「ことばの小道」へ行ってみよう';
    }
    for (final m in Journey.masters) {
      if (Journey.hasBadge(p, m.townId)) continue;
      if (!Journey.canEnter(p, m.town)) continue;
      if (!_playable(m.town.worldId!)) continue;
      return '「${m.town.name}」の主に挑もう（バッジ $n/$total）';
    }
    if (n >= total) return 'すべてのバッジを集めた！ 大陸の英雄だ';
    return '道の魔物と戦って力をつけよう（バッジ $n/$total）';
  }

  void _onExit(OverworldExit exit) {
    final next = Overworld.area(exit.target);
    final data = Overworld.mapOf(next.id);
    final fromCave = CaveDef.byId(_areaId) != null;
    final mouth = data.find('C');
    setState(() {
      _areaId = next.id;
      _start = fromCave && mouth != null
          ? (mouth.$1, mouth.$2 + 1)
          : data.entryFrom(exit.side.opposite);
      _enter();
    });
    _arrival();
  }

  Future<void> _onEncounter(WildMonster m) async {
    final g = _game!;
    final area = _area;
    final world = RpgCatalog.world(area.worldId!);
    final progress = await _services.repository.load();
    _progressCache = progress;
    if (!mounted) return;
    if (_services.unlock.availabilityOf(progress, world) !=
        WorldAvailability.playable) {
      g.retreat(m);
      g.resume();
      _say([
        'この魔物は「${world.name}」の問題で戦う魔物だ。',
        '戦うには、ホームから「${world.name}」を開いてね（購入・コード）。',
      ]);
      return;
    }
    final stage = _wildStage(area, m.kind);
    final pool = await _services.loadStagePool(stage);
    if (!mounted) return;
    if (pool == null || pool.questions.isEmpty) {
      g.retreat(m);
      g.resume();
      return;
    }
    BattleSummary? summary;
    _services.music.se('se_boss_appear');
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BattleScreen(
          world: world,
          stage: stage,
          questions: pool.questions,
          progress: progress,
          mode: BattleMode.wild,
          relativePower: true,
          onFinished: (s) => summary = s,
        ),
      ),
    );
    if (!mounted) return;
    _progressCache = await _services.repository.load();
    if (summary case final s? when s.won) {
      g.defeat(m);
      await _afterWin(m, s);
      if (!mounted) return;
    } else {
      g.retreat(m);
    }
    g.resume();
    _focus.requestFocus();
  }

  /// 道の魔物のバトル（強さは場所の目安のレベルで決まる。エリアのクリアにはならない）
  StageDef _wildStage(
    OverworldArea area,
    WildKind k, {
    bool keepEnemy = false,
    String? worldId,
    int? level,
  }) {
    final base = PlayerStats.forLevel(area.level);
    final s = k.source;
    final enemy = keepEnemy
        ? k.enemy
        : k.enemy.copyWith(
            maxHp: max(1, (base.attack * (3.2 + area.level / 25)).round()),
            attack: max(1, (base.maxHp * 0.12 + base.defense / 2).round()),
          );
    return StageDef(
      id: 'wild_${area.id}',
      worldId: worldId ?? area.worldId!,
      order: s.order,
      name: area.name,
      enemy: enemy,
      questionSetIds: s.questionSetIds,
      expReward: 0,
      timeLimitSeconds: s.timeLimitSeconds,
      readingTimeLimitSeconds: s.readingTimeLimitSeconds,
      region: s.region,
      recommendedLevel: level ?? area.level,
      grammarTheme: s.grammarTheme,
      vocabLevel: s.vocabLevel,
      branch: s.branch,
      branchOrder: s.branchOrder,
    );
  }

  Future<void> _onThing(OverworldThing thing, OverworldNpc? npc) async {
    final g = _game!;
    switch (thing) {
      case OverworldThing.npc:
        final q = Journey.questOf(_areaId);
        final data = Overworld.mapOf(_areaId);
        if (q != null &&
            npc != null &&
            data.npcs.isNotEmpty &&
            npc == data.npcs.first &&
            !Journey.questDone(_progressCache, q)) {
          await _talkQuest(q);
          return;
        }
        _say(npc?.lines ?? const ['……']);
      case OverworldThing.master:
        await _talkMaster();
      case OverworldThing.cave:
        final cave = CaveDef.inParent(_areaId);
        if (cave == null) return;
        final m = Overworld.mapOf(cave.id);
        _services.music.se('se_thud');
        setState(() {
          _areaId = cave.id;
          _start = (m.exits.single.middle, m.height - 2);
          _enter();
        });
        _say(['「${cave.name}」に入った。', '奥のほうで、何かが光っている…。']);
      case OverworldThing.boss:
        await _talkBoss();
      case OverworldThing.sign:
        _say(Overworld.mapOf(_areaId).signText.split('\n'));
      case OverworldThing.inn:
        _services.personalBooks.prefs.setString(
          OverworldScreen.innKey,
          _areaId,
        );
        _savePos();
        _services.music.se('se_heal');
        _say(['宿でゆっくり休んだ。', 'ここが次の出発点になった。']);
      case OverworldThing.gate:
        final worldId = _area.worldId;
        if (worldId == null) return;
        g.frozen = true;
        _savePos();
        final progress = await _services.repository.load();
        if (!mounted) return;
        openWorldField(context, RpgCatalog.world(worldId), progress);
        g.resume();
    }
  }

  void _say(List<String> lines) {
    _game?.frozen = true;
    setState(() {
      _lines
        ..clear()
        ..addAll(lines);
    });
  }

  void _nextLine() {
    setState(() {
      if (_lines.isNotEmpty) _lines.removeAt(0);
    });
    if (_lines.isEmpty) {
      final then = _afterLines;
      _afterLines = null;
      _game?.resume();
      _focus.requestFocus();
      then?.call();
    }
  }

  /// 大陸の地図（行ったことのある町へは、ひとっとびで行ける）
  Future<void> _openMap() async {
    final g = _game;
    g?.frozen = true;
    final to = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ContinentSheet(current: _areaId, seen: _seen),
    );
    if (!mounted) return;
    if (to != null && to != _areaId) {
      final data = Overworld.mapOf(to);
      final inn = data.find('I');
      setState(() {
        _areaId = to;
        _start = inn == null ? data.center : _belowOf(data, inn);
        _enter();
      });
    } else {
      g?.resume();
    }
  }

  (int, int) _belowOf(OverworldMapData d, (int, int) c) {
    for (final (dx, dy) in const [(0, 1), (1, 0), (-1, 0), (0, -1)]) {
      if (d.walkable(c.$1 + dx, c.$2 + dy)) return (c.$1 + dx, c.$2 + dy);
    }
    return d.center;
  }

  @override
  Widget build(BuildContext context) {
    final game = _game!;
    final area = _area;
    return MusicScope(
      music: area.worldId == null
          ? 'home'
          : MusicDirector.fieldKey(area.worldId!),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTapUp: (d) => game.tapAt(
                  game.camera.globalToLocal(
                    Vector2(d.localPosition.dx, d.localPosition.dy),
                  ),
                ),
                child: GameWidget(
                  key: ValueKey('ow-${area.id}-${_start.$1}-${_start.$2}'),
                  game: game,
                  focusNode: _focus,
                  autofocus: true,
                ),
              ),
            ),
            // 日の光：上から少しあたたかい光、画面のふちはほんのり暗く
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x1FFFE3A8), Color(0x00FFE3A8)],
                      stops: [0, 0.55],
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        radius: 1.05,
                        colors: [Color(0x00000000), Color(0x40000000)],
                        stops: [0.62, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 上：場所の名前・目安のレベル・地図・もどる
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    _RoundButton(
                      key: const ValueKey('ow-back'),
                      icon: Icons.arrow_back,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          area.kind.isTown
                              ? area.name
                              : '${area.name}　目安Lv${area.level}',
                          key: const ValueKey('ow-area-name'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _RoundButton(
                      key: const ValueKey('ow-tsukumo'),
                      icon: Icons.pets,
                      onTap: _openTsukumo,
                    ),
                    const SizedBox(width: 8),
                    _RoundButton(
                      key: const ValueKey('ow-map'),
                      icon: Icons.map_outlined,
                      onTap: _openMap,
                    ),
                  ],
                ),
              ),
            ),
            // 次にやること
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 58, left: 16, right: 16),
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xB3201C2A),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.flag,
                            size: 15,
                            color: Color(0xFFF2C94C),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              _goal(),
                              key: const ValueKey('ow-goal'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 場所に入ったときの名前の帯
            IgnorePointer(
              child: AnimatedOpacity(
                opacity: _banner ? 1 : 0,
                duration: const Duration(milliseconds: 500),
                child: Align(
                  alignment: const Alignment(0, -0.55),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xE6FFFDF8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: TsuzuriColors.pen, width: 1.5),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          area.name,
                          style: serif(22, color: TsuzuriColors.pen),
                        ),
                        if (area.intro.isNotEmpty)
                          Text(
                            area.intro,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF5A4A3A),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 下：スティックと「しらべる」
            if (_lines.isEmpty)
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MoveStick(
                          key: const ValueKey('ow-stick'),
                          onChanged: (v) => game.stick = v,
                        ),
                        const Spacer(),
                        _RoundButton(
                          key: const ValueKey('ow-action'),
                          icon: Icons.chat_bubble_outline,
                          size: 64,
                          label: 'しらべる',
                          onTap: game.interact,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            // 会話
            if (_lines.isNotEmpty)
              Align(
                alignment: Alignment.bottomCenter,
                child: SafeArea(
                  child: GestureDetector(
                    key: const ValueKey('ow-talk'),
                    onTap: _nextLine,
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFDF8),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: TsuzuriColors.pen, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _lines.first,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.5,
                              color: Color(0xFF2E2A33),
                            ),
                          ),
                          const Align(
                            alignment: Alignment.bottomRight,
                            child: Icon(
                              Icons.arrow_drop_down,
                              color: Color(0xFF2E2A33),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.label,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(icon, color: Colors.white, size: size * 0.5),
          ),
        ),
      ),
      if (label != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            label!,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              shadows: [Shadow(blurRadius: 3)],
            ),
          ),
        ),
    ],
  );
}

/// 画面のスティック（指で動かした向きと強さで歩く）

/// 大陸の地図。行ったことのある場所だけ名前が出る。町へは、ひとっとびで行ける
class _ContinentSheet extends StatelessWidget {
  const _ContinentSheet({required this.current, required this.seen});
  final String current;
  final Set<String> seen;

  @override
  Widget build(BuildContext context) {
    final cols = Overworld.areas.map((a) => a.col).reduce(max) + 1;
    final rows = Overworld.areas.map((a) => a.row).reduce(max) + 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('ツヅリ大陸', style: serif(20)),
            const SizedBox(height: 4),
            Text(
              '行ったことのある町をえらぶと、その町の宿の前へ、ひとっとびで行けます。',
              style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
            ),
            const SizedBox(height: 12),
            AspectRatio(
              aspectRatio: cols / rows,
              child: LayoutBuilder(
                builder: (context, box) {
                  final cw = box.maxWidth / cols, ch = box.maxHeight / rows;
                  return Stack(
                    children: [
                      for (final a in Overworld.areas)
                        Positioned(
                          left: a.col * cw,
                          top: a.row * ch,
                          width: cw,
                          height: ch,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _AreaTile(
                              area: a,
                              seen: seen.contains(a.id),
                              here: a.id == current,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaTile extends StatelessWidget {
  const _AreaTile({required this.area, required this.seen, required this.here});
  final OverworldArea area;
  final bool seen;
  final bool here;

  @override
  Widget build(BuildContext context) {
    final town = area.kind.isTown;
    final color = !seen
        ? const Color(0xFFBDB6A8)
        : town
        ? const Color(0xFFE9C46A)
        : const Color(0xFF9CCB86);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: ValueKey('ow-area-${area.id}'),
        borderRadius: BorderRadius.circular(8),
        onTap: seen && town ? () => Navigator.pop(context, area.id) : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: here ? TsuzuriColors.stamp : TsuzuriColors.pen,
              width: here ? 3 : 1,
            ),
          ),
          padding: const EdgeInsets.all(2),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (here)
                const Icon(
                  Icons.person_pin_circle,
                  size: 16,
                  color: TsuzuriColors.stamp,
                ),
              Text(
                seen ? area.name : '？？？',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (seen && !town)
                Text('Lv${area.level}', style: const TextStyle(fontSize: 9)),
            ],
          ),
        ),
      ),
    );
  }
}
