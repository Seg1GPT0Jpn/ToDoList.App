import 'dart:convert';
import 'dart:math';

import 'fsrs.dart';
import 'meaning_text.dart';
import 'similar_choices.dart';
import 'vocab_book.dart';

/// 単語の「力」。1つの単語でも、意味は分かるのに書けない…を分けて記録する。
enum VocabSkill {
  meaning('意味', '英→日', 0.3),
  recall('想起', '日→英', 0.25),
  spelling('スペル', '書く', 0.2),
  listening('発音', '聞く', 0.1),
  context('例文', '文脈', 0.15);

  const VocabSkill(this.label, this.sub, this.weight);
  final String label;
  final String sub;

  /// 総合の熟練度に占める重み
  final double weight;

  /// 暗記カード（日本語の用語）での呼び名
  String labelOf(bool terms) => terms && this == spelling ? '書き' : label;
  String subOf(bool terms) => !terms
      ? sub
      : switch (this) {
          meaning => '用語→説明',
          recall => '説明→用語',
          spelling => '用語を書く',
          _ => sub,
        };

  /// その単語帳で練習する力（暗記カードには発音・例文がない）
  static List<VocabSkill> of(VocabBook book) => [
        for (final k in values)
          if (!book.isTerms || (k != listening && k != context)) k,
      ];
}

/// 間違えた理由
enum MistakeReason {
  meaning('意味を忘れた', VocabSkill.meaning),
  spelling('スペルを忘れた', VocabSkill.spelling),
  confused('似た単語と混同した', VocabSkill.meaning),
  pronunciation('発音が分からない', VocabSkill.listening),
  context('文中だと分からない', VocabSkill.context);

  const MistakeReason(this.label, this.skill);
  final String label;

  /// この理由のとき、重点的に練習する力
  final VocabSkill skill;

  String labelOf(bool terms) => !terms
      ? label
      : switch (this) {
          spelling => '書けなかった',
          confused => '似た用語と混同した',
          _ => label,
        };

  /// その単語帳で選べる理由
  static List<MistakeReason> of(VocabBook book, VocabCard card) => [
        for (final r in values)
          if (book.isTerms
              ? (r != pronunciation && r != context)
              : (r != context || card.hasExample))
            r,
      ];
}

/// 単語の状態（ホームの「今日のあなた」の分類）
enum CardStatus {
  unseen('未学習'),
  weak('弱点'),
  shaky('あやふや'),
  stable('安定');

  const CardStatus(this.label);
  final String label;
}

/// 1語ぶんの学習記録
class CardProgress {
  CardProgress();

  /// 力ごとの記憶の状態（FSRS）
  final Map<VocabSkill, MemoryState> skills = {};

  /// 力ごとの（正解数, 回答数）
  final Map<VocabSkill, (int, int)> answers = {};

  /// 間違えた理由の回数
  final Map<MistakeReason, int> mistakes = {};

  /// 混同した単語
  final Set<String> confusedWith = {};

  DateTime? lastMistake;
  DateTime? introduced;

  int get totalMistakes => mistakes.values.fold(0, (a, b) => a + b);

  /// 答えた回数の合計（どちらの記録が新しいかの目安）
  int get totalAnswers => answers.values.fold(0, (a, b) => a + b.$2);

  /// 力ごとの熟練度（0〜100）。今思い出せる確率と、記憶の安定度と、正答率から出す
  int mastery(VocabSkill k, DateTime now) {
    final s = skills[k];
    if (s == null) return 0;
    final r = Fsrs.retrievabilityAt(s, now);
    final maturity = 1 - exp(-s.stability / 10);
    final (ok, all) = answers[k] ?? (0, 0);
    final acc = (ok + 1) / (all + 2);
    return (100 * r * (0.4 + 0.6 * maturity) * (0.7 + 0.3 * acc))
        .round()
        .clamp(0, 100);
  }

  /// その力を「習得した」といえるか。1回正解しただけでは習得にしない
  bool mastered(VocabSkill k) {
    final s = skills[k];
    return s != null && s.streak >= 3 && s.stability >= 7;
  }

