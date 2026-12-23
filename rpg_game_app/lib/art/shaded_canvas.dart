import 'dart:typed_data';
import 'dart:ui';

/// 平らな色の図形に、自動で光と影をつけるキャンバス。
///
/// 単色で塗る図形（円・四角・道など）を、左上から光が当たったような
/// 立体的なグラデーションに置きかえる。黒い輪郭線は細く、やわらかくする。
/// 魔物・主人公・町の人を、手で描き直さずにリアル寄りの見た目にするために使う。
class ShadedCanvas implements Canvas {
  ShadedCanvas(this._c, {this.strength = 1});

  final Canvas _c;

  /// 光と影の強さ（0 で元のまま）
  final double strength;

  static Color _shift(Color c, double t) {
    // t > 0 で明るく、t < 0 で暗く（暗いほうは少し青みを足して、自然な影の色に）
    if (t >= 0) return Color.lerp(c, const Color(0xFFFFFBF0), t)!;
    return Color.lerp(c, const Color(0xFF14122A), -t)!;
  }

  Paint _shade(Paint p, Rect b) {
    if (strength <= 0 ||
        p.shader != null ||
        p.style != PaintingStyle.fill ||
        p.blendMode != BlendMode.srcOver ||
        p.maskFilter != null) {
      return p;
    }
    final c = p.color;
    if (c.a < 0.05 || b.isEmpty || !b.isFinite) return p;
    final dark = c.r + c.g + c.b < 0.25;
    final hi = (dark ? 0.32 : 0.42) * strength;
    final lo = (dark ? 0.2 : 0.42) * strength;
    final r = (b.width > b.height ? b.width : b.height) * 0.9;
    return Paint()
      ..isAntiAlias = p.isAntiAlias
      ..colorFilter = p.colorFilter
      ..shader = Gradient.radial(
        Offset(b.left + b.width * 0.34, b.top + b.height * 0.28),
        r,
        [_shift(c, hi), c, _shift(c, -lo * 0.6), _shift(c, -lo)],
        const [0, 0.38, 0.75, 1],
      );
  }

  Paint _line(Paint p) {
    if (strength <= 0 || p.shader != null) return p;
    final c = p.color;
    // 黒っぽい輪郭線だけ、細く・うすく
    if (c.r + c.g + c.b > 0.6) return p;
    return Paint()
      ..color = c.withValues(alpha: c.a * (1 - 0.45 * strength))
      ..style = p.style
      ..strokeWidth = p.strokeWidth * (1 - 0.3 * strength)
      ..strokeCap = p.strokeCap
      ..strokeJoin = p.strokeJoin
      ..isAntiAlias = p.isAntiAlias
      ..blendMode = p.blendMode
      ..maskFilter = p.maskFilter;
  }

  Paint _any(Paint p, Rect b) =>
      p.style == PaintingStyle.stroke ? _line(p) : _shade(p, b);

  // ---- 描くもの（光と影をつける） ----

  @override
  void drawRect(Rect rect, Paint paint) => _c.drawRect(rect, _any(paint, rect));

  @override
  void drawRRect(RRect rrect, Paint paint) =>
      _c.drawRRect(rrect, _any(paint, rrect.outerRect));

  @override
  void drawDRRect(RRect outer, RRect inner, Paint paint) =>
      _c.drawDRRect(outer, inner, _any(paint, outer.outerRect));

  @override
  void drawOval(Rect rect, Paint paint) => _c.drawOval(rect, _any(paint, rect));

