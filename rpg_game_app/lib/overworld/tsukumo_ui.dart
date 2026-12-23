import 'dart:math';

import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/services.dart';
import '../art/enemy_painter.dart';

/// つくも（仲間の魔物）を描く。進化すると、まわりに光のオーラが出る
void paintTsukumo(
  Canvas canvas,
  double size,
  String look,
  int? color,
  int form,
  double t,
) {
  if (form >= 1) {
    final c = Offset(size / 2, size * 0.55);
    final pulse = 0.85 + sin(t * 2.4) * 0.15;
    canvas.drawCircle(
      c,
      size * 0.46 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: form >= 2
              ? const [Color(0xCCFFE27A), Color(0x88FF8AD8), Color(0x00FF8AD8)]
              : const [Color(0xB0FFF1B0), Color(0x55FFD36A), Color(0x00FFD36A)],
        ).createShader(Rect.fromCircle(center: c, radius: size * 0.46)),
    );
    // きらめく粒
    final n = form >= 2 ? 7 : 4;
    for (var i = 0; i < n; i++) {
      final a = t * 0.8 + i * 2 * pi / n;
      final p = c + Offset(cos(a) * size * 0.38, sin(a) * size * 0.3);
      final tw = (sin(t * 3 + i * 1.7) + 1) / 2;
      canvas.drawCircle(
        p,
        size * 0.018 * (0.6 + tw),
        Paint()..color = Color.fromRGBO(255, 250, 220, 0.4 + tw * 0.5),
      );
    }
  }
  // 進化すると少し大きくなる
  final scale = 1 + form * 0.08;
  canvas.save();
  canvas.translate(size / 2, size * 0.92);
  canvas.scale(scale);
  canvas.translate(-size / 2, -size * 0.92);
  paintEnemy(canvas, size, look, t, color: color);
  canvas.restore();
  if (form >= 2) {
    // 2回進化した印の冠
    final cx = size / 2, y = size * 0.08;
    final crown = Path()
      ..moveTo(cx - size * 0.09, y + size * 0.07)
      ..lineTo(cx - size * 0.09, y + size * 0.01)
      ..lineTo(cx - size * 0.045, y + size * 0.045)
      ..lineTo(cx, y - size * 0.01)
      ..lineTo(cx + size * 0.045, y + size * 0.045)
      ..lineTo(cx + size * 0.09, y + size * 0.01)
      ..lineTo(cx + size * 0.09, y + size * 0.07)
      ..close();
    canvas.drawPath(
      crown,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFFFF1A8), Color(0xFFE0A42A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ).createShader(crown.getBounds()),
    );
  }
}

/// つくもの絵（ゆっくり動く）
class TsukumoPortrait extends StatefulWidget {
  const TsukumoPortrait({
    super.key,
    required this.look,
    this.color,
    this.form = 0,
    this.size = 96,
    this.animate = true,
  });

  final String look;
  final int? color;
  final int form;
  final double size;
  final bool animate;

  @override
  State<TsukumoPortrait> createState() => _TsukumoPortraitState();
}

class _TsukumoPortraitState extends State<TsukumoPortrait>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => CustomPaint(
        painter: _TsukumoPainter(
          widget.look,
          widget.color,
          widget.form,
          _c.value * 60,
        ),
      ),
    ),
  );
}

class _TsukumoPainter extends CustomPainter {
  _TsukumoPainter(this.look, this.color, this.form, this.t);
  final String look;
  final int? color;
  final int form;
  final double t;

  @override
  void paint(Canvas canvas, Size size) =>
      paintTsukumo(canvas, size.shortestSide, look, color, form, t);

  @override
  bool shouldRepaint(_TsukumoPainter old) =>
      old.t != t || old.look != look || old.form != form;
}

const _panel = Color(0xF2201C2A);
const _gold = Color(0xFFF2C94C);

