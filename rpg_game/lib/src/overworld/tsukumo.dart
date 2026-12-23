import 'dart:math';

import '../battle/battle_engine.dart' show BattleSummary;
import '../models/enemy.dart';
import '../models/rpg_progress.dart';
import '../story/gear.dart' show BattleBonus;

/// つくもの得意なこと（連れていると、バトルで効く）
enum TsukumoRole {
  /// 与えるダメージが上がる
  power('ちから', '与えるダメージ'),

  /// 受けるダメージが減る
  guard('まもり', '受けるダメージ'),

  /// 答える時間がのびる
  time('とけい', '答える時間'),

  /// 連続正解のボーナスが上がる
  chain('れんけい', '連続正解のボーナス'),

  /// 弱点をついたときのダメージが上がる
  insight('みやぶり', '弱点のダメージ');

  const TsukumoRole(this.label, this.target);
  final String label;
  final String target;
}

/// 仲間になった魔物「つくも」1体
class Tsukumo {
  const Tsukumo({
    required this.id,
    required this.look,
    required this.name,
    this.color,
    this.level = 1,
    this.exp = 0,
  });

  /// 一体ずつちがう ID
  final String id;

  /// 姿（魔物の絵の種類）
  final String look;

  /// もとの魔物の名前
  final String name;

  /// 体の色（なければ姿ごとの色）
  final int? color;
  final int level;

  /// 今のレベルでためた経験値
  final int exp;

  static const maxLevel = 50;

  /// 進化するレベル（1回目・2回目）
  static const evolveLevels = [10, 25];

  /// 進化の段階（0：はじめ、1：1回進化、2：2回進化）
  int get form => level >= evolveLevels[1]
      ? 2
      : level >= evolveLevels[0]
          ? 1
          : 0;

  /// 進化した姿の名前
  String get displayName => switch (form) {
        0 => name,
        1 => '真・$name',
        _ => '極・$name',
      };

  /// 得意なこと（姿で決まる）
  TsukumoRole get role {
    final h = look.codeUnits.fold(7, (a, c) => (a * 31 + c) & 0x7fffffff);
    return TsukumoRole.values[h % TsukumoRole.values.length];
  }

  /// 次のレベルまでの経験値
  int get expToNext => 20 + level * 12;

  /// 強さ（0〜1.5）：レベルと進化で上がる
  double get _power => (level / maxLevel) * (1 + form * 0.25);

  /// 効き目の説明
  String get effectText => switch (role) {
        TsukumoRole.power => '与えるダメージ +${(_attackRate * 100).round()}%',
        TsukumoRole.guard => '受けるダメージ -${(_guardRate * 100).round()}%',
        TsukumoRole.time => '答える時間 +$_seconds秒',
        TsukumoRole.chain => '連続正解のボーナス +${(_chain * 100).round()}%',
        TsukumoRole.insight => '弱点のダメージ +${(_insight * 100).round()}%',
      };

  double get _attackRate => 0.04 + 0.12 * _power;
  double get _guardRate => 0.04 + 0.12 * _power;
  int get _seconds => 1 + (2 * _power).round();
  double get _chain => 0.05 + 0.15 * _power;
  double get _insight => 0.1 + 0.3 * _power;

  /// 経験値を足す（レベルが上がれば上げる）
  Tsukumo gainExp(int amount) {
    var l = level;
    int e = exp + max(0, amount);
    while (l < maxLevel && e >= 20 + l * 12) {
      e -= 20 + l * 12;
      l++;
    }
    if (l >= maxLevel) e = 0;
    return Tsukumo(
      id: id,
      look: look,
      name: name,
      color: color,
      level: l,
      exp: e,
    );
  }

  /// 保存用の文字列（姿|名前|色|レベル|経験値）
  String encode() =>
      [look, name, color?.toString() ?? '', level, exp].join('|');

  static Tsukumo? decode(String id, String raw) {
    final p = raw.split('|');
    if (p.length < 5) return null;
    return Tsukumo(
      id: id,
      look: p[0],
      name: p[1],
      color: int.tryParse(p[2]),
      level: (int.tryParse(p[3]) ?? 1).clamp(1, maxLevel),
      exp: max(0, int.tryParse(p[4]) ?? 0),
    );
  }

  /// 全体の進み（同期で、進んでいる方を残すのに使う）
  int get totalExp {
    var t = exp;
    for (var l = 1; l < level; l++) {
      t += 20 + l * 12;
    }
    return t;
  }
}

/// レベルが上がった・進化したなどの出来事
class TsukumoGrowth {
  const TsukumoGrowth(this.before, this.after);
  final Tsukumo before;
  final Tsukumo after;
  bool get leveledUp => after.level > before.level;
  bool get evolved => after.form > before.form;
}

/// つくもの仲間集め（なかまの箱と、連れていく3体）
abstract final class TsukumoBox {
  /// 箱に入れられる数
  static const capacity = 30;

  /// 連れていける数
  static const partySize = 3;

