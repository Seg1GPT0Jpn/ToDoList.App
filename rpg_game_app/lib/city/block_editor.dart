part of 'word_city_screens.dart';

// ─────────────────────────────────────────────────────────────
// ブロック建築：ブロックを積んで、自由に建物をつくる
// ─────────────────────────────────────────────────────────────

/// ブロックの見た目
class _BlockLook {
  const _BlockLook(
    this.top,
    this.side, {
    this.alpha = 1,
    this.lines = 0,
    this.vertical = false,
    this.dots = false,
    this.shine = false,
    this.glow = false,
  });

  /// 上の面と横の面の色
  final Color top;
  final Color side;
  final double alpha;

  /// 横の面に引く線の数（木の板・レンガ）
  final int lines;

  /// 線を縦に引く（丸太）
  final bool vertical;

  /// 点もよう（葉・砂）
  final bool dots;

  /// ななめの光（ガラス・金）
  final bool shine;

  /// 光る（ランプ）
  final bool glow;
}

_BlockLook _blockLook(CityBlock b) => switch (b) {
  CityBlock.grass => const _BlockLook(Color(0xFF5BC236), Color(0xFF9A6B43)),
  CityBlock.dirt => const _BlockLook(
    Color(0xFFA9774C),
    Color(0xFF94663F),
    dots: true,
  ),
  CityBlock.stone => const _BlockLook(Color(0xFFA7ABB3), Color(0xFF9599A1)),
  CityBlock.cobble => const _BlockLook(
    Color(0xFF8F949C),
    Color(0xFF7D828A),
    lines: 2,
  ),
  CityBlock.planks => const _BlockLook(
    Color(0xFFD9A066),
    Color(0xFFC98E55),
    lines: 3,
  ),
  CityBlock.log => const _BlockLook(
    Color(0xFFC9955E),
    Color(0xFF7A5030),
    lines: 3,
    vertical: true,
  ),
  CityBlock.leaves => const _BlockLook(
    Color(0xFF3FAF4A),
    Color(0xFF2F9A3D),
    dots: true,
  ),
  CityBlock.brick => const _BlockLook(
    Color(0xFFD0663F),
    Color(0xFFBC5534),
    lines: 3,
  ),
  CityBlock.roof => const _BlockLook(
    Color(0xFFC8433A),
    Color(0xFFA83630),
    lines: 2,
  ),
  CityBlock.white => const _BlockLook(Color(0xFFF7F5F0), Color(0xFFE6E2DA)),
  CityBlock.black => const _BlockLook(Color(0xFF3A3D47), Color(0xFF2C2F38)),
  CityBlock.red => const _BlockLook(Color(0xFFF0504A), Color(0xFFD9423D)),
  CityBlock.orange => const _BlockLook(Color(0xFFFF9A3D), Color(0xFFEB8530)),
  CityBlock.yellow => const _BlockLook(Color(0xFFFFD43B), Color(0xFFF0C22B)),
  CityBlock.lime => const _BlockLook(Color(0xFF9BE04A), Color(0xFF86CC38)),
  CityBlock.blue => const _BlockLook(Color(0xFF3F8CFF), Color(0xFF3379E6)),
  CityBlock.pink => const _BlockLook(Color(0xFFFF8CC0), Color(0xFFF078AE)),
  CityBlock.purple => const _BlockLook(Color(0xFF9B6BFF), Color(0xFF875AEB)),
  CityBlock.sand => const _BlockLook(
    Color(0xFFF2DC9B),
    Color(0xFFE6CD86),
    dots: true,
  ),
  CityBlock.water => const _BlockLook(
    Color(0xFF4FB4FF),
    Color(0xFF3A9BEB),
    alpha: 0.72,
  ),
  CityBlock.glass => const _BlockLook(
    Color(0xFFD5F0FF),
    Color(0xFFB8E2FA),
    alpha: 0.5,
    shine: true,
  ),
  CityBlock.lamp => const _BlockLook(
    Color(0xFFFFF3A8),
    Color(0xFFFFE066),
    glow: true,
  ),
  CityBlock.gold => const _BlockLook(
    Color(0xFFFFD24A),
    Color(0xFFF0B428),
    shine: true,
  ),
};

