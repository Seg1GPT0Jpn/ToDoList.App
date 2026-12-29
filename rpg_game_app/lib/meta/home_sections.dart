import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/services.dart';
import '../app/theme.dart';
import '../city/word_city_screens.dart';
import '../classroom/classroom_screens.dart';
import '../cloud/cloud_sync.dart';
import '../money/pocket_money.dart';
import '../planner/planner_screen.dart';
import '../search/offline_search_screen.dart';
import '../study/common_test_screens.dart';
import '../study/comprehensive_exam_screen.dart';
import '../study/exam_prep_screens.dart';
import '../versus/contest_screens.dart';
import '../versus/duel_screens.dart';
import '../versus/versus_screen.dart';
import '../vocab/vocab_store.dart';
import '../vocab/word_forest_screen.dart';
import 'achievements_screen.dart';
import 'bestiary_screen.dart';
import 'design.dart';
import 'equipment_screen.dart';
import 'growth_screen.dart';
import 'learning_status_screen.dart';
import 'question_library_screen.dart';
import 'review_tower_screen.dart';
import 'settings_screen.dart';
import 'story_screen.dart';
import 'tool_screens.dart';

/// ホームの下の6つのまとまり
enum HomeSection {
  rpg('つづりクエスト（RPG）', 'ノートの世界を冒険する', Icons.shield_outlined, Color(0xFF5B9A5B)),
  exam('定期テスト・模擬試験対策', '海・空・塔・単語の森', Icons.sailing_outlined, Color(0xFF3F7CAC)),
  common(
    '共通テスト・二次試験対策',
    '遺跡・総合演習・志望校',
    Icons.account_balance_outlined,
    Color(0xFF8E6BBF),
  ),
  play(
    '対戦・ゲーム',
    '対戦・単語バトル・ワードシティ',
    Icons.sports_esports_outlined,
    Color(0xFFD9822B),
  ),
  records('記録・設定', 'ステータス・成長・設定', Icons.insights, Color(0xFF4A8C8C)),
  tools(
    '便利グッズ',
    'つづり・天気・地図・電卓・翻訳・文書など',
    Icons.handyman_outlined,
    Color(0xFF8C6D3F),
  );

  const HomeSection(this.label, this.hint, this.icon, this.color);
  final String label;
  final String hint;
  final IconData icon;
  final Color color;
}

/// ホームの入口。6つのまとまりから1つを選ぶと、その下に行き先が並ぶ。
///
/// [rpgMap]（ノートの世界の地図と冒険の行き先）と [examTop]（海・空）は、
/// ホーム（ワールドマップ）の側で作って渡す。
class HomeSections extends StatefulWidget {
  const HomeSections({
    super.key,
    required this.progress,
    required this.rpgMap,
    this.rpgTop = const [],
    this.examTop = const [],
  });

  final RpgProgress progress;
  final Widget rpgMap;
  final List<Widget> rpgTop;
  final List<Widget> examTop;

  @override
  State<HomeSections> createState() => _HomeSectionsState();
}

class _HomeSectionsState extends State<HomeSections> {
  static const _prefKey = 'home_section';

  /// アプリを開いているあいだは、最後に選んだまとまりを覚えておく
  static HomeSection? _last;
  HomeSection? _section;
  final _bodyKey = GlobalKey();

  /// クラウド（Firebase）を使う機能を出すか（小中学生版は Firebase を設定するまで出さない）
  static bool get _cloud => !juniorEdition || CloudSync.configured;