  @override
  void drawCircle(Offset c, double radius, Paint paint) => _c.drawCircle(
    c,
    radius,
    _any(paint, Rect.fromCircle(center: c, radius: radius)),
  );

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) => _c.drawArc(rect, startAngle, sweepAngle, useCenter, _any(paint, rect));

  @override
  void drawPath(Path path, Paint paint) =>
      _c.drawPath(path, _any(paint, path.getBounds()));

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) =>
      _c.drawLine(p1, p2, _line(paint));

  @override
  void drawPoints(PointMode pointMode, List<Offset> points, Paint paint) =>
      _c.drawPoints(pointMode, points, _line(paint));

  @override
  void drawRawPoints(PointMode pointMode, Float32List points, Paint paint) =>
      _c.drawRawPoints(pointMode, points, _line(paint));

  @override
  void drawRSuperellipse(RSuperellipse rse, Paint paint) =>
      _c.drawRSuperellipse(rse, _any(paint, rse.outerRect));

  // ---- そのまま渡すもの ----

  @override
  void save() => _c.save();

  @override
  void saveLayer(Rect? bounds, Paint paint) => _c.saveLayer(bounds, paint);

  @override
  void restore() => _c.restore();

  @override
  void restoreToCount(int count) => _c.restoreToCount(count);

  @override
  int getSaveCount() => _c.getSaveCount();

  @override
  void translate(double dx, double dy) => _c.translate(dx, dy);

  @override
  void scale(double sx, [double? sy]) => _c.scale(sx, sy);

  @override
  void rotate(double radians) => _c.rotate(radians);

  @override
  void skew(double sx, double sy) => _c.skew(sx, sy);

  @override
  void transform(Float64List matrix4) => _c.transform(matrix4);

  @override
  Float64List getTransform() => _c.getTransform();

  @override
  void clipRect(
    Rect rect, {
    ClipOp clipOp = ClipOp.intersect,
    bool doAntiAlias = true,
  }) => _c.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);

  @override
  void clipRRect(RRect rrect, {bool doAntiAlias = true}) =>
      _c.clipRRect(rrect, doAntiAlias: doAntiAlias);

  @override
  void clipRSuperellipse(RSuperellipse rse, {bool doAntiAlias = true}) =>
      _c.clipRSuperellipse(rse, doAntiAlias: doAntiAlias);

  @override
  void clipPath(Path path, {bool doAntiAlias = true}) =>
      _c.clipPath(path, doAntiAlias: doAntiAlias);

  @override
  Rect getLocalClipBounds() => _c.getLocalClipBounds();

  @override
  Rect getDestinationClipBounds() => _c.getDestinationClipBounds();

  @override
  void drawColor(Color color, BlendMode blendMode) =>
      _c.drawColor(color, blendMode);

  @override
  void drawPaint(Paint paint) => _c.drawPaint(paint);

  @override
  void drawImage(Image image, Offset offset, Paint paint) =>
      _c.drawImage(image, offset, paint);

  @override
  void drawImageRect(Image image, Rect src, Rect dst, Paint paint) =>
      _c.drawImageRect(image, src, dst, paint);

  @override
  void drawImageNine(Image image, Rect center, Rect dst, Paint paint) =>
      _c.drawImageNine(image, center, dst, paint);

  @override
  void drawPicture(Picture picture) => _c.drawPicture(picture);

  @override
  void drawParagraph(Paragraph paragraph, Offset offset) =>
      _c.drawParagraph(paragraph, offset);

  @override
  void drawVertices(Vertices vertices, BlendMode blendMode, Paint paint) =>
      _c.drawVertices(vertices, blendMode, paint);

  @override
  void drawAtlas(
    Image atlas,
    List<RSTransform> transforms,
    List<Rect> rects,
    List<Color>? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => _c.drawAtlas(
    atlas,
    transforms,
    rects,
    colors,
    blendMode,
    cullRect,
    paint,
  );

  @override
  void drawRawAtlas(
    Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) => _c.drawRawAtlas(
    atlas,
    rstTransforms,
    rects,
    colors,
    blendMode,
    cullRect,
    paint,
  );

  @override
  void drawShadow(
    Path path,
    Color color,
    double elevation,
    bool transparentOccluder,
  ) => _c.drawShadow(path, color, elevation, transparentOccluder);
}