/// 透けて見えるブロック（となりの面をかくさない）
bool _clear(CityBlock b) =>
    b == CityBlock.glass || b == CityBlock.water || b == CityBlock.leaves;

/// ブロックを、建物の画像（256×256、台座つき）と同じ角度・大きさで描く。
///
/// 画像の上で、+x（列）は右下へ（60.34, 32）、+y は右上へ（60.34, −32）、
/// 高さ1は上へ 72.37 ずれる。原点（0,0,0）は画像の（128, 182.3）。
class _VoxelPainter extends CustomPainter {
  _VoxelPainter(this.blocks, {this.layer});

  final String blocks;

  /// この高さに目じるしの枠を描く（エディタ用）
  final int? layer;

  static const _w = CityBlocks.w;
  static const _h = CityBlocks.h;

  /// ブロック1つの大きさ（台座の上 1.8 を8つに分ける）
  static const _b = 1.8 / _w;

  static Offset _p(double i, double j, double k, double s) {
    final x = -0.9 + i * _b, y = 0.9 - j * _b, z = 0.125 + k * _b;
    return Offset(
      (128 + 60.34 * (x + y)) * s,
      (182.3 + 32 * (x - y) - 72.37 * z) * s,
    );
  }

  CityBlock? _at(int i, int j, int k) {
    if (i < 0 || j < 0 || k < 0 || i >= _w || j >= _w || k >= _h) return null;
    return CityBlock.of(blocks[CityBlocks.index(i, j, k)]);
  }