  /// 総合の熟練度（例文のない単語は例文を数えない。暗記カードは発音も数えない）
  int overall(DateTime now, {required bool hasExample, bool listening = true}) {
    var sum = 0.0, weight = 0.0;
    for (final k in VocabSkill.values) {
      if (k == VocabSkill.context && !hasExample) continue;
      if (k == VocabSkill.listening && !listening) continue;
      sum += mastery(k, now) * k.weight;
      weight += k.weight;
    }
    return weight == 0 ? 0 : (sum / weight).round();
  }

  CardStatus status(DateTime now) {
    if (skills.isEmpty) return CardStatus.unseen;
    final recentMiss = lastMistake != null &&
        now.difference(lastMistake!) < const Duration(days: 7) &&
        skills.values.any((s) => s.streak < 2);
    final forgetting =
        skills.values.any((s) => Fsrs.retrievabilityAt(s, now) < 0.7);
    if (recentMiss || forgetting) return CardStatus.weak;
    final minR =
        skills.values.map((s) => Fsrs.retrievabilityAt(s, now)).reduce(min);
    if (mastered(VocabSkill.meaning) &&
        mastered(VocabSkill.recall) &&
        minR >= 0.85) {
      return CardStatus.stable;
    }
    return CardStatus.shaky;
  }

  /// 一番多い間違いの理由
  MistakeReason? get topMistake {
    MistakeReason? best;
    for (final e in mistakes.entries) {
      if (best == null || e.value > mistakes[best]!) best = e.key;
    }
    return best;
  }

  Map<String, dynamic> toJson() => {
        'k': {for (final e in skills.entries) e.key.name: e.value.toJson()},
        'a': {
          for (final e in answers.entries) e.key.name: [e.value.$1, e.value.$2],
        },
        if (mistakes.isNotEmpty)
          'm': {for (final e in mistakes.entries) e.key.name: e.value},
        if (confusedWith.isNotEmpty) 'c': confusedWith.toList(),
        if (lastMistake != null) 'lm': lastMistake!.millisecondsSinceEpoch,
        if (introduced != null) 'in': introduced!.millisecondsSinceEpoch,
      };

  factory CardProgress.fromJson(Map<String, dynamic> j) {
    final p = CardProgress();
    for (final e in (j['k'] as Map? ?? {}).entries) {
      final k = _skill(e.key as String);
      if (k != null) {
        p.skills[k] = MemoryState.fromJson(e.value as Map<String, dynamic>);
      }
    }
    for (final e in (j['a'] as Map? ?? {}).entries) {
      final k = _skill(e.key as String);
      final v = e.value as List;
      if (k != null)
        p.answers[k] = ((v[0] as num).toInt(), (v[1] as num).toInt());
    }
    for (final e in (j['m'] as Map? ?? {}).entries) {
      for (final r in MistakeReason.values) {
        if (r.name == e.key) p.mistakes[r] = (e.value as num).toInt();
      }
    }
    p.confusedWith.addAll([for (final c in j['c'] as List? ?? []) c as String]);
    if (j['lm'] != null) {
      p.lastMistake =
          DateTime.fromMillisecondsSinceEpoch((j['lm'] as num).toInt());
    }
    if (j['in'] != null) {
      p.introduced =
          DateTime.fromMillisecondsSinceEpoch((j['in'] as num).toInt());
    }
    return p;
  }

  static VocabSkill? _skill(String name) {
    for (final k in VocabSkill.values) {
      if (k.name == name) return k;
    }
    return null;
  }
}

/// 1日の学習の記録
class DayStat {
  DayStat();
  int seconds = 0;
  int answered = 0;
  int correct = 0;
  int reviews = 0;
  int news = 0;

  /// その日に答えた単語（番号。答えた順）・まちがえた単語
  final Set<String> words = {};
  final Set<String> missed = {};

  /// その日の最後に答えた時刻
  DateTime? last;

  Map<String, dynamic> toJson() => {
        's': seconds,
        'a': answered,
        'c': correct,
        'r': reviews,
        'n': news,
        if (words.isNotEmpty) 'w': words.toList(),
        if (missed.isNotEmpty) 'x': missed.toList(),
        if (last != null) 't': last!.millisecondsSinceEpoch,
      };

