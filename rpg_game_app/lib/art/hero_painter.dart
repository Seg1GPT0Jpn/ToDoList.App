import 'dart:math';
import 'dart:ui';

import 'shaded_canvas.dart';

/// 主人公の向き
enum Facing { down, up, left, right }

/// 人の見た目（主人公・町の人で色や髪型を変える）
class HeroLook {
  const HeroLook({
    this.coat = const Color(0xFF6D4C41),
    this.coatDark = const Color(0xFF4E342E),
    this.pants = const Color(0xFF3E4A5C),
    this.skin = const Color(0xFFF5DCC0),
    this.hair = const Color(0xFF3B2A22),
    this.scarf = const Color(0xFFC0504D),
    this.boots = const Color(0xFF4A3426),
    this.pencil = true,
    this.longHair = false,
    this.robe = false,
  });

  final Color coat, coatDark, pants, skin, hair, scarf, boots;

  /// えんぴつを持つ（主人公）
  final bool pencil;
  final bool longHair;

  /// すその長い服（町の人）
  final bool robe;

  static const hero = HeroLook();

  /// 町の人：服の色 [color] から、髪型や肌の色を決める
  factory HeroLook.villager(int color) {
    final c = Color(color);
    final k = color.hashCode;
    const hairs = [
      Color(0xFF3B2A22),
      Color(0xFF6B4A2E),
      Color(0xFF2A2A30),
      Color(0xFFA0703E),
      Color(0xFFD8C6A0),
    ];
    const skins = [Color(0xFFF5DCC0), Color(0xFFE8C4A0), Color(0xFFD6A982)];
    return HeroLook(
      coat: c,
      coatDark: Color.lerp(c, const Color(0xFF1A1420), 0.35)!,
      pants: Color.lerp(c, const Color(0xFF2A2A34), 0.6)!,
      skin: skins[k % skins.length],
      hair: hairs[(k ~/ 3) % hairs.length],
      scarf: Color.lerp(c, const Color(0xFFFFF4E0), 0.55)!,
      pencil: false,
      longHair: k.isEven,
      robe: k % 3 == 0,
    );
  }
}