  /// となりがあって、すけないブロックなら、その面は見えない
  bool _hidden(CityBlock me, int i, int j, int k) {
    final n = _at(i, j, k);
    if (n == null) return false;
    if (_clear(n)) return n == me;
    return true;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (blocks.length < CityBlocks.length) return;
    final s = size.width / 256;
    // 奥から手前へ（i+j+k が小さいほど奥）
    final order = <(int, int, int)>[];
    for (var k = 0; k < _h; k++) {
      for (var j = 0; j < _w; j++) {
        for (var i = 0; i < _w; i++) {
          if (blocks.codeUnitAt(CityBlocks.index(i, j, k)) != 46) {
            order.add((i, j, k));
          }
        }
      }
    }
    order.sort((a, b) {
      final d = (a.$1 + a.$2 + a.$3) - (b.$1 + b.$2 + b.$3);
      return d != 0 ? d : a.$3 - b.$3;
    });
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(0.6, 0.9 * s)
      ..color = const Color(0x33000000);
    for (final (i, j, k) in order) {
      final b = _at(i, j, k)!;
      final look = _blockLook(b);
      final fi = i.toDouble(), fj = j.toDouble(), fk = k.toDouble();
      // 手前左の面（行の向き、j+1）
      if (!_hidden(b, i, j + 1, k)) {
        _face(canvas, s, look, look.side, 0.9, edge, [
          _p(fi, fj + 1, fk, s),
          _p(fi + 1, fj + 1, fk, s),
          _p(fi + 1, fj + 1, fk + 1, s),
          _p(fi, fj + 1, fk + 1, s),
        ], side: true);
      }
      // 手前右の面（列の向き、i+1）
      if (!_hidden(b, i + 1, j, k)) {
        _face(canvas, s, look, look.side, 0.74, edge, [
          _p(fi + 1, fj + 1, fk, s),
          _p(fi + 1, fj, fk, s),
          _p(fi + 1, fj, fk + 1, s),
          _p(fi + 1, fj + 1, fk + 1, s),
        ], side: true);
      }
      // 上の面
      if (!_hidden(b, i, j, k + 1)) {
        _face(canvas, s, look, look.top, 1, edge, [
          _p(fi, fj, fk + 1, s),
          _p(fi + 1, fj, fk + 1, s),
          _p(fi + 1, fj + 1, fk + 1, s),
          _p(fi, fj + 1, fk + 1, s),
        ]);
        // 草のブロックは、横の面の上に緑のふち
      }
      if (b == CityBlock.grass) {
        final g = Paint()..color = const Color(0xFF4DAE2C);
        for (final f in [
          [(fi, fj + 1), (fi + 1, fj + 1)],
          [(fi + 1, fj + 1), (fi + 1, fj)],
        ]) {
          final a = f[0], c = f[1];
          canvas.drawPath(
            Path()..addPolygon([
              _p(a.$1, a.$2, fk + 1, s),
              _p(c.$1, c.$2, fk + 1, s),
              _p(c.$1, c.$2, fk + 0.72, s),
              _p(a.$1, a.$2, fk + 0.72, s),
            ], true),
            g,
          );
        }
      }
      if (look.glow) {
        final c = _p(fi + 0.5, fj + 0.5, fk + 0.5, s);
        canvas.drawCircle(
          c,
          22 * s,
          Paint()
            ..color = const Color(0x55FFE066)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 * s),
        );
      }
    }
    final l = layer;
    if (l != null) {
      // いま編集している高さの枠
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..color = const Color(0xCCFF3D7F);
      canvas.drawPath(
        Path()..addPolygon([
          _p(0, 0, l.toDouble(), s),
          _p(_w.toDouble(), 0, l.toDouble(), s),
          _p(_w.toDouble(), _w.toDouble(), l.toDouble(), s),
          _p(0, _w.toDouble(), l.toDouble(), s),
        ], true),
        p,
      );
    }
  }

  void _face(
    Canvas canvas,
    double s,
    _BlockLook look,
    Color color,
    double shade,
    Paint edge,
    List<Offset> pts, {
    bool side = false,
  }) {
    final c = Color.lerp(Colors.black, color, shade)!;
    final path = Path()..addPolygon(pts, true);
    canvas.drawPath(path, Paint()..color = c.withValues(alpha: look.alpha));
    // もよう（4点：下の2点 → 上の2点の順）
    final line = Paint()
      ..strokeWidth = max(0.5, 0.7 * s)
      ..color = const Color(0x2E000000);
    if (side && look.lines > 0) {
      for (var n = 1; n <= look.lines; n++) {
        final t = n / (look.lines + 1);
        if (look.vertical) {
          canvas.drawLine(
            Offset.lerp(pts[0], pts[1], t)!,
            Offset.lerp(pts[3], pts[2], t)!,
            line,
          );
        } else {
          canvas.drawLine(
            Offset.lerp(pts[0], pts[3], t)!,
            Offset.lerp(pts[1], pts[2], t)!,
            line,
          );
        }
      }
    }
    if (look.dots) {
      final d = Paint()..color = const Color(0x26000000);
      for (final (u, v) in [(0.25, 0.3), (0.7, 0.55), (0.4, 0.8), (0.8, 0.2)]) {
        final a = Offset.lerp(pts[0], pts[1], u)!;
        final b = Offset.lerp(pts[3], pts[2], u)!;
        canvas.drawCircle(Offset.lerp(a, b, v)!, 0.9 * s, d);
      }
    }
    if (look.shine) {
      canvas.drawLine(
        Offset.lerp(pts[0], pts[3], 0.75)!,
        Offset.lerp(pts[1], pts[2], 0.25)!,
        Paint()
          ..strokeWidth = max(0.8, 1.2 * s)
          ..color = const Color(0x99FFFFFF),
      );
    }
    canvas.drawPath(path, edge);
  }

  @override
  bool shouldRepaint(_VoxelPainter old) =>
      old.blocks != blocks || old.layer != layer;
}

/// ブロック建築の見た目（台座＋ブロック）
class _BlockModel extends StatelessWidget {
  const _BlockModel(this.blocks, {required this.size, this.layer});
  final String blocks;
  final double size;
  final int? layer;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      children: [
        Positioned.fill(child: _model(null, size)),
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(painter: _VoxelPainter(blocks, layer: layer)),
          ),
        ),
      ],
    ),
  );
}

/// ブロック建築の画面。保存すると新しいブロックの文字列を返す
class CityBlockEditor extends StatefulWidget {
  const CityBlockEditor({super.key, required this.blocks, required this.coins});

  /// いまのブロック
  final String blocks;

  /// 使えるお金（保存のときに、ふえたブロックの代金をはらう）
  final int coins;

  @override
  State<CityBlockEditor> createState() => _CityBlockEditorState();
}

enum _Tool { pen, erase }

class _CityBlockEditorState extends State<CityBlockEditor> {
  late List<String> _b = CityBlocks.clean(widget.blocks).split('');
  late final int _startCost = CityBlocks.cost(widget.blocks);
  final _undo = <String>[];
  var _k = 0;
  var _tool = _Tool.pen;
  var _block = CityBlock.grass;

