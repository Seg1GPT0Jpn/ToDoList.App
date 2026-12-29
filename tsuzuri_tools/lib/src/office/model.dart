/// 文書・表・プレゼンの中身（端末に JSON で保存する）
library;

import '../expr.dart';

enum OfficeKind {
  doc('文書', 'docx', '文書（Word）'),
  sheet('表計算', 'xlsx', '表計算（Excel）'),
  slides('プレゼン', 'pptx', 'プレゼン（PowerPoint）');

  const OfficeKind(this.label, this.ext, this.longLabel);
  final String label;
  final String ext;
  final String longLabel;
}

/// 保存したファイル1つ
class OfficeFile {
  OfficeFile({
    required this.id,
    required this.kind,
    required this.title,
    required this.updated,
    required this.data,
  });

  final String id;
  final OfficeKind kind;
  String title;
  DateTime updated;

  /// 中身（[DocData] / [SheetData] / [SlidesData] の toJson）
  Map<String, dynamic> data;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'updated': updated.millisecondsSinceEpoch,
    'data': data,
  };

  static OfficeFile? fromJson(Map<String, dynamic> j) {
    final kind = OfficeKind.values.where((k) => k.name == j['kind']);
    if (kind.isEmpty) return null;
    return OfficeFile(
      id: j['id'] as String,
      kind: kind.first,
      title: j['title'] as String? ?? '',
      updated: DateTime.fromMillisecondsSinceEpoch(
        (j['updated'] as num?)?.toInt() ?? 0,
      ),
      data: Map<String, dynamic>.from(j['data'] as Map? ?? const {}),
    );
  }
}

// ---------------------------------------------------------------- 文書

enum BlockType {
  title('タイトル'),
  h1('見出し1'),
  h2('見出し2'),
  p('本文'),
  bullet('箇条書き'),
  number('番号つき'),
  quote('引用');

  const BlockType(this.label);
  final String label;
}

enum BlockAlign { left, center, right }

class DocBlock {
  DocBlock(
    this.type,
    this.text, {
    this.bold = false,
    this.align = BlockAlign.left,
  });

  BlockType type;
  String text;
  bool bold;
  BlockAlign align;

  Map<String, dynamic> toJson() => {
    't': type.name,
    'x': text,
    if (bold) 'b': true,
    if (align != BlockAlign.left) 'a': align.name,
  };

  static DocBlock fromJson(Map<String, dynamic> j) => DocBlock(
    BlockType.values.firstWhere(
      (t) => t.name == j['t'],
      orElse: () => BlockType.p,
    ),
    j['x'] as String? ?? '',
    bold: j['b'] == true,
    align: BlockAlign.values.firstWhere(
      (a) => a.name == j['a'],
      orElse: () => BlockAlign.left,
    ),
  );
}

class DocData {
  DocData(this.blocks);
  final List<DocBlock> blocks;

  static DocData empty(String title) =>
      DocData([DocBlock(BlockType.title, title), DocBlock(BlockType.p, '')]);

  Map<String, dynamic> toJson() => {
    'blocks': [for (final b in blocks) b.toJson()],
  };

  static DocData fromJson(Map<String, dynamic> j) => DocData([
    for (final b in (j['blocks'] as List? ?? const []))
      DocBlock.fromJson(Map<String, dynamic>.from(b as Map)),
  ]);

  /// 文字だけにする（コピー・共有用）
  String toPlainText() {
    final out = StringBuffer();
    var n = 0;
    for (final b in blocks) {
      if (b.type == BlockType.number) {
        n++;
      } else {
        n = 0;
      }
      out.writeln(switch (b.type) {
        BlockType.bullet => '・${b.text}',
        BlockType.number => '$n. ${b.text}',
        BlockType.quote => '「${b.text}」',
        _ => b.text,
      });
      if (b.type == BlockType.title ||
          b.type == BlockType.h1 ||
          b.type == BlockType.h2) {
        out.writeln();
      }
    }
    return out.toString().trimRight();
  }
}