/// 主人公（えんぴつの杖を持った見習い冒険者）を描く。
///
/// [size] の正方形に収まるように描く（足もとが y ≒ 0.93）。[walk] は歩行アニメの位相、
/// [moving] が false のときは立ち姿。服や顔は光と影のある塗りで描く。
void paintHero(
  Canvas rawCanvas,
  double size, {
  Facing facing = Facing.down,
  double walk = 0,
  bool moving = false,
  HeroLook look = HeroLook.hero,
}) {
  final canvas = ShadedCanvas(rawCanvas, strength: 0.9);
  final s = size;
  final swing = moving ? sin(walk * 2 * pi) : 0.0;
  final bob = moving ? (sin(walk * 4 * pi).abs() * s * 0.03) : 0.0;
  final side = facing == Facing.left || facing == Facing.right;
  final dir = facing == Facing.left ? -1.0 : 1.0;
  Paint fill(Color c) => Paint()..color = c;
  final line = Paint()
    ..color = const Color(0xFF2A2230)
    ..style = PaintingStyle.stroke
    ..strokeWidth = s * 0.022
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  // 足もとのやわらかい影（光と影の塗りをかけない）
  rawCanvas.drawOval(
    Rect.fromCenter(
      center: Offset(s * 0.5, s * 0.93),
      width: s * 0.46,
      height: s * 0.11,
    ),
    Paint()
      ..color = const Color(0x40000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.025),
  );

  canvas.save();
  canvas.translate(0, -bob);

  // ---- 足（ズボンとブーツ） ----
  for (final k in [-1.0, 1.0]) {
    final dx = side ? swing * k * s * 0.07 : 0.0;
    final lift = side ? 0.0 : max(0.0, swing * k) * s * 0.04;
    final x = s * 0.5 + (side ? k * s * 0.03 : k * s * 0.075) + dx;
    final leg = Rect.fromLTWH(x - s * 0.05, s * 0.66, s * 0.1, s * 0.2 - lift);
    canvas.drawRRect(
      RRect.fromRectAndRadius(leg, Radius.circular(s * 0.03)),
      fill(look.pants),
    );
    final boot = Rect.fromLTWH(
      x - s * 0.06 + (side ? dir * s * 0.015 : 0),
      leg.bottom - s * 0.07,
      s * 0.12 + (side ? s * 0.02 : 0),
      s * 0.08,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boot, Radius.circular(s * 0.03)),
      fill(look.boots),
    );
  }

  // ---- えんぴつの杖 ----
  void staff() {
    if (!look.pencil) return;
    final hx = side
        ? s * 0.5 + dir * s * 0.18
        : (facing == Facing.up ? s * 0.25 : s * 0.77);
    canvas.save();
    canvas.translate(hx, s * 0.62 + swing * s * 0.015);
    canvas.rotate(side ? dir * 0.25 : (facing == Facing.up ? -0.2 : 0.2));
    final body = Rect.fromLTWH(-s * 0.03, -s * 0.42, s * 0.06, s * 0.44);
    canvas.drawRect(body, fill(const Color(0xFFF2C94C)));
    // 六角形の面の線
    canvas.drawLine(
      Offset(0, body.top + s * 0.06),
      Offset(0, body.bottom - s * 0.02),
      Paint()
        ..color = const Color(0x66B07A1E)
        ..strokeWidth = s * 0.01,
    );
    // 金具と消しゴム
    canvas.drawRect(
      Rect.fromLTWH(-s * 0.032, body.top - s * 0.025, s * 0.064, s * 0.03),
      fill(const Color(0xFFC9CED6)),
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(-s * 0.03, body.top - s * 0.075, s * 0.06, s * 0.05),
        topLeft: Radius.circular(s * 0.02),
        topRight: Radius.circular(s * 0.02),
      ),
      fill(const Color(0xFFE8A0A8)),
    );
    final tip = Path()
      ..moveTo(-s * 0.03, body.bottom)
      ..lineTo(s * 0.03, body.bottom)
      ..lineTo(0, body.bottom + s * 0.07)
      ..close();
    canvas.drawPath(tip, fill(const Color(0xFFEBD2AA)));
    canvas.drawCircle(
      Offset(0, body.bottom + s * 0.06),
      s * 0.012,
      fill(const Color(0xFF3A3340)),
    );
    canvas.restore();
  }

  if (_behind(facing)) staff();

  // ---- 体（コート） ----
  final torso = Path();
  final top = s * 0.42, bottom = look.robe ? s * 0.82 : s * 0.72;
  final hw = side ? s * 0.13 : s * 0.17;
  torso
    ..moveTo(s * 0.5 - hw * 0.8, top)
    ..quadraticBezierTo(s * 0.5, top - s * 0.02, s * 0.5 + hw * 0.8, top)
    ..lineTo(s * 0.5 + hw * (look.robe ? 1.25 : 1.05), bottom)
    ..quadraticBezierTo(
      s * 0.5,
      bottom + s * 0.03,
      s * 0.5 - hw * (look.robe ? 1.25 : 1.05),
      bottom,
    )
    ..close();
  canvas.drawPath(torso, fill(look.coat));
  canvas.drawPath(torso, line);
  if (facing == Facing.down) {
    // 前あわせ・ボタン・ベルト
    canvas.drawLine(
      Offset(s * 0.5, top + s * 0.03),
      Offset(s * 0.5, bottom - s * 0.01),
      Paint()
        ..color = look.coatDark
        ..strokeWidth = s * 0.015,
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(s * 0.52, top + s * (0.07 + i * 0.07)),
        s * 0.012,
        fill(const Color(0xFFE4C27A)),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(s * 0.5 - hw, s * 0.6, hw * 2, s * 0.035),
      fill(const Color(0xFF3A2A20)),
    );
    canvas.drawRect(
      Rect.fromLTWH(s * 0.48, s * 0.598, s * 0.04, s * 0.04),
      fill(const Color(0xFFE4C27A)),
    );
  }
  // かばん（主人公だけ、背中か腰に）
  if (look.pencil) {
    final bag = facing == Facing.up
        ? Rect.fromCenter(
            center: Offset(s * 0.5, s * 0.55),
            width: s * 0.22,
            height: s * 0.17,
          )
        : Rect.fromCenter(
            center: Offset(side ? s * 0.5 - dir * s * 0.1 : s * 0.32, s * 0.64),
            width: s * 0.12,
            height: s * 0.1,
          );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bag, Radius.circular(s * 0.03)),
      fill(const Color(0xFF8A5A34)),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bag, Radius.circular(s * 0.03)),
      line,
    );
  }

  // ---- 腕 ----
  for (final k in [-1.0, 1.0]) {
    if (side && k == dir) continue; // 横向きは手前の腕だけ
    final ax = side ? s * 0.5 : s * 0.5 + k * hw * 1.05;
    final a = side ? swing * 0.5 : swing * k * 0.25;
    canvas.save();
    canvas.translate(ax, top + s * 0.03);
    canvas.rotate(a + (side ? 0 : k * 0.08));
    final arm = Rect.fromLTWH(-s * 0.04, 0, s * 0.08, s * 0.22);
    canvas.drawRRect(
      RRect.fromRectAndRadius(arm, Radius.circular(s * 0.04)),
      fill(look.coat),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(arm, Radius.circular(s * 0.04)),
      line,
    );
    canvas.drawCircle(Offset(0, arm.bottom), s * 0.035, fill(look.skin));
    canvas.restore();
  }

  // ---- マフラー ----
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(s * 0.5 - hw * 0.85, top - s * 0.025, hw * 1.7, s * 0.06),
      Radius.circular(s * 0.03),
    ),
    fill(look.scarf),
  );
  if (facing != Facing.up) {
    final tx = side ? s * 0.5 - dir * s * 0.07 : s * 0.42;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          tx,
          top + s * 0.02,
          s * 0.055,
          s * 0.12 + swing * s * 0.015,
        ),
        Radius.circular(s * 0.025),
      ),
      fill(look.scarf),
    );
  }

  // ---- 頭 ----
  final head = Offset(s * 0.5 + (side ? dir * s * 0.01 : 0), s * 0.28);
  final r = s * 0.155;
  // 首
  canvas.drawRect(
    Rect.fromCenter(
      center: Offset(s * 0.5, top - s * 0.02),
      width: s * 0.07,
      height: s * 0.06,
    ),
    fill(look.skin),
  );
  // 後ろ髪（長い髪）
  if (look.longHair) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: head.translate(0, r * 0.55),
          width: r * 2.05,
          height: r * 1.7,
        ),
        Radius.circular(r * 0.6),
      ),
      fill(look.hair),
    );
  }
  final face = Rect.fromCenter(
    center: head,
    width: r * (side ? 1.85 : 2),
    height: r * 2.1,
  );
  canvas.drawOval(face, fill(look.skin));
  canvas.drawOval(face, line);
  // 耳（横向き）
  if (side) {
    canvas.drawOval(
      Rect.fromCenter(
        center: head.translate(-dir * r * 0.15, r * 0.1),
        width: r * 0.35,
        height: r * 0.5,
      ),
      fill(look.skin),
    );
  }
  // 髪
  final hairPath = Path();
  final hb = Rect.fromCenter(
    center: head.translate(0, -r * 0.12),
    width: r * 2.2,
    height: r * 2.05,
  );
  switch (facing) {
    case Facing.up:
      hairPath.addOval(hb);
    case Facing.down:
      hairPath
        ..addArc(hb, pi, pi)
        ..quadraticBezierTo(
          head.dx + r * 0.6,
          head.dy - r * 0.15,
          head.dx + r * 0.1,
          head.dy - r * 0.35,
        )
        ..quadraticBezierTo(
          head.dx - r * 0.4,
          head.dy - r * 0.1,
          hb.left + r * 0.05,
          head.dy - r * 0.05,
        )
        ..close();
    case Facing.left:
    case Facing.right:
      hairPath
        ..addArc(hb, pi * 0.95, pi * 1.1)
        ..lineTo(head.dx - dir * r * 0.95, head.dy + r * 0.45)
        ..close();
  }
  canvas.drawPath(hairPath, fill(look.hair));
  canvas.drawPath(hairPath, line);
  // 髪のつや
  rawCanvas.drawArc(
    Rect.fromCenter(
      center: head.translate(-r * 0.2, -r * 0.45),
      width: r * 1.1,
      height: r * 0.7,
    ),
    pi * 1.1,
    pi * 0.5,
    false,
    Paint()
      ..color = const Color(0x55FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.018
      ..strokeCap = StrokeCap.round,
  );
  // アホ毛
  canvas.drawLine(
    Offset(head.dx - r * 0.05, hb.top + r * 0.05),
    Offset(head.dx + r * 0.3, hb.top - r * 0.3),
    line..color = look.hair,
  );

  // ---- 顔 ----
  void eye(Offset o) {
    rawCanvas.drawOval(
      Rect.fromCenter(center: o, width: r * 0.32, height: r * 0.42),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    rawCanvas.drawOval(
      Rect.fromCenter(
        center: o.translate(side ? dir * r * 0.04 : 0, r * 0.03),
        width: r * 0.24,
        height: r * 0.34,
      ),
      Paint()
        ..shader = Gradient.linear(
          o.translate(0, -r * 0.15),
          o.translate(0, r * 0.18),
          [const Color(0xFF2A1E18), const Color(0xFF7A5234)],
        ),
    );
    rawCanvas.drawCircle(
      o.translate(-r * 0.05, -r * 0.07),
      r * 0.06,
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  switch (facing) {
    case Facing.down:
      eye(head.translate(-r * 0.38, r * 0.18));
      eye(head.translate(r * 0.38, r * 0.18));
      for (final k in [-1.0, 1.0]) {
        rawCanvas.drawCircle(
          head.translate(k * r * 0.62, r * 0.52),
          r * 0.15,
          Paint()
            ..color = const Color(0x40E57373)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08),
        );
      }
      rawCanvas.drawArc(
        Rect.fromCenter(
          center: head.translate(0, r * 0.58),
          width: r * 0.3,
          height: r * 0.16,
        ),
        0.2,
        pi - 0.4,
        false,
        Paint()
          ..color = const Color(0xFF8A4A3A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.012
          ..strokeCap = StrokeCap.round,
      );
    case Facing.left:
    case Facing.right:
      eye(head.translate(dir * r * 0.5, r * 0.18));
    case Facing.up:
      break;
  }

  if (!_behind(facing)) staff();
  canvas.restore();
}

bool _behind(Facing f) => f == Facing.up;