  factory DayStat.fromJson(Map<String, dynamic> j) {
    final d = DayStat()
      ..seconds = (j['s'] as num?)?.toInt() ?? 0
      ..answered = (j['a'] as num?)?.toInt() ?? 0
      ..correct = (j['c'] as num?)?.toInt() ?? 0
      ..reviews = (j['r'] as num?)?.toInt() ?? 0
      ..news = (j['n'] as num?)?.toInt() ?? 0;
    for (final w in j['w'] as List? ?? const []) {
      d.words.add('$w');
    }
    for (final w in j['x'] as List? ?? const []) {
      d.missed.add('$w');
    }
    final t = j['t'];
    if (t is num) d.last = DateTime.fromMillisecondsSinceEpoch(t.toInt());
    return d;
  }
}

/// 学習履歴の1日ぶん
class VocabHistoryDay {
  VocabHistoryDay({
    required this.date,
    required this.stat,
    required this.learned,
    required this.reviewed,
    required this.missed,
  });

  final DateTime date;

  /// その日の記録（はじめて覚えた日だけわかる古い日は null のことがある）
  final DayStat? stat;

  /// その日にはじめて覚えた・復習した・まちがえた単語（番号の順）
  final List<VocabCard> learned;
  final List<VocabCard> reviewed;
  final List<VocabCard> missed;

  /// その日にやった単語（新しく覚えた＋復習。番号の順）
  List<VocabCard> get done => [...learned, ...reviewed]
    ..sort((a, b) => (a.number ?? 1 << 30).compareTo(b.number ?? 1 << 30));

  /// 番号を「121〜130・135」のようにまとめる（番号のない単語は数えない）。
  /// とびとびで [max] こより多くに分かれるときは「101〜119 の中から」
  static String ranges(List<VocabCard> cards, {int max = 4}) {
    final ns = {
      for (final c in cards)
        if (c.number != null) c.number!,
    }.toList()
      ..sort();
    if (ns.isEmpty) return '';
    final parts = <String>[];
    var a = ns.first, b = ns.first;
    for (final n in ns.skip(1)) {
      if (n == b + 1) {
        b = n;
        continue;
      }
      parts.add(a == b ? '$a' : '$a〜$b');
      a = b = n;
    }
    parts.add(a == b ? '$a' : '$a〜$b');
    if (parts.length <= max) return parts.join('・');
    // とびとびのときは、範囲だけ
    return '${ns.first}〜${ns.last} の中から';
  }
}

/// 出題のしかた
enum VocabMode {
  flashcard('フラッシュカード', VocabSkill.meaning),
  choiceMeaning('4択 英→日', VocabSkill.meaning),
  choiceTerm('4択 日→英', VocabSkill.recall),
  spelling('スペル入力', VocabSkill.spelling),
  listening('リスニング', VocabSkill.listening),
  cloze('例文穴埋め', VocabSkill.context),
  compare('似た単語の比較', VocabSkill.meaning);

  const VocabMode(this.label, this.skill);
  final String label;
  final VocabSkill skill;

  /// 暗記カード（日本語の用語）での呼び名
  String labelOf(bool terms) => !terms
      ? label
      : switch (this) {
          choiceMeaning => '4択 用語→説明',
          choiceTerm => '4択 説明→用語',
          spelling => '用語を書く',
          compare => '似た用語の比較',
          _ => label,
        };

  /// その単語帳で使える形式
  static List<VocabMode> of(VocabBook book) => [
        for (final m in values)
          if (!book.isTerms || (m != listening && m != cloze))
            if (m != listening || VocabPlanner.listeningAvailable) m,
      ];

  /// この形式で間違えたときの、ふつうの理由
  MistakeReason get defaultReason => switch (this) {
        spelling => MistakeReason.spelling,
        listening => MistakeReason.pronunciation,
        cloze => MistakeReason.context,
        compare => MistakeReason.confused,
        _ => MistakeReason.meaning,
      };
}

/// 1問ぶんの課題
class VocabTask {
  const VocabTask(
    this.cardId,
    this.mode, {
    this.isNew = false,
    this.relearn = false,
  });
  final String cardId;
  final VocabMode mode;

  /// はじめて覚える単語
  final bool isNew;

  /// この回で一度まちがえた単語の出し直し。正解しても「覚えた」扱いにせず、
  /// 明日またたしかめる（直前に答えを見たので、わかった気になりやすい）
  final bool relearn;

  /// まちがえた単語を出し直す位置（null ならこの回では出さない）。
  /// [retryGap] 問あとに出す。すぐ後だと答えを覚えているだけで正解できる。
  /// 残りが [retryMinRest] 問より少ないときは、時間をおいてたしかめる
  static int? retrySlot(int length, int index) {
    final rest = length - index - 1;
    if (rest < retryMinRest) return null;
    return min(index + 1 + retryGap, length);
  }