  static List<Tsukumo> all(RpgProgress p) {
    final out = <Tsukumo>[];
    for (final e in p.tsukumo.entries) {
      final t = Tsukumo.decode(e.key, e.value);
      if (t != null) out.add(t);
    }
    out.sort((a, b) => a.id.compareTo(b.id));
    return out;
  }

  /// 連れている仲間（順番どおり）
  static List<Tsukumo> party(RpgProgress p) {
    final out = <Tsukumo>[];
    for (final id in p.tsukumoParty) {
      final raw = p.tsukumo[id];
      if (raw == null) continue;
      final t = Tsukumo.decode(id, raw);
      if (t != null) out.add(t);
      if (out.length >= partySize) break;
    }
    return out;
  }

  static bool isFull(RpgProgress p) => p.tsukumo.length >= capacity;

  /// 勝ったあと、仲間になりたがる確率（全問正解・連続正解で上がる）
  static double befriendChance(BattleSummary s) {
    if (!s.won) return 0;
    var c = 0.35;
    if (s.answeredCount > 0 && s.correctCount == s.answeredCount) c += 0.2;
    if (s.maxCombo >= 3) c += 0.1;
    return min(c, 0.8);
  }

  /// 新しい仲間を加える（連れているのが3体未満なら、連れていく）
  static RpgProgress add(RpgProgress p, EnemyDef enemy, {int level = 1}) {
    if (isFull(p)) return p;
    var n = p.tsukumo.length + 1;
    var id = 'tk$n';
    while (p.tsukumo.containsKey(id)) {
      id = 'tk${++n}';
    }
    final t = Tsukumo(
      id: id,
      look: enemy.look,
      name: enemy.name,
      color: enemy.color,
      level: level.clamp(1, Tsukumo.maxLevel),
    );
    return p.copyWith(
      tsukumo: {...p.tsukumo, id: t.encode()},
      tsukumoParty: p.tsukumoParty.length < partySize
          ? [...p.tsukumoParty, id]
          : p.tsukumoParty,
    );
  }

  /// 連れていく・はずす
  static RpgProgress toggleParty(RpgProgress p, String id) {
    if (!p.tsukumo.containsKey(id)) return p;
    final party = [...p.tsukumoParty.where(p.tsukumo.containsKey)];
    if (party.contains(id)) {
      party.remove(id);
    } else {
      if (party.length >= partySize) return p;
      party.add(id);
    }
    return p.copyWith(tsukumoParty: party);
  }

  /// わかれる（箱から出す）
  static RpgProgress release(RpgProgress p, String id) => p.copyWith(
        tsukumo: {...p.tsukumo}..remove(id),
        tsukumoParty: [...p.tsukumoParty]..remove(id),
      );

  /// 勝ったときに連れている仲間がもらう経験値
  static int expFor(int areaLevel, BattleSummary s) =>
      max(4, areaLevel * 6 + s.correctCount * 3);

  /// 連れている仲間に経験値を配る
  static (RpgProgress, List<TsukumoGrowth>) gainExp(RpgProgress p, int amount) {
    final map = {...p.tsukumo};
    final growth = <TsukumoGrowth>[];
    for (final t in party(p)) {
      final after = t.gainExp(amount);
      map[t.id] = after.encode();
      growth.add(TsukumoGrowth(t, after));
    }
    return (p.copyWith(tsukumo: map), growth);
  }

  /// 連れている仲間の効き目をまとめて、装備の効き目に足す
  static BattleBonus bonus(RpgProgress p,
      [BattleBonus base = BattleBonus.none]) {
    var attackRate = base.attackRate;
    var taken = base.damageTakenRate;
    var seconds = base.extraSeconds;
    var chain = base.chainBonus;
    var weak = base.weaknessBonus;
    for (final t in party(p)) {
      switch (t.role) {
        case TsukumoRole.power:
          attackRate *= 1 + t._attackRate;
        case TsukumoRole.guard:
          taken *= 1 - t._guardRate;
        case TsukumoRole.time:
          seconds += t._seconds;
        case TsukumoRole.chain:
          chain += t._chain;
        case TsukumoRole.insight:
          weak += t._insight;
      }
    }
    return BattleBonus(
      attack: base.attack,
      defense: base.defense,
      attackRate: attackRate,
      damageTakenRate: taken,
      weaknessBonus: weak,
      chainBonus: chain,
      extraSeconds: seconds,
    );
  }

  /// 2つの端末の記録を合わせる（同じ仲間は、育っている方を残す）
  static Map<String, String> merge(
      Map<String, String> a, Map<String, String> b) {
    final out = {...a};
    for (final e in b.entries) {
      final mine = out[e.key];
      if (mine == null) {
        out[e.key] = e.value;
        continue;
      }
      final x = Tsukumo.decode(e.key, mine), y = Tsukumo.decode(e.key, e.value);
      if (x == null || (y != null && y.totalExp > x.totalExp)) {
        out[e.key] = e.value;
      }
    }
    return out;
  }
}
