import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../art/slow_clock.dart';
import '../account/tsuzuri_link_card.dart';
import '../app/pwa.dart';
import '../meta/study_boost_card.dart';
import '../meta/today_plan.dart';
import '../notice/feedback_screen.dart';
import '../notice/home_news.dart';
import '../notice/notice_card.dart';
import '../account/account_screen.dart';
import '../app/services.dart';
import '../app/theme.dart';
import '../art/hero_painter.dart';
import '../audio/music_director.dart';
import '../audio/music_scope.dart';
import '../art/journey_banner.dart';
import '../art/paper.dart';
import '../battle/battle_screen.dart';
import '../field/field_screen.dart';
import '../meta/adventure_card.dart';
import '../meta/home_sections.dart';
import '../study/realm_style.dart';
import '../study/sea_home_screen.dart';
import '../study/sky_home_screen.dart';
import '../overworld/continent_banner.dart';
import 'gate_screen.dart';
import 'promo_code_dialog.dart';
import 'world_atlas.dart';

const _subjectIcons = <String, IconData>{
  'japanese': Icons.menu_book,
  'math': Icons.functions,
  'english': Icons.translate,
  'science': Icons.science_outlined,
  'social': Icons.public,
  'information': Icons.memory,
  'music': Icons.music_note,
  'shikaku': Icons.workspace_premium_outlined,
};

const _subjectColors = <String, Color>{
  'japanese': Color(0xFFC0504D),
  'math': Color(0xFF3F7CAC),
  'english': Color(0xFF5B9A5B),
  'science': Color(0xFF8E6BBF),
  'social': Color(0xFFD9822B),
  'information': Color(0xFF4A8C8C),
  'music': Color(0xFFD45D8C),
  'shikaku': Color(0xFF8C6D3F),
};