/// 「仲間になりたそうに見ている」：仲間にするなら true
Future<bool> showBefriendDialog(
  BuildContext context,
  EnemyDef enemy, {
  required bool full,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      backgroundColor: _panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TsukumoPortrait(look: enemy.look, color: enemy.color, size: 120),
            const SizedBox(height: 8),
            Text(
              '${enemy.name}が\n仲間になりたそうに こちらを見ている！',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            if (full) ...[
              const SizedBox(height: 8),
              const Text(
                'でも、仲間の箱がいっぱい（30体）だ。\nつくもの画面で、だれかとわかれると入れられる。',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const ValueKey('tk-no'),
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(
                    full ? 'とじる' : 'やめておく',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
                if (!full)
                  FilledButton(
                    key: const ValueKey('tk-yes'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: Colors.black87,
                    ),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('仲間にする'),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return ok ?? false;
}

/// レベルが上がった・進化したことを知らせる
Future<void> showGrowthDialog(
  BuildContext context,
  List<TsukumoGrowth> growth,
) async {
  final up = growth.where((g) => g.leveledUp).toList();
  if (up.isEmpty) return;
  final evolved = up.where((g) => g.evolved).toList();
  if (evolved.isEmpty) {
    // レベルが上がっただけなら、短く知らせる
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          up
              .map((g) => '${g.after.displayName}はLv${g.after.level}になった！')
              .join('\n'),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
    return;
  }
  for (final g in evolved) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'おや…？',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 8),
              TsukumoPortrait(
                look: g.after.look,
                color: g.after.color,
                form: g.after.form,
                size: 140,
              ),
              const SizedBox(height: 8),
              Text(
                '${g.before.displayName}は\n${g.after.displayName}に進化した！',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _gold,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                g.after.effectText,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const ValueKey('tk-evolved-ok'),
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: Colors.black87,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('やったね！'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// つくもの画面：連れていく3体を選ぶ・育ち具合を見る
class TsukumoScreen extends StatefulWidget {
  const TsukumoScreen({super.key});

  @override
  State<TsukumoScreen> createState() => _TsukumoScreenState();
}

class _TsukumoScreenState extends State<TsukumoScreen> {
  RpgProgress? _p;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_p == null) _load();
  }

  Future<void> _load() async {
    final p = await RpgServices.of(context).repository.load();
    if (mounted) setState(() => _p = p);
  }

  Future<void> _save(RpgProgress p) async {
    setState(() => _p = p);
    await RpgServices.of(context).repository.save(p);
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      backgroundColor: const Color(0xFF15131C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF15131C),
        foregroundColor: Colors.white,
        title: const Text('つくも（仲間の魔物）'),
      ),
      body: p == null
          ? const Center(child: CircularProgressIndicator())
          : _body(p),
    );
  }

  Widget _body(RpgProgress p) {
    final all = TsukumoBox.all(p);
    final party = TsukumoBox.party(p);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '連れているつくも',
          style: TextStyle(color: _gold, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'バトルで力を貸してくれる（最大3体）。道の魔物に勝つと、経験値をもらって育ち、Lv10とLv25で進化する。',
          style: TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < TsukumoBox.partySize; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: i < party.length
                      ? AspectRatio(
                          aspectRatio: 0.78,
                          child: _Card(
                            key: ValueKey('tk-party-${party[i].id}'),
                            t: party[i],
                            inParty: true,
                            onTap: () => _detail(party[i]),
                          ),
                        )
                      : const _EmptySlot(),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '仲間の箱（${all.length}/${TsukumoBox.capacity}）',
          style: const TextStyle(color: _gold, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (all.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'まだ仲間はいない。\nツヅリ大陸の道で魔物に勝つと、仲間になりたがることがある。',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white60, height: 1.6),
            ),
          )
        else
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.78,
            children: [
              for (final t in all)
                _Card(
                  key: ValueKey('tk-box-${t.id}'),
                  t: t,
                  inParty: p.tsukumoParty.contains(t.id),
                  onTap: () => _detail(t),
                ),
            ],
          ),
      ],
    );
  }

  Future<void> _detail(Tsukumo t) async {
    final p = _p!;
    final inParty = p.tsukumoParty.contains(t.id);
    final full = TsukumoBox.party(p).length >= TsukumoBox.partySize;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _panel,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TsukumoPortrait(
              look: t.look,
              color: t.color,
              form: t.form,
              size: 140,
            ),
            Text(
              t.displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Lv${t.level}　得意：${t.role.label}',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            _ExpBar(t: t),
            const SizedBox(height: 8),
            Text(t.effectText, style: const TextStyle(color: _gold)),
            if (t.form < 2) ...[
              const SizedBox(height: 4),
              Text(
                'Lv${Tsukumo.evolveLevels[t.form]}で進化する',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  key: const ValueKey('tk-release'),
                  onPressed: () => Navigator.pop(ctx, 'release'),
                  child: const Text(
                    'わかれる',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  key: const ValueKey('tk-toggle'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _gold,
                    foregroundColor: Colors.black87,
                  ),
                  onPressed: !inParty && full
                      ? null
                      : () => Navigator.pop(ctx, 'toggle'),
                  child: Text(inParty ? 'はずす' : (full ? '3体まで' : '連れていく')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'toggle') {
      await _save(TsukumoBox.toggleParty(_p!, t.id));
    } else if (action == 'release') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${t.displayName}とわかれる？'),
          content: const Text('わかれると、もうもどってこない。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('やめる'),
            ),
            TextButton(
              key: const ValueKey('tk-release-ok'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('わかれる'),
            ),
          ],
        ),
      );
      if (ok ?? false) await _save(TsukumoBox.release(_p!, t.id));
    }
  }
}

class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.t,
    required this.inParty,
    required this.onTap,
  });

  final Tsukumo t;
  final bool inParty;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFF25212F),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: inParty ? _gold : const Color(0xFF3A3448),
        width: inParty ? 2 : 1,
      ),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            Expanded(
              child: FittedBox(
                child: TsukumoPortrait(
                  look: t.look,
                  color: t.color,
                  form: t.form,
                  size: 80,
                  animate: false,
                ),
              ),
            ),
            Text(
              t.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            Text(
              'Lv${t.level}　${t.role.label}',
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 0.78,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF3A3448)),
      ),
      child: const Center(
        child: Text('あき', style: TextStyle(color: Colors.white38)),
      ),
    ),
  );
}

class _ExpBar extends StatelessWidget {
  const _ExpBar({required this.t});
  final Tsukumo t;

  @override
  Widget build(BuildContext context) {
    final max = t.level >= Tsukumo.maxLevel;
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: max ? 1 : t.exp / t.expToNext,
            minHeight: 8,
            backgroundColor: const Color(0xFF3A3448),
            color: const Color(0xFF7FD1FF),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          max ? 'レベルは最大' : '次のレベルまで ${t.expToNext - t.exp}',
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    );
  }
}