  static const retryGap = 5;
  static const retryMinRest = 3;
}

/// 単語帳1冊ぶんの学習記録
class BookProgress {
  BookProgress({this.newPerDay = 10});

  final Map<String, CardProgress> cards = {};
  final Map<String, DayStat> days = {};

  /// お気に入り（単語の ID → 登録・解除した時刻のミリ秒。解除はマイナス）。
  /// 解除も時刻つきで残すので、ほかの端末とまぜても新しいほうが勝つ
  final Map<String, int> favorites = {};

  bool isFavorite(String cardId) => (favorites[cardId] ?? 0) > 0;

  /// お気に入りの単語の ID（登録した順）
  List<String> get favoriteIds {
    final on = [
      for (final e in favorites.entries)
        if (e.value > 0) e,
    ]..sort((a, b) => a.value.compareTo(b.value));
    return [for (final e in on) e.key];
  }

  void setFavorite(String cardId, bool on, DateTime now) {
    var ms = now.millisecondsSinceEpoch;
    // 同じミリ秒に切りかえても、あとの操作が勝つように
    final old = (favorites[cardId] ?? 0).abs();
    if (ms <= old) ms = old + 1;
    favorites[cardId] = on ? ms : -ms;
  }

  /// 1日に新しく覚える単語の数
  int newPerDay;

  static const fsrs = Fsrs();