/// ワールドマップ（教科ごとの国を選ぶ）
class WorldMapScreen extends StatelessWidget {
  const WorldMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    return Scaffold(
      body: NotebookPaper(
        child: SafeArea(
          child: StreamBuilder<RpgProgress>(
            stream: services.repository.watch(),
            builder: (context, snap) {
              final progress = snap.data ?? RpgProgress.initial;
              return ListenableBuilder(
                listenable: services.settings,
                builder: (context, _) => CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(44, 20, 16, 32),
                      sliver: SliverToBoxAdapter(
                        child: _header(context, progress),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, RpgProgress progress) {
    final stats = PlayerStats.forLevel(progress.level);
    final services = RpgServices.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'つづりクエスト',
                    style: serif(28, color: TsuzuriColors.accent),
                  ),
                  Text(
                    '${juniorEdition ? '小学生・中学生版　' : ''}ノートの世界を旅して、魔物をクイズでたおそう',
                    style: TextStyle(
                      fontSize: 12,
                      color: TsuzuriColors.inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: TsuzuriColors.inkSoft),
              onSelected: (v) async {
                if (v == 'account') {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AccountScreen(),
                    ),
                  );
                  return;
                }
                if (v == 'feedback') {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FeedbackScreen(),
                    ),
                  );
                  return;
                }
                if (v == 'promo') {
                  await showPromoCodeDialog(context);
                  return;
                }
                if (v == 'restore') {
                  final billing = services.purchaseService;
                  if (billing == null) return;
                  if (!billing.isSignedIn) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('購入情報を復元するには Google ログインが必要です'),
                      ),
                    );
                    return;
                  }
                  await billing.restorePurchases();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Google Playの購入情報を確認しました')),
                    );
                  }
                  return;
                }
                if (v == 'trial') {
                  await _pickTrial(context);
                  return;
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'account',
                  child: Text('アカウント（名前・Google）'),
                ),
                const PopupMenuItem(value: 'promo', child: Text('プロモーションコード')),
                if (services.notices != null)
                  const PopupMenuItem(
                    value: 'feedback',
                    child: Text('フィードバックを送る'),
                  ),
                if (services.purchaseService?.isAvailable == true)
                  const PopupMenuItem(
                    value: 'restore',
                    child: Text('Google Playの購入を復元'),
                  ),
                // どのエリアとも戦える確認用メニューは、開発中だけ出す
                if (kDebugMode)
                  const PopupMenuItem(
                    value: 'trial',
                    child: Text('エリアを選んでバトル（確認用）'),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        const HomeNews(),
        const JourneyBanner(),
        const SizedBox(height: 10),
        const NoticeCard(),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: TsuzuriColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: TsuzuriColors.accent, width: 1.5),
          ),
          child: Row(
            children: [
              const _WalkingHero(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StreamBuilder<PlayerProfile>(
                      stream: services.profiles.watch(),
                      builder: (context, p) => InkWell(
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AccountScreen(),
                          ),
                        ),
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                'Lv${stats.level}  ${(p.data ?? services.profiles.load()).displayName}',
                                overflow: TextOverflow.ellipsis,
                                style: serif(16),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              (p.data ?? services.profiles.load())
                                      .isGoogleLinked
                                  ? Icons.verified_user
                                  : Icons.edit,
                              size: 15,
                              color: TsuzuriColors.inkSoft,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value:
                            progress.exp /
                            PlayerStats.expToNextLevel(stats.level),
                        minHeight: 8,
                        backgroundColor: TsuzuriColors.tint(0xFFEDE3D1),
                        color: TsuzuriColors.exp,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'HP ${stats.maxHp}　攻撃 ${stats.attack}　防御 ${stats.defense}',
                      style: TextStyle(
                        fontSize: 12,
                        color: TsuzuriColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // つづりと連携していれば、近いテストを出す
        const TsuzuriUpcomingCard(),
        const StudyBoostCard(),
        TodayPlanCard(
          onAdventure: () {
            final w = RpgCatalog.world(RpgCatalog.englishWorldId);
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MusicScope(
                  music: MusicDirector.fieldKey(w.id),
                  child: FieldScreen(world: w, progress: progress),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        const AddToHomeHint(),
        AdventureCard(progress: progress),
        const SizedBox(height: 18),
        HomeSections(
          progress: progress,
          examTop: [
            _RealmBanner(
              realm: StudyRealm.sea,
              subtitle: juniorEdition
                  ? '学年・単元ごとに定期テスト対策。船で進み、最後は潜水艦で深海へ'
                  : '単元ごとに文法・単語・熟語をチェック。船で進み、最後は潜水艦で深海へ',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MusicScope(
                    music: 'field_science',
                    child: SeaHomeScreen(personalBooks: services.personalBooks),
                  ),
                ),
              ),
            ),
            if (HomeFeature.sky.openFor(progress) ||
                services.settings.value.allFeatures)
              _RealmBanner(
                realm: StudyRealm.sky,
                feature: HomeFeature.sky,
                subtitle: juniorEdition
                    ? '高校入試レベルの上級者向け。飛行船で雲の上へ、最後はロケットで宇宙へ'
                    : '海よりさらに難しい上級者向け。飛行船で雲の上へ、最後はロケットで宇宙へ',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MusicScope(
                      music: 'field_information',
                      child: SkyHomeScreen(),
                    ),
                  ),
                ),
              ),
          ],
          // 追加コンテンツ：ノートの世界とは別の場所（資格試験）
          rpgTop: [
            // 広い世界を自由に歩く冒険（小中学生版はまだ）
            if (!juniorEdition) ...[
              const ContinentBanner(),
              const SizedBox(height: 10),
            ],
            if (!juniorEdition) const GateBanner(),
          ],
          rpgMap: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ノートの世界', style: serif(16)),
              Text(
                '国をタップすると旅立てます',
                style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
              ),
              const SizedBox(height: 8),
              WorldAtlas(
                progress: progress,
                onOpen: (w) => openWorldField(context, w, progress),
              ),
              const SizedBox(height: 18),
              Text('冒険の行き先をえらぶ', style: serif(16)),
              const SizedBox(height: 8),
              // 横に広い画面でもカードが縦に伸びすぎないよう、高さを決めておく
              LayoutBuilder(
                builder: (context, box) {
                  final cols = max(
                    1,
                    ((box.maxWidth + 12) / (260 + 12)).ceil(),
                  );
                  final w = (box.maxWidth - 12 * (cols - 1)) / cols;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final (i, world) in RpgCatalog.worlds.indexed)
                        SizedBox(
                          width: w,
                          height: 176,
                          child: _WorldCard(
                            world: world,
                            progress: progress,
                            index: i,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// ワールドへ旅立つ（まだ遊べないワールドは、行き方を案内する）
/// ワールド（教科の国）のフィールドを開く。まだ遊べない国なら、開き方を案内する
void openWorldField(
  BuildContext context,
  WorldDef world,
  RpgProgress progress,
) {
  final availability = RpgServices.of(context).unlock
      .availabilityOf(progress, world);
  if (availability == WorldAvailability.playable) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MusicScope(
          music: MusicDirector.fieldKey(world.id),
          child: FieldScreen(world: world, progress: progress),
        ),
      ),
    );
  } else {
    _WorldCard(
      world: world,
      progress: progress,
      index: 0,
    )._showLocked(context, availability);
  }
}

/// 確認用：好きなエリアの敵とすぐに戦う（結果は保存しない）
Future<void> _pickTrial(BuildContext context) async {
  final services = RpgServices.of(context);
  // 教科 →（理科なら系統）→ エリア の順に選ぶ
  Future<T?> choose<T>(String title, List<(String, T)> items) => showDialog<T>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(title),
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            '結果は保存されません。レベルは今のまま戦います。',
            style: TextStyle(fontSize: 12, color: TsuzuriColors.inkSoft),
          ),
        ),
        for (final (label, value) in items)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, value),
            child: Text(label),
          ),
      ],
    ),
  );

  final world = await choose('教科を選ぶ（確認用）', [
    for (final w in RpgCatalog.worlds)
      if (!w.isComingSoon) ('${w.subject}：${w.name}', w),
  ]);
  if (world == null || !context.mounted) return;
  var stages = world.stages;
  if (world.routes.length > 1) {
    final branch = await choose('ルートを選ぶ（確認用）', [
      for (final r in world.routes) (r.name, r.id),
    ]);
    if (branch == null || !context.mounted) return;
    stages = stages.where((s) => s.branch == branch).toList();
  }
  final stage = await choose('エリアを選んでバトル（確認用）', [
    for (final s in stages)
      ('${RpgCatalog.stageLabel(s)}. ${s.name}（${s.grammarTheme}）', s),
  ]);
  if (stage == null || !context.mounted) return;
  final pool = await services.loadStagePool(stage);
  final progress = await services.repository.load();
  if (pool == null || !pool.origin.usableInRpg || !context.mounted) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => BattleScreen(
        world: world,
        stage: stage,
        questions: pool.questions,
        progress: progress,
        trial: true,
        // 確認用でも、エリアの敵は決まった HP なので、科目の習熟で強さを決める
        relativePower: true,
      ),
    ),
  );
}

