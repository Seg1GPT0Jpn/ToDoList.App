import 'package:flame/components.dart' show Vector2;
import 'package:flutter/material.dart';

/// 画面のスティック（ドラッグした向きと強さで歩く。いっぱいに倒すと走る）
class MoveStick extends StatefulWidget {
  const MoveStick({super.key, required this.onChanged});
  final void Function(Vector2 v) onChanged;

  @override
  State<MoveStick> createState() => _StickState();
}

class _StickState extends State<MoveStick> {
  static const _r = 56.0;
  Offset _knob = Offset.zero;

  void _set(Offset local) {
    var d = local - const Offset(_r, _r);
    if (d.distance > _r) d = d / d.distance * _r;
    setState(() => _knob = d);
    final v = Vector2(d.dx / _r, d.dy / _r);
    // 少しだけ動かしたときは止まる
    widget.onChanged(v.length < 0.18 ? Vector2.zero() : v);
  }

  void _end() {
    setState(() => _knob = Offset.zero);
    widget.onChanged(Vector2.zero());
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onPanStart: (d) => _set(d.localPosition),
    onPanUpdate: (d) => _set(d.localPosition),
    onPanEnd: (_) => _end(),
    onPanCancel: _end,
    child: SizedBox.square(
      dimension: _r * 2,
      child: CustomPaint(painter: _StickPainter(_knob, _r)),
    ),
  );
}

class _StickPainter extends CustomPainter {
  _StickPainter(this.knob, this.r);
  final Offset knob;
  final double r;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(r, r);
    canvas.drawCircle(c, r, Paint()..color = const Color(0x55000000));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = const Color(0x88FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      c + knob,
      r * 0.42,
      Paint()..color = const Color(0xCCFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_StickPainter old) => old.knob != knob;
}