  /// 小中学生版には共通テスト・二次試験（高校生向け）はない
  static List<HomeSection> get _sections => [
    for (final s in HomeSection.values)
      if (!(juniorEdition && s == HomeSection.common)) s,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_section != null) return;
    final saved =
        _last?.name ??
        RpgServices.of(context).personalBooks.prefs.getString(_prefKey);
    _section =
        _sections.where((s) => s.name == saved).firstOrNull ?? HomeSection.rpg;
  }

  void _select(HomeSection s) {
    RpgServices.of(context).music.se('se_tap');
    setState(() => _section = _last = s);
    RpgServices.of(context).personalBooks.prefs.setString(_prefKey, s.name);
    // 選んだまとまりの中身が見えるところまで送る
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _bodyKey.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          duration: const Duration(milliseconds: 300),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  /// まとまりの中で、クリアで増える機能（まだ出ていないものを案内する）
  static const _gated = <HomeSection, List<HomeFeature>>{
    HomeSection.rpg: [
      HomeFeature.story,
      HomeFeature.gear,
      HomeFeature.reviewTower,
      HomeFeature.bestiary,
      HomeFeature.achievements,
    ],
    HomeSection.exam: [
      HomeFeature.sky,
      HomeFeature.reviewTower,
      HomeFeature.wordForest,
      HomeFeature.library,
    ],
    HomeSection.common: [HomeFeature.commonTest, HomeFeature.comprehensive],
    HomeSection.play: [HomeFeature.versus],
    HomeSection.records: [
      HomeFeature.learningStatus,
      HomeFeature.growth,
      HomeFeature.classroom,
    ],
    HomeSection.tools: [],
  };

  Map<HomeSection, List<HomeMenuButton>> _items(
    BuildContext context,
    List<HomeFeature> open,
  ) {
    final services = RpgServices.of(context);
    final progress = widget.progress;
    final record = services.meta.record;
    final today = RpgServices.today();
    final due = record.stats.values.where((s) => s.isDue(today)).length;
    final claimable = Gear.claimable(progress, record, today).isNotEmpty;
    bool has(HomeFeature f) => open.contains(f);
    final tower = HomeMenuButton(
      feature: HomeFeature.reviewTower,
      icon: Icons.castle_outlined,
      label: due > 0 ? '復習の塔（$due）' : '復習の塔',
      description: '間違えた問題・忘れかけた問題を、ちょうどよい間隔で復習',
      highlight: due > 0,
      builder: (_) => const ReviewTowerScreen(),
    );
    final contest = HomeMenuButton(
      id: 'contest',
      icon: Icons.emoji_events_outlined,
      label: '週替わり単語バトル（LEAP・EEVI）',
      description: '毎週の範囲の単語で、みんなとスコアを競う',
      builder: (_) => const ContestScreen(),
    );
    return {
      HomeSection.rpg: [
        if (has(HomeFeature.story))
          HomeMenuButton(
            feature: HomeFeature.story,
            icon: Icons.menu_book_outlined,
            label:
                '物語（${juniorEdition ? '証' : '欠片'} ${Story.fragments(progress).length}/${Story.worlds.length}）',
            description: 'クリアした国で集めた物語を読む',
            builder: (_) => const StoryScreen(),
          ),
        if (has(HomeFeature.gear))
          HomeMenuButton(
            feature: HomeFeature.gear,
            icon: Icons.shield_outlined,
            label: claimable ? '装備・職業（ごほうび！）' : '装備・職業',
            description: '学習のごほうびの装備と、職業をえらぶ',
            highlight: claimable,
            builder: (_) => const EquipmentScreen(),
          ),
        if (has(HomeFeature.reviewTower)) tower,
        if (has(HomeFeature.bestiary))
          HomeMenuButton(
            feature: HomeFeature.bestiary,
            icon: Icons.pets,
            label: '魔物図鑑',
            description: 'たおした魔物と、その魔物が出した問題',
            builder: (_) => const BestiaryScreen(),
          ),
        if (has(HomeFeature.achievements))
          HomeMenuButton(
            feature: HomeFeature.achievements,
            icon: Icons.military_tech_outlined,
            label: '実績・称号',
            description: '達成した実績と、名前の横につける称号',
            builder: (_) => const AchievementsScreen(),
          ),
      ],
      HomeSection.exam: [
        if (has(HomeFeature.reviewTower)) tower,
        if (has(HomeFeature.wordForest))
          HomeMenuButton(
            feature: HomeFeature.wordForest,
            icon: Icons.forest_outlined,
            label: '単語の森',
            description: '単語帳（LEAP・EEVI など）で単語を覚える',
            builder: (_) => const WordForestScreen(),
          ),
        if (!juniorEdition) contest,
        if (has(HomeFeature.library))
          HomeMenuButton(
            feature: HomeFeature.library,
            icon: Icons.library_books_outlined,
            label: '問題集・解説',
            description: '教科・単元ごとに、問題と解説を読む',
            builder: (_) => const QuestionLibraryScreen(),
          ),
      ],
      HomeSection.common: [
        if (has(HomeFeature.commonTest))
          HomeMenuButton(
            feature: HomeFeature.commonTest,
            icon: Icons.account_balance_outlined,
            label: '共通テスト遺跡',
            description: '共通テストの形式で、階ごとに挑戦する',
            builder: (_) => const CommonTestRuinsScreen(),
          ),
        if (has(HomeFeature.comprehensive)) ...[
          HomeMenuButton(
            feature: HomeFeature.comprehensive,
            icon: Icons.assignment_outlined,
            label: '総合演習',
            description: '教科ごとの模擬試験（配点・制限時間・部分点つき）',
            builder: (_) => const ComprehensiveExamScreen(subject: 'math'),
          ),
          HomeMenuButton(
            id: 'weak_practice',
            icon: Icons.healing_outlined,
            label: '苦手の演習',
            description: '正答率の低い単元から順に練習する',
            builder: (_) => const WeakPracticeScreen(),
          ),
          HomeMenuButton(
            id: 'target_school',
            icon: Icons.school_outlined,
            label: '志望校ごとの演習',
            description: '志望校の受験科目にしぼって、演習と苦手を確認する',
            builder: (_) => const TargetSchoolScreen(),
          ),
        ],
      ],
      HomeSection.play: [
        if (has(HomeFeature.versus))
          HomeMenuButton(
            feature: HomeFeature.versus,
            icon: Icons.sports_esports_outlined,
            label: '対戦モード',
            description: '友だちと同じ問題で対戦する',
            builder: (_) => const VersusSetupScreen(),
          ),
        if (!juniorEdition) contest,
        // 単語チャレンジは Firebase が必要（小中学生版は設定するまで出さない）
        if (_cloud)
          HomeMenuButton(
            id: 'duel',
            icon: Icons.flash_on,
            label: '単語チャレンジ',
            description: '友だちに単語の勝負をいどむ',
            builder: (_) => const DuelHubScreen(),
          ),
      ],
      HomeSection.records: [
        if (has(HomeFeature.learningStatus))
          HomeMenuButton(
            feature: HomeFeature.learningStatus,
            icon: Icons.insights,
            label: '学習ステータス',
            description: '教科・分野ごとの熟練度と、苦手な単元',
            builder: (_) => const LearningStatusScreen(),
          ),
        if (has(HomeFeature.growth))
          HomeMenuButton(
            feature: HomeFeature.growth,
            icon: Icons.alt_route,
            label: '成長と学習ルート',
            description: 'できるようになったことと、次に学ぶ順番',
            builder: (_) => const GrowthScreen(),
          ),
        if (has(HomeFeature.settings))
          HomeMenuButton(
            feature: HomeFeature.settings,
            icon: Icons.settings_outlined,
            label: '設定',
            description: '音・表示・データの引き継ぎなど',
            builder: (_) => const SettingsScreen(),
          ),
        // クラスルームは Firebase が必要（小中学生版は設定するまで出さない）
        if (has(HomeFeature.classroom) && _cloud)
          HomeMenuButton(
            feature: HomeFeature.classroom,
            icon: Icons.groups_outlined,
            label: 'クラスルーム',
            description: 'クラスの課題と、みんなの進み具合',
            builder: (_) => const ClassroomHubScreen(),
          ),
      ],
      HomeSection.tools: [
        // つづり（時間割・予定・テスト・目標など）を、まるごと開く
        if (!juniorEdition)
          HomeMenuButton(
            id: 'tsuzuri_planner',
            icon: Icons.event_note_outlined,
            label: 'つづり（時間割・予定・テスト・目標）',
            description:
                '学校生活アプリ「つづり」の全機能。つづりと同じ Google アカウントで、これまでのデータがそのまま使えます',
            builder: (_) => const TsuzuriPlannerScreen(),
          ),
        HomeMenuButton(
          id: 'pocket_money',
          icon: Icons.savings_outlined,
          label: 'おこづかい帳',
          description: '金額を押して「使った」「もらった」を押すだけ。ログインなしですぐ使える',
          builder: (_) => const PocketMoneyScreen(),
        ),
        // 天気・地図・電卓・翻訳・文書・表計算・プレゼン（つづりと同じ道具）
        for (final k in ToolKind.values)
          HomeMenuButton(
            id: 'tool_${k.name}',
            icon: k.icon,
            label: k.label,
            description: k.description,
            builder: (_) => ToolScreen(k),
          ),
        // ネットがなくても使える辞書・百科事典・翻訳
        HomeMenuButton(
          id: 'offline_search',
          icon: Icons.travel_explore,
          label: 'オフライン検索（辞書・百科事典・翻訳）',
          description: '学校の Wi-Fi が弱くても使える、検索と翻訳',
          builder: (_) => const OfflineSearchScreen(),
        ),
      ],
    };
  }

  /// まとまりの中で次に出る機能（なければ null）
  HomeFeature? _nextIn(HomeSection s, List<HomeFeature> open) {
    final locked = [
      for (final f in _gated[s]!)
        if (!open.contains(f)) f,
    ]..sort((a, b) => a.clears.compareTo(b.clears));
    return locked.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        services.meta,
        services.homeFeatures,
        services.settings,
      ]),
      builder: (context, _) {
        final all = services.settings.value.allFeatures;
        final open = HomeFeature.open(widget.progress, all: all);
        services.homeFeatures.prepare(open);
        final items = _items(context, open);
        final section = _section!;
        final store = VocabStore.of(services.personalBooks);
        // 地図や海・空があるまとまりは、ボタンがなくても空ではない
        bool empty(HomeSection s) =>
            items[s]!.isEmpty &&
            s != HomeSection.rpg &&
            s != HomeSection.exam &&
            !(s == HomeSection.play && !juniorEdition);
        final next = all ? null : _nextIn(section, open);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // LEAP・EEVI のバトルの日は、どのまとまりを見ていても出す
            if (store.unlocked)
              ContestEntryButton(store: store, onlyActive: true),
            Text('どこへ行く？', style: serif(16)),
            const SizedBox(height: Space.xs),
            LayoutBuilder(
              builder: (context, box) {
                final cols = box.maxWidth >= 640 ? 3 : 2;
                final w = (box.maxWidth - Space.s * (cols - 1)) / cols;
                return Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final s in _sections)
                      SizedBox(
                        width: w,
                        child: _SectionTile(
                          section: s,
                          selected: s == section,
                          locked: empty(s),
                          mark:
                              s != section &&
                              items[s]!.any(
                                (b) => b.highlight || b.fresh(services),
                              ),
                          onTap: () => _select(s),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: Space.m),
            Container(
              key: _bodyKey,
              child: Column(
                key: ValueKey('home-section-body-${section.name}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(section.icon, color: section.color, size: 20),
                      const SizedBox(width: Space.xs),
                      Expanded(
                        child: Text(
                          section.label,
                          style: serif(17, color: section.color),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  ..._body(section, items[section]!),
                  if (next != null)
                    Padding(
                      padding: const EdgeInsets.only(top: Space.s),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 14,
                            color: TsuzuriColors.inkSoft,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'エリアをあと ${next.clears - widget.progress.clearedStageIds.length} つクリアすると、ここに「${next.label}」が出ます',
                              key: const ValueKey('home-section-next'),
                              style: TextStyle(
                                fontSize: 12,
                                color: TsuzuriColors.inkSoft,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _body(HomeSection s, List<HomeMenuButton> items) {
    final list = [
      for (final b in items)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.xs),
          child: b,
        ),
    ];
    return switch (s) {
      HomeSection.rpg => [
        ...list,
        ...widget.rpgTop,
        const SizedBox(height: Space.s),
        widget.rpgMap,
      ],
      HomeSection.exam => [
        for (final w in widget.examTop)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: w,
          ),
        ...list,
      ],
      HomeSection.play => [
        // ワードシティは大きく出す
        if (!juniorEdition) const WordCityBanner(),
        ...list,
      ],
      _ => list,
    };
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.section,
    required this.selected,
    required this.locked,
    required this.mark,
    required this.onTap,
  });

  final HomeSection section;
  final bool selected;
  final bool locked;
  final bool mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = locked ? TsuzuriColors.inkSoft : section.color;
    final fg = selected ? Colors.white : c;
    return Material(
      color: selected ? c : c.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('home-section-${section.name}'),
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c, width: selected ? 2 : 1.2),
          ),
          child: Row(
            children: [
              Icon(locked ? Icons.lock_outline : section.icon, color: fg),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      section.label,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      section.hint,
                      style: TextStyle(
                        fontSize: 11,
                        color: selected ? Colors.white : TsuzuriColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              if (mark)
                Container(
                  key: ValueKey('home-section-dot-${section.name}'),
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: TsuzuriColors.stamp,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ホームのまとまりの中の行き先（アイコン・名前・ひとこと説明）
class HomeMenuButton extends StatelessWidget {
  const HomeMenuButton({
    super.key,
    this.feature,
    this.id,
    required this.icon,
    required this.label,
    required this.builder,
    this.description,
    this.highlight = false,
  });

  /// NEW を出す機能（いつも出ている入口は null）
  final HomeFeature? feature;

  /// [feature] がないときのキーの名前
  final String? id;
  final IconData icon;
  final String label;
  final String? description;
  final WidgetBuilder builder;
  final bool highlight;

  String get _key => feature?.name ?? id!;

  bool fresh(RpgServices services) =>
      feature != null && services.homeFeatures.isNew(feature!);

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    final fresh = this.fresh(services);
    final strong = highlight || fresh;
    final accent = TsuzuriColors.accent;
    void open() {
      services.music.se('se_tap');
      if (feature != null) services.homeFeatures.markSeen(feature!);
      Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    }

    return Material(
      color: strong
          ? accent.withValues(alpha: 0.14)
          : Theme.of(context).colorScheme.surface.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: ValueKey('home-feature-$_key'),
        borderRadius: BorderRadius.circular(12),
        onTap: open,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: strong
                  ? accent
                  : TsuzuriColors.inkSoft.withValues(alpha: 0.4),
              width: strong ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (fresh) ...[
                          const SizedBox(width: 6),
                          Container(
                            key: ValueKey('home-new-$_key'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: TsuzuriColors.stamp,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'NEW',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (description != null)
                      Text(
                        description!,
                        style: TextStyle(
                          fontSize: 11,
                          color: TsuzuriColors.inkSoft,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: TsuzuriColors.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}

/// ワードシティの大きな入口
class WordCityBanner extends StatelessWidget {
  const WordCityBanner({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.s),
    child: Material(
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('home-wordcity'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const WordCityHomeScreen()),
        ),
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF6EC8FF), Color(0xFF7A5CFF)],
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: const Row(
            children: [
              Icon(Icons.location_city, color: Colors.white, size: 34),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ワードシティ',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      '英単語を解いて、自分の街をつくろう（LEAP・EEVI）',
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}