// ---------------------------------------------------------------- 表計算

class SheetData {
  SheetData({
    required this.rows,
    required this.cols,
    Map<String, String>? cells,
    Set<String>? bold,
    Map<int, double>? widths,
  }) : cells = cells ?? {},
       bold = bold ?? {},
       widths = widths ?? {};

  int rows;
  int cols;

  /// "A1" → 入れた文字（= で始まれば式）
  final Map<String, String> cells;
  final Set<String> bold;

  /// 列の幅（ピクセル。ないものは標準）
  final Map<int, double> widths;

  static const defaultWidth = 96.0;

  double widthOf(int col) => widths[col] ?? defaultWidth;

  static SheetData empty() => SheetData(rows: 50, cols: 12);

  static String ref(int col, int row) => '${Expr.colName(col)}${row + 1}';

  /// "B3" → (1, 2)
  static (int, int)? parseRef(String ref) {
    final m = RegExp(r'^([A-Z]{1,2})(\d+)$').firstMatch(ref);
    if (m == null) return null;
    return (Expr.colIndex(m[1]!), int.parse(m[2]!) - 1);
  }

  String raw(int col, int row) => cells[ref(col, row)] ?? '';

  void setRaw(int col, int row, String v) {
    final k = ref(col, row);
    if (v.isEmpty) {
      cells.remove(k);
    } else {
      cells[k] = v;
    }
  }

  /// セルの値（式なら計算した結果）。エラーは [SheetError]
  Object? value(int col, int row) => _value(col, row, <String>{});

  Object? _value(int col, int row, Set<String> visiting) {
    final k = ref(col, row);
    final r = cells[k];
    if (r == null || r.isEmpty) return null;
    if (!r.startsWith('=')) {
      final n = num.tryParse(r.replaceAll(',', '').trim());
      return n ?? r;
    }
    if (visiting.contains(k)) return const SheetError('#循環');
    visiting.add(k);
    try {
      return Expr.evalAny(
        r.substring(1),
        cells: (c, rr) {
          if (c < 0 || rr < 0) return null;
          final v = _value(c, rr, visiting);
          if (v is SheetError) throw ExprError(v.code);
          return v;
        },
      );
    } on ExprError catch (e) {
      if (e.message.startsWith('#')) return SheetError(e.message);
      return SheetError('#エラー', e.message);
    } catch (_) {
      return const SheetError('#エラー');
    } finally {
      visiting.remove(k);
    }
  }

  /// 画面に出す文字
  String display(int col, int row) {
    final v = value(col, row);
    if (v == null) return '';
    if (v is SheetError) return v.code;
    if (v is bool) return v ? 'TRUE' : 'FALSE';
    if (v is num) return Expr.format(v);
    return v.toString();
  }

  /// 文字が入っている、いちばん下の行・右の列（なければ -1）
  (int, int) get usedEnd {
    var mc = -1, mr = -1;
    for (final k in cells.keys) {
      final p = parseRef(k);
      if (p == null) continue;
      if (p.$1 > mc) mc = p.$1;
      if (p.$2 > mr) mr = p.$2;
    }
    return (mc, mr);
  }

  Map<String, dynamic> toJson() => {
    'rows': rows,
    'cols': cols,
    'cells': cells,
    if (bold.isNotEmpty) 'bold': bold.toList(),
    if (widths.isNotEmpty)
      'widths': {for (final e in widths.entries) '${e.key}': e.value},
  };

  static SheetData fromJson(Map<String, dynamic> j) => SheetData(
    rows: (j['rows'] as num?)?.toInt() ?? 50,
    cols: (j['cols'] as num?)?.toInt() ?? 12,
    cells: Map<String, String>.from(j['cells'] as Map? ?? const {}),
    bold: {...((j['bold'] as List?) ?? const []).cast<String>()},
    widths: {
      for (final e in ((j['widths'] as Map?) ?? const {}).entries)
        int.parse(e.key as String): (e.value as num).toDouble(),
    },
  );