  /// ドラッグ中に、1回だけ「戻す」に積む
  var _dragSaved = false;

  static const _w = CityBlocks.w;
  static const _h = CityBlocks.h;

  String get _s => _b.join();
  int get _diff => CityBlocks.cost(_s) - _startCost;

  void _remember() {
    _undo.add(_s);
    if (_undo.length > 60) _undo.removeAt(0);
  }

  void _put(int i, int j, {bool remember = true}) {
    if (i < 0 || j < 0 || i >= _w || j >= _w) return;
    final x = CityBlocks.index(i, j, _k);
    final v = _tool == _Tool.erase ? '.' : _block.char;
    if (_b[x] == v) return;
    if (remember) _remember();
    setState(() => _b[x] = v);
    unawaited(HapticFeedback.selectionClick());
  }

  void _fill() {
    _remember();
    setState(() {
      for (var j = 0; j < _w; j++) {
        for (var i = 0; i < _w; i++) {
          _b[CityBlocks.index(i, j, _k)] = _tool == _Tool.erase
              ? '.'
              : _block.char;
        }
      }
    });
  }

  void _set(String s) {
    _remember();
    setState(() => _b = s.split(''));
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: const Text('ブロックを全部消しますか？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const ValueKey('block-clear-ok'),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('全部消す'),
          ),
        ],
      ),
    );
    if (ok == true) _set(CityBlocks.empty);
  }

  /// 編集する盤（上から見た 8×8 を、3Dの見た目と同じ向きにななめにしたもの）
  Widget _grid(double side) {
    final cell = side / _w;
    void at(Offset p, {required bool remember}) =>
        _put(p.dx ~/ cell, p.dy ~/ cell, remember: remember);
    return SizedBox(
      width: side * 1.42,
      height: side * 1.42 * 0.62,
      child: Center(
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(1, 0.62, 1)..rotateZ(pi / 4),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => at(d.localPosition, remember: true),
            onPanStart: (d) {
              _dragSaved = false;
              _remember();
              _dragSaved = true;
              at(d.localPosition, remember: false);
            },
            onPanUpdate: (d) => at(d.localPosition, remember: !_dragSaved),
            child: SizedBox(
              width: side,
              height: side,
              child: Stack(
                children: [
                  for (var j = 0; j < _w; j++)
                    for (var i = 0; i < _w; i++)
                      Positioned(
                        left: i * cell,
                        top: j * cell,
                        width: cell,
                        height: cell,
                        child: _GridCell(
                          key: ValueKey('block-cell-$i-$j'),
                          here: CityBlock.of(_b[CityBlocks.index(i, j, _k)]),
                          below: _k == 0
                              ? null
                              : CityBlock.of(
                                  _b[CityBlocks.index(i, j, _k - 1)],
                                ),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolButton(
    String key,
    IconData icon,
    String label,
    bool on,
    VoidCallback? tap,
  ) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: on ? _G.purple : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey(key),
          borderRadius: BorderRadius.circular(14),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Icon(
                  icon,
                  color: tap == null
                      ? Colors.black26
                      : on
                      ? Colors.white
                      : _G.ink,
                ),
                Text(label, style: _G.bold(10, on ? Colors.white : _G.ink)),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final count = CityBlocks.count(s);
    final pop = min(CityBuildingType.customMaxPop, count ~/ 3);
    final diff = _diff;
    final canSave = diff <= widget.coins;
    return Scaffold(
      body: _GameBg(
        colors: _G.sky,
        child: Column(
          children: [
            _TopBar(
              title: 'ブロック建築',
              icon: Icons.view_in_ar_rounded,
              trailing: IconButton(
                key: const ValueKey('block-rotate'),
                tooltip: '90度まわす',
                icon: const Icon(Icons.rotate_right_rounded, color: _G.ink),
                onPressed: () => _set(CityBlocks.rotate(s)),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) {
                  final side = min(box.maxWidth - 40, 300.0) / 1.42;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    children: [
                      // 3Dの見た目
                      Center(
                        child: _BlockModel(
                          s,
                          size: min(box.maxWidth - 24, 300),
                          layer: _k,
                        ),
                      ),
                      // 高さ
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filled(
                            key: const ValueKey('block-down'),
                            onPressed: _k == 0
                                ? null
                                : () => setState(() => _k--),
                            icon: const Icon(Icons.arrow_downward_rounded),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              '高さ ${_k + 1} / $_h',
                              key: const ValueKey('block-layer'),
                              style: _G.bold(18),
                            ),
                          ),
                          IconButton.filled(
                            key: const ValueKey('block-up'),
                            onPressed: _k >= _h - 1
                                ? null
                                : () => setState(() => _k++),
                            icon: const Icon(Icons.arrow_upward_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Center(child: _grid(side)),
                      Text(
                        'マスをタップ・なぞってブロックを置こう（うすい色は1つ下の段）',
                        textAlign: TextAlign.center,
                        style: _G.bold(11, const Color(0xFF3D3670)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _toolButton(
                            'block-tool-pen',
                            Icons.edit_rounded,
                            '置く',
                            _tool == _Tool.pen,
                            () => setState(() => _tool = _Tool.pen),
                          ),
                          _toolButton(
                            'block-tool-erase',
                            Icons.auto_fix_normal_rounded,
                            '消す',
                            _tool == _Tool.erase,
                            () => setState(() => _tool = _Tool.erase),
                          ),
                          _toolButton(
                            'block-fill',
                            Icons.format_color_fill_rounded,
                            'この段をぬる',
                            false,
                            _fill,
                          ),
                          _toolButton(
                            'block-undo',
                            Icons.undo_rounded,
                            '戻す',
                            false,
                            _undo.isEmpty
                                ? null
                                : () => setState(
                                    () => _b = _undo.removeLast().split(''),
                                  ),
                          ),
                          _toolButton(
                            'block-template-house',
                            Icons.house_rounded,
                            '家のひな形',
                            false,
                            () => _set(CityBlocks.house),
                          ),
                          _toolButton(
                            'block-clear',
                            Icons.delete_sweep_rounded,
                            '全部消す',
                            false,
                            count == 0 ? null : _clearAll,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _Panel(
                        padding: 10,
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final b in CityBlock.values)
                              GestureDetector(
                                key: ValueKey('block-pick-${b.name}'),
                                onTap: () => setState(() {
                                  _block = b;
                                  _tool = _Tool.pen;
                                }),
                                child: _Swatch(
                                  block: b,
                                  on: _block == b && _tool == _Tool.pen,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
            // 保存
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              color: Colors.white.withValues(alpha: 0.85),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'ブロック $count こ・人口+$pop',
                          key: const ValueKey('block-count'),
                          style: _G.bold(14),
                        ),
                        Text(
                          diff > 0
                              ? '保存すると -$diff コイン（持っているのは ${widget.coins}）'
                              : diff < 0
                              ? '保存すると +${-diff} コインもどる'
                              : '代金の変化なし',
                          style: _G.bold(11, canSave ? _G.soft : _G.red),
                        ),
                      ],
                    ),
                  ),
                  _GameButton(
                    key: const ValueKey('block-save'),
                    icon: Icons.check_rounded,
                    label: '保存',
                    color: _G.green,
                    onTap: canSave ? () => Navigator.pop(context, s) : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 編集する盤の1マス
class _GridCell extends StatelessWidget {
  const _GridCell({super.key, this.here, this.below});
  final CityBlock? here;
  final CityBlock? below;

  @override
  Widget build(BuildContext context) {
    final h = here, b = below;
    return Container(
      margin: const EdgeInsets.all(0.8),
      decoration: BoxDecoration(
        color: h != null
            ? _blockLook(h).top
            : b != null
            ? _blockLook(b).top.withValues(alpha: 0.3)
            : Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: h != null ? const Color(0x55000000) : const Color(0x22000000),
        ),
      ),
    );
  }
}

/// ブロックを選ぶボタン
class _Swatch extends StatelessWidget {
  const _Swatch({required this.block, required this.on});
  final CityBlock block;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final l = _blockLook(block);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 62,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFFF1B8) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: on ? _G.coin : const Color(0xFFE3DFF2),
          width: 2.5,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [l.top, l.side],
              ),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0x33000000)),
            ),
          ),
          Text(block.label, style: _G.bold(10), maxLines: 1),
          Text('${block.cost}コイン', style: _G.bold(9, _G.soft)),
        ],
      ),
    );
  }
}