/// その場で足ぶみしている主人公
class _WalkingHero extends StatefulWidget {
  const _WalkingHero();
  @override
  State<_WalkingHero> createState() => _WalkingHeroState();
}

class _WalkingHeroState extends State<_WalkingHero>
    with SingleTickerProviderStateMixin {
  late final _c = SlowClock(period: const Duration(milliseconds: 900), fps: 12);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _c.follow(context);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 52,
    height: 52,
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(painter: _HeroPainter(_c.value)),
    ),
  );
}

class _HeroPainter extends CustomPainter {
  _HeroPainter(this.walk);
  final double walk;
  @override
  void paint(Canvas canvas, Size size) => paintHero(
    canvas,
    size.width,
    facing: Facing.down,
    walk: walk,
    moving: true,
  );
  @override
  bool shouldRepaint(_HeroPainter old) => old.walk != walk;
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({
    required this.world,
    required this.progress,
    required this.index,
  });

  final WorldDef world;
  final RpgProgress progress;
  final int index;

  @override
  Widget build(BuildContext context) {
    final services = RpgServices.of(context);
    final availability = services.unlock.availabilityOf(progress, world);
    final playable = availability == WorldAvailability.playable;
    final color = _subjectColors[world.id] ?? TsuzuriColors.accent;
    final cleared = world.stages
        .where((s) => progress.clearedStageIds.contains(s.id))
        .length;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + index * 80),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Transform.translate(
        offset: Offset(0, (1 - v) * 30),
        child: Opacity(opacity: v.clamp(0, 1), child: child),
      ),
      child: Material(
        color: playable ? TsuzuriColors.card : TsuzuriColors.tint(0xFFF1ECE3),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => openWorldField(context, world, progress),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: playable ? color : TsuzuriColors.tint(0xFFD8CFC0),
                width: playable ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.all(12),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: (playable ? color : Colors.grey).withValues(
                          alpha: 0.15,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _subjectIcons[world.id],
                        color: playable ? color : Colors.grey,
                        size: 26,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      world.subject,
                      style: TextStyle(
                        fontSize: 12,
                        color: playable ? color : Colors.grey,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      world.name,
                      style: serif(
                        16,
                        color: playable
                            ? TsuzuriColors.ink
                            : Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (playable) ...[
                      // エリア数が多い（数学は90）ので、★は数とバーで表す
                      Text.rich(
                        TextSpan(
                          text: '★ $cleared / ${world.stages.length}',
                          children: [
                            // むずかしいモードでクリアした数（絵文字のかわりに王冠のアイコン）
                            if (BattleDifficulty.hardClears(
                                  progress,
                                  world.stages,
                                ) >
                                0) ...[
                              const TextSpan(text: '  '),
                              const WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(
                                  Icons.workspace_premium,
                                  size: 14,
                                  color: Color(0xFFB8860B),
                                ),
                              ),
                              TextSpan(
                                text:
                                    ' ${BattleDifficulty.hardClears(progress, world.stages)}',
                              ),
                            ],
                          ],
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB8860B),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: world.stages.isEmpty
                              ? 0
                              : cleared / world.stages.length,
                          minHeight: 5,
                          backgroundColor: TsuzuriColors.gridLine,
                          color: const Color(0xFFE0A800),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '冒険する →',
                        style: TextStyle(
                          fontSize: 12,
                          color: color,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ] else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.grey.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          switch (availability) {
                            WorldAvailability.ownedComingSoon => '解放済み・準備中',
                            WorldAvailability.purchasable
                                when !world.isComingSoon &&
                                    !RpgServices.of(context)
                                        .unlock
                                        .allowPurchase =>
                              '有料・コードで解放（${world.stages.length}エリア）',
                            WorldAvailability.purchasable
                                when !world.isComingSoon =>
                              'Google Playで購入（${world.stages.length}エリア）',
                            _ => '準備中',
                          },
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                  ],
                ),
                if (!playable)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Transform.rotate(
                      angle: -pi / 16,
                      child: Icon(
                        availability == WorldAvailability.ownedComingSoon
                            ? Icons.lock_open
                            : Icons.lock,
                        color: Colors.grey,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showLocked(
    BuildContext context,
    WorldAvailability availability,
  ) async {
    final services = RpgServices.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (availability == WorldAvailability.ownedComingSoon) {
      messenger.showSnackBar(
        const SnackBar(content: Text('解放済みです。公開されたら遊べるようになります。')),
      );
      return;
    }
    final purchasable = availability == WorldAvailability.purchasable;

    if (purchasable && services.unlock.allowPurchase) {
      final billing = services.purchaseService;
      if (billing == null) return;
      if (!billing.isSignedIn) {
        final goAccount = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            icon: const Icon(Icons.account_circle, size: 36),
            title: const Text('Google ログインが必要です'),
            content: const Text(
              '購入したワールドをあなたのアカウントに結びつけるため、'
              '購入前に Google ログインしてください。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('とじる'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('アカウントを開く'),
              ),
            ],
          ),
        );
        if (goAccount == true && context.mounted) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
          );
        }
        return;
      }
    }

    if (purchasable && !services.unlock.allowPurchase) {
      final useCode = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: Icon(_subjectIcons[world.id], size: 36),
          title: Text('${world.name}はロックされています'),
          content: Text(
            '${world.subject}のワールド（${world.stages.length}エリア）は有料です。\n'
            '購入はまだ準備中です。\n\n'
            'プロモーションコードを持っている人は、コードを入力すると受け取れます。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('とじる'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(c, true),
              icon: const Icon(Icons.card_giftcard),
              label: const Text('コードを入力'),
            ),
          ],
        ),
      );
      if (useCode == true && context.mounted) {
        await showPromoCodeDialog(context);
      }
      return;
    }
    final playPrice = purchasable
        ? await services.purchaseService?.priceForWorld(world.id)
        : null;
    if (!context.mounted) return;

    final buy = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(_subjectIcons[world.id], size: 36),
        title: Text(
          purchasable ? '${world.name}を解放しますか？' : '${world.name}は準備中です',
        ),
        content: Text(
          purchasable
              ? '${world.subject}のワールドを解放します。\n価格：${playPrice ?? 'Google Playで表示される価格'}（買い切り・1回のみ）\n\nGoogle Playの購入画面で決済します.'
              : '公開までもうしばらくお待ちください。\n予定価格：¥${world.priceYen}（買い切り）',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(purchasable ? 'やめる' : 'とじる'),
          ),
          if (purchasable)
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Google Playで購入'),
            ),
        ],
      ),
    );
    if (buy != true) return;
    final outcome = await services.unlock.purchase(world);
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          PurchaseOutcome.success => '${world.name}を解放しました！',
          PurchaseOutcome.cancelled => '購入をキャンセルしました',
          PurchaseOutcome.alreadyOwned => 'すでに解放済みです',
          PurchaseOutcome.notPurchasable => '現在は購入できません',
        }),
      ),
    );
  }
}

/// 定期テストの海・模擬試験の空への入口
class _RealmBanner extends StatelessWidget {
  const _RealmBanner({
    required this.realm,
    required this.subtitle,
    required this.onTap,
    this.feature,
  });

  /// NEW を消す機能（いつも出ている海は null）
  final HomeFeature? feature;
  final StudyRealm realm;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(16),
      color: realm.paper,
      child: InkWell(
        key: ValueKey('home-feature-${feature?.name ?? realm.name}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          if (feature != null) {
            RpgServices.of(context).homeFeatures.markSeen(feature!);
          }
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: realm.ink, width: 1.5),
          ),
          child: Row(
            children: [
              Icon(realm.icon, size: 36, color: realm.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      realm.purpose,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: realm.ink,
                      ),
                    ),
                    Text(realm.title, style: serif(18, color: realm.ink)),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: TsuzuriColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: realm.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// ホームの上の、時間で変わる景色の帯。主人公が歩いて旅をしている