  /// CSV にする
  String toCsv() {
    final (mc, mr) = usedEnd;
    final out = StringBuffer();
    for (var r = 0; r <= mr; r++) {
      out.writeln(
        [for (var c = 0; c <= mc; c++) _csv(display(c, r))].join(','),
      );
    }
    return out.toString();
  }

  static String _csv(String s) =>
      s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

/// 計算できないセル
class SheetError {
  const SheetError(this.code, [this.message = '']);
  final String code;
  final String message;
}

// ---------------------------------------------------------------- プレゼン

enum SlideLayout {
  title('タイトル'),
  content('箇条書き'),
  section('区切り');

  const SlideLayout(this.label);
  final String label;
}

class Slide {
  Slide({
    this.layout = SlideLayout.content,
    this.title = '',
    this.body = '',
    this.notes = '',
  });

  SlideLayout layout;
  String title;

  /// 本文（1行が1つの箇条書き。行頭の空白2つで1段下げる）
  String body;
  String notes;

  Map<String, dynamic> toJson() => {
    'l': layout.name,
    't': title,
    'b': body,
    if (notes.isNotEmpty) 'n': notes,
  };

  static Slide fromJson(Map<String, dynamic> j) => Slide(
    layout: SlideLayout.values.firstWhere(
      (l) => l.name == j['l'],
      orElse: () => SlideLayout.content,
    ),
    title: j['t'] as String? ?? '',
    body: j['b'] as String? ?? '',
    notes: j['n'] as String? ?? '',
  );

  /// 箇条書きの行（段の深さ, 文字）
  List<(int, String)> get bullets => [
    for (final line in body.split('\n'))
      if (line.trim().isNotEmpty)
        (
          ((line.length - line.trimLeft().length) ~/ 2).clamp(0, 2),
          line.trim().replaceFirst(RegExp(r'^[・\-*•]\s*'), ''),
        ),
  ];
}

/// プレゼンの色の組み合わせ
class SlideTheme {
  const SlideTheme(this.name, this.bg, this.title, this.text, this.accent);
  final String name;

  /// 0xRRGGBB
  final int bg;
  final int title;
  final int text;
  final int accent;

  static const all = [
    SlideTheme('シンプル', 0xFFFFFF, 0x1F2937, 0x374151, 0x2563EB),
    SlideTheme('ネイビー', 0x14213D, 0xFFFFFF, 0xE5E7EB, 0xFCA311),
    SlideTheme('グリーン', 0xF1F8F4, 0x14532D, 0x1F3B2C, 0x16A34A),
    SlideTheme('さくら', 0xFFF5F7, 0x9D174D, 0x4A2532, 0xEC4899),
    SlideTheme('ブラック', 0x111111, 0xFFFFFF, 0xD4D4D4, 0x22D3EE),
    SlideTheme('ノート', 0xFAF6EE, 0x2E2A33, 0x3F3A44, 0xC0504D),
  ];
}

class SlidesData {
  SlidesData(this.slides, {this.theme = 0});
  final List<Slide> slides;
  int theme;

  SlideTheme get colors =>
      SlideTheme.all[theme.clamp(0, SlideTheme.all.length - 1)];

  static SlidesData empty(String title) => SlidesData([
    Slide(layout: SlideLayout.title, title: title, body: ''),
    Slide(title: 'はじめに', body: 'ポイント1\nポイント2\nポイント3'),
  ]);

  Map<String, dynamic> toJson() => {
    'theme': theme,
    'slides': [for (final s in slides) s.toJson()],
  };

  static SlidesData fromJson(Map<String, dynamic> j) => SlidesData([
    for (final s in (j['slides'] as List? ?? const []))
      Slide.fromJson(Map<String, dynamic>.from(s as Map)),
  ], theme: (j['theme'] as num?)?.toInt() ?? 0);
}