  static String dayKey(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  DayStat today(DateTime now) => days.putIfAbsent(dayKey(now), DayStat.new);

  /// 今日新しく覚えた数
  int newToday(DateTime now) => days[dayKey(now)]?.news ?? 0;

  /// 答えを記録する
  void record({
    required String cardId,
    required VocabSkill skill,
    required Rating rating,
    required DateTime now,
    MistakeReason? reason,
    String? confusedWith,
    Duration spent = Duration.zero,
    bool isNew = false,
    bool guessed = false,
    bool countMistake = true,
  }) {
    final p = cards.putIfAbsent(cardId, CardProgress.new);
    p.introduced ??= now;
    final old = p.skills[skill];
    var next =
        old == null ? fsrs.first(rating, now) : fsrs.review(old, rating, now);
    // 勘で当たったときは、続けて正解した数に入れない（苦手克服カードにもならない）
    if (guessed) {
      next = MemoryState(
        stability: next.stability,
        difficulty: next.difficulty,
        due: next.due,
        lastReview: next.lastReview,
        reps: next.reps,
        lapses: next.lapses,
        streak: old?.streak ?? 0,
      );
    }
    p.skills[skill] = next;
    final correct = rating != Rating.again;
    final (ok, all) = p.answers[skill] ?? (0, 0);
    p.answers[skill] = (ok + (correct ? 1 : 0), all + 1);
    if (!correct && countMistake) {
      final r = reason ?? MistakeReason.meaning;
      p.mistakes[r] = (p.mistakes[r] ?? 0) + 1;
      p.lastMistake = now;
      if (confusedWith != null) p.confusedWith.add(confusedWith);
      // 理由に合った力を、すぐにまた練習する
      final target = p.skills[r.skill];
      if (r.skill != skill && target != null) {
        p.skills[r.skill] = MemoryState(
          stability: target.stability,
          difficulty: target.difficulty,
          due: now.add(Fsrs.relearnDelay),
          lastReview: target.lastReview,
          reps: target.reps,
          lapses: target.lapses,
          streak: 0,
        );
      }
    }
    final d = today(now);
    if (d.answered == 0) _pruneWords(now);
    d.answered++;
    d.words.add(cardId);
    d.last = now;
    if (correct) {
      d.correct++;
    } else {
      d.missed.add(cardId);
    }
    if (isNew) {
      d.news++;
    } else {
      d.reviews++;
    }
    d.seconds += spent.inSeconds;
  }

  /// 別の端末（クラウド）の記録とまぜる。
  ///
  /// 単語ごと・日ごとに、たくさん答えているほうを残す。答えた数が同じで中身がちがうときは、
  /// どの端末でも同じほうを選ぶ（2つのアプリがおたがいに送りなおし続けないように）。
  /// 似た単語（クラウドには送らない）は両方のぶんを残す。
  /// 端末の記録が変わったら true。
  bool merge(BookProgress other) {
    var changed = false;
    String key(Map<String, dynamic> j) => jsonEncode(Map.of(j)..remove('c'));
    for (final e in other.cards.entries) {
      final mine = cards[e.key];
      final theirs = e.value;
      final take = mine == null ||
          theirs.totalAnswers > mine.totalAnswers ||
          (theirs.totalAnswers == mine.totalAnswers &&
              key(theirs.toJson()).compareTo(key(mine.toJson())) > 0);
      if (take) {
        if (mine != null) theirs.confusedWith.addAll(mine.confusedWith);
        cards[e.key] = theirs;
        changed = true;
      } else if (!mine.confusedWith.containsAll(theirs.confusedWith)) {
        mine.confusedWith.addAll(theirs.confusedWith);
        changed = true;
      }
    }
    for (final e in other.favorites.entries) {
      final mine = favorites[e.key];
      if (mine == null ||
          e.value.abs() > mine.abs() ||
          (e.value.abs() == mine.abs() && e.value > mine)) {
        if (mine != e.value) {
          favorites[e.key] = e.value;
          changed = true;
        }
      }
    }
    for (final e in other.days.entries) {
      final mine = days[e.key];
      final theirs = e.value;
      if (mine == null ||
          theirs.answered > mine.answered ||
          (theirs.answered == mine.answered &&
              jsonEncode(theirs.toJson()).compareTo(jsonEncode(mine.toJson())) >
                  0)) {
        days[e.key] = theirs;
        changed = true;
      }
    }
    return changed;
  }

  /// 日ごとの単語の記録を残す日数（それより前は、数だけ残す。クラウドの文書を大きくしすぎない）
  static const keepWordsDays = 90;

  void _pruneWords(DateTime now) {
    final old = dayKey(now.subtract(const Duration(days: keepWordsDays)));
    for (final e in days.entries) {
      if (e.key.compareTo(old) < 0) {
        e.value.words.clear();
        e.value.missed.clear();
      }
    }
  }

  /// 学習履歴（新しい日から [limit] 日ぶん。学習しなかった日はのぞく）。
  ///
  /// はじめて覚えた単語は、前の記録（答えた単語を日ごとに残していなかったころ）でもわかる
  List<VocabHistoryDay> history(VocabBook book, {int limit = 30}) {
    final byId = {for (final c in book.cards) c.id: c};
    final learned = <String, List<VocabCard>>{};
    for (final e in cards.entries) {
      final t = e.value.introduced;
      final c = byId[e.key];
      if (t == null || c == null) continue;
      (learned[dayKey(t)] ??= []).add(c);
    }
    final keys = {
      for (final e in days.entries)
        if (e.value.answered > 0) e.key,
      ...learned.keys,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    int order(VocabCard a, VocabCard b) =>
        (a.number ?? 1 << 30).compareTo(b.number ?? 1 << 30);
    return [
      for (final k in keys.take(limit))
        () {
          final d = days[k];
          final news = [...?learned[k]]..sort(order);
          final newIds = {for (final c in news) c.id};
          final p = k.split('-').map(int.parse).toList();
          return VocabHistoryDay(
            date: DateTime(p[0], p[1], p[2]),
            stat: d,
            learned: news,
            reviewed: [
              for (final id in d?.words ?? const <String>{})
                if (!newIds.contains(id) && byId[id] != null) byId[id]!,
            ]..sort(order),
            missed: [
              for (final id in d?.missed ?? const <String>{})
                if (byId[id] != null) byId[id]!,
            ]..sort(order),
          );
        }(),
    ];
  }

  /// はじめて覚えた単語のうち、いちばん大きい番号（どこまで進んだか）
  int? learnedUpTo(VocabBook book) {
    int? top;
    for (final c in book.cards) {
      final n = c.number;
      if (n == null || cards[c.id]?.introduced == null) continue;
      if (top == null || n > top) top = n;
    }
    return top;
  }

  /// 連続で学習した日数（今日まだなら昨日まで）
  int streak(DateTime now) {
    var n = 0;
    var t = DateTime(now.year, now.month, now.day);
    if ((days[dayKey(t)]?.answered ?? 0) == 0) {
      t = t.subtract(const Duration(days: 1));
    }
    while ((days[dayKey(t)]?.answered ?? 0) > 0) {
      n++;
      t = t.subtract(const Duration(days: 1));
    }
    return n;
  }

  Map<CardStatus, int> counts(VocabBook book, DateTime now) {
    final out = {for (final s in CardStatus.values) s: 0};
    for (final c in book.cards) {
      final s = cards[c.id]?.status(now) ?? CardStatus.unseen;
      out[s] = out[s]! + 1;
    }
    return out;
  }

  /// 今が復習どきの（単語, 力）の数
  int dueCount(DateTime now) {
    var n = 0;
    for (final p in cards.values) {
      for (final s in p.skills.values) {
        if (!s.due.isAfter(now)) n++;
      }
    }
    return n;
  }

  Map<String, dynamic> toJson() => {
        'npd': newPerDay,
        'cards': {for (final e in cards.entries) e.key: e.value.toJson()},
        'days': {for (final e in days.entries) e.key: e.value.toJson()},
        if (favorites.isNotEmpty) 'fav': Map.of(favorites),
      };

  factory BookProgress.fromJson(Map<String, dynamic> j) {
    final b = BookProgress(newPerDay: (j['npd'] as num?)?.toInt() ?? 10);
    for (final e in (j['cards'] as Map? ?? {}).entries) {
      b.cards[e.key as String] =
          CardProgress.fromJson(e.value as Map<String, dynamic>);
    }
    for (final e in (j['days'] as Map? ?? {}).entries) {
      b.days[e.key as String] =
          DayStat.fromJson(e.value as Map<String, dynamic>);
    }
    for (final e in (j['fav'] as Map? ?? {}).entries) {
      final v = e.value;
      if (v is num) b.favorites[e.key as String] = v.toInt();
    }
    return b;
  }
}

/// 似ていて混同しやすい単語を探す（affect / effect、acquire / require など）
class Confusables {
  const Confusables._();

  static int distance(String a, String b) {
    if (a == b) return 0;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        cur[j] = min(min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      prev = cur;
    }
    return prev[b.length];
  }

  /// [a] と [b] は見た目が似ているか
  static bool similar(String a, String b) {
    a = a.toLowerCase();
    b = b.toLowerCase();
    if (a == b) return false;
    // 日本語の用語：2文字以上で、1文字だけちがう（荘園 / 荘官 など）
    if (RegExp(r'[^\x00-\x7F]').hasMatch(a + b)) {
      return a.runes.length >= 2 && b.runes.length >= 2 && distance(a, b) <= 1;
    }
    if (a.contains(' ') || b.contains(' ')) return false;
    if (a.length < 4 || b.length < 4) return false;
    final limit = min(a.length, b.length) >= 7 ? 2 : 1;
    if (distance(a, b) <= limit) return true;
    // 語尾が同じで、頭だけちがう（acquire / require、affect / effect）
    final tail = min(a.length, b.length) - 2;
    if (tail >= 4 &&
        a.substring(a.length - tail) == b.substring(b.length - tail) &&
        (a.length - b.length).abs() <= 2) {
      return true;
    }
    return false;
  }

  /// 単語帳の中で [card] と混同しやすい単語（記録された混同を先に）
  static List<VocabCard> of(
    VocabBook book,
    VocabCard card, {
    CardProgress? progress,
    int limit = 3,
  }) {
    final out = <VocabCard>[];
    final marked = progress?.confusedWith ?? const <String>{};
    for (final c in book.cards) {
      if (c.id != card.id && marked.contains(c.term)) out.add(c);
    }
    for (final c in book.cards) {
      if (out.length >= limit) break;
      if (c.id == card.id || out.contains(c)) continue;
      if (similar(card.term, c.term)) out.add(c);
    }
    return out.take(limit).toList();
  }
}

/// 「今日の最適学習」を組み立てる。
///
/// 1. 忘れかけている順に復習（思い出せる確率の低いものから）
/// 2. 間違えた理由に合わせて、力ごとの練習を足す（認識 → 想起 → 運用）
/// 3. 混同した単語は比較問題
/// 4. 最後に新しい単語
class VocabPlanner {
  const VocabPlanner._();

  /// 音を出せるか。つづりクエストLight は音声を使わないので false にし、
  /// 聞き取り（リスニング）の練習を出さない
  static bool listeningAvailable = true;

  /// その単語で、次に練習をはじめてよい力
  static List<VocabSkill> unlocked(
    VocabCard card,
    CardProgress p, {
    required bool listening,
  }) {
    int reps(VocabSkill k) => p.skills[k]?.reps ?? 0;
    return [
      VocabSkill.meaning,
      if (reps(VocabSkill.meaning) >= 1) VocabSkill.recall,
      if (reps(VocabSkill.recall) >= 1) VocabSkill.spelling,
      if (listening && reps(VocabSkill.meaning) >= 2) VocabSkill.listening,
      if (card.hasExample && reps(VocabSkill.meaning) >= 1) VocabSkill.context,
    ];
  }

  /// 力と記憶の強さから、出題のしかたを選ぶ
  static VocabMode modeFor(VocabSkill k, MemoryState? s) => switch (k) {
        // 最初は4択で見分け（認識）、覚えてきたらカードで思い出す（想起）
        VocabSkill.meaning => s == null || s.stability < 4
            ? VocabMode.choiceMeaning
            : VocabMode.flashcard,
        VocabSkill.recall => VocabMode.choiceTerm,
        VocabSkill.spelling => VocabMode.spelling,
        VocabSkill.listening => VocabMode.listening,
        VocabSkill.context => VocabMode.cloze,
      };

  static List<VocabTask> today(
    VocabBook book,
    BookProgress progress,
    DateTime now, {
    int reviewLimit = 60,
    bool listening = true,
  }) {
    if (book.isTerms || !listeningAvailable) listening = false;
    final due = <(VocabCard, VocabSkill, double)>[];
    final fresh = <(VocabCard, VocabSkill)>[];
    for (final c in book.cards) {
      final p = progress.cards[c.id];
      if (p == null) continue;
      for (final k in unlocked(c, p, listening: listening)) {
        final s = p.skills[k];
        if (s == null) {
          fresh.add((c, k));
        } else if (!s.due.isAfter(now)) {
          due.add((c, k, Fsrs.retrievabilityAt(s, now)));
        }
      }
    }
    due.sort((a, b) => a.$3.compareTo(b.$3));

    final tasks = <VocabTask>[];
    final perCard = <String, int>{};
    bool take(VocabCard c, VocabMode m, {bool isNew = false}) {
      if ((perCard[c.id] ?? 0) >= 2) return false;
      perCard[c.id] = (perCard[c.id] ?? 0) + 1;
      tasks.add(VocabTask(c.id, m, isNew: isNew));
      return true;
    }

    for (final (c, k, _) in due) {
      if (tasks.length >= reviewLimit) break;
      take(c, modeFor(k, progress.cards[c.id]!.skills[k]));
    }
    // 混同したことのある単語は比較問題
    var compares = 0;
    for (final (c, _, _) in due) {
      if (compares >= 5) break;
      final p = progress.cards[c.id]!;
      if ((p.mistakes[MistakeReason.confused] ?? 0) > 0 &&
          !tasks.any((t) => t.cardId == c.id && t.mode == VocabMode.compare)) {
        tasks.add(VocabTask(c.id, VocabMode.compare));
        compares++;
      }
    }
    // 覚えた単語の、まだ練習していない力（想起 → スペル → 例文…）
    var extra = 0;
    for (final (c, k) in fresh) {
      if (tasks.length >= reviewLimit || extra >= 15) break;
      if (take(c, modeFor(k, null))) extra++;
    }
    // 新しい単語
    final room = max(0, progress.newPerDay - progress.newToday(now));
    var added = 0;
    for (final c in book.cards) {
      if (added >= room) break;
      if (progress.cards.containsKey(c.id)) continue;
      tasks.add(VocabTask(c.id, VocabMode.flashcard, isNew: true));
      added++;
    }
    return tasks;
  }

  /// 決まった形式で、範囲の単語を出す（自由練習）
  ///
  /// [count] が null なら範囲の単語を全部出す。[shuffle] が false なら番号順。
  static List<VocabTask> drill(
    List<VocabCard> cards,
    VocabMode mode, {
    Random? random,
    int? count = 20,
    bool shuffle = true,
  }) {
    final pool = [
      for (final c in cards)
        if (mode != VocabMode.cloze || c.hasExample) c,
    ];
    if (shuffle) pool.shuffle(random ?? Random());
    return [
      for (final c in count == null ? pool : pool.take(count))
        VocabTask(c.id, mode),
    ];
  }

  /// 間違えたことのある単語だけ
  static List<VocabTask> mistakesOnly(
    VocabBook book,
    BookProgress progress, {
    int count = 30,
  }) {
    final list = [
      for (final c in book.cards)
        if ((progress.cards[c.id]?.totalMistakes ?? 0) > 0) c,
    ]..sort((a, b) => progress.cards[b.id]!.totalMistakes
        .compareTo(progress.cards[a.id]!.totalMistakes));
    return [
      for (final c in list.take(count))
        VocabTask(
          c.id,
          modeFor(progress.cards[c.id]!.topMistake?.skill ?? VocabSkill.meaning,
              progress.cards[c.id]!.skills[VocabSkill.meaning]),
        ),
    ];
  }
}

/// 4択の選択肢を作る
class VocabChoices {
  const VocabChoices._();

  /// [mode] に合わせて、正解1つとまちがい3つ（同じ品詞・似た単語を優先）
  static List<String> build(
    VocabBook book,
    VocabCard card,
    VocabMode mode, {
    Random? random,
    CardProgress? progress,
  }) {
    final rnd = random ?? Random();
    final byTerm = mode == VocabMode.choiceTerm ||
        mode == VocabMode.listening ||
        mode == VocabMode.compare;
    String label(VocabCard c) => byTerm ? c.term : book.meaningOf(c);
    final answer = label(card);
    // 見分け：前に混同した単語があれば、その単語と正解の2択で違いを確かめる
    if (mode == VocabMode.compare) {
      final before = [
        for (final t in progress?.confusedWith ?? const <String>{})
          if (t != answer && book.cards.any((c) => c.term == t)) t,
      ];
      if (before.isNotEmpty) {
        return [answer, before[rnd.nextInt(before.length)]]..shuffle(rnd);
      }
    }
    final wrong = <String>[];
    if (mode == VocabMode.compare || mode == VocabMode.listening) {
      for (final c in Confusables.of(book, card, progress: progress)) {
        if (label(c) != answer && !wrong.contains(label(c)))
          wrong.add(label(c));
      }
    }
    // 意味の近い単語（同じ品詞・近い番号・同じ漢字）を先に。まぎらわしいほうが練習になる。
    // 正解と同じ意味をもつ単語は、答えが2つになるので入れない
    final others = SimilarChoices.rank(card, book.cards, random: rnd);
    for (final c in others) {
      if (wrong.length >= 3) break;
      final l = label(c);
      if (l != answer && !wrong.contains(l) && usableChoiceText(l)) {
        wrong.add(l);
      }
    }
    return [answer, ...wrong.take(3)]..shuffle(rnd);
  }
}

/// 単語帳を週ごとのコースに分ける
class VocabCourse {
  const VocabCourse._();

  /// 定期テストの範囲（単語帳ID・名前・番号の範囲）。単語そのものは暗号化した単語帳の中にだけある
  static const testRanges = <(String, String, int, int)>[
    ('leap', '後期中間 特別強化', 1101, 2100),
  ];

  /// その単語帳のテスト範囲ごとの単語
  static List<(String, List<VocabCard>)> testRangesFor(VocabBook book) => [
        for (final (id, name, from, to) in testRanges)
          if (id == book.id)
            (
              '$name（$from〜$to）',
              [
                for (final c in book.cards)
                  if (c.number != null && c.number! >= from && c.number! <= to)
                    c,
              ],
            ),
      ];

  /// 暗記カードの章ごとの用語（出てくる順）
  static List<(String, List<VocabCard>)> sections(VocabBook book) {
    final out = <(String, List<VocabCard>)>[];
    for (final c in book.cards) {
      if (out.isEmpty || out.last.$1 != c.group) out.add((c.group, []));
      out.last.$2.add(c);
    }
    return out;
  }

  static List<(String, List<VocabCard>)> weeks(VocabBook book,
      {int size = 100}) {
    final out = <(String, List<VocabCard>)>[];
    for (var i = 0; i < book.cards.length; i += size) {
      final part = book.cards.sublist(i, min(i + size, book.cards.length));
      final a = part.first.number ?? i + 1;
      final b = part.last.number ?? i + part.length;
      out.add(('Week ${out.length + 1}（$a〜$b）', part));
    }
    return out;
  }
}
