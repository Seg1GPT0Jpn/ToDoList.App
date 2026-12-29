/// Word（.docx）・Excel（.xlsx）・PowerPoint（.pptx）のファイルを作る。
///
/// どれも「XML を zip にまとめたもの」（Office Open XML）。必要な最小限の部品だけで、
/// Microsoft Office・Google ドキュメント・LibreOffice で開ける形にしている。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../expr.dart';
import 'model.dart';

String _x(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    // XML で使えない制御文字を落とす
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

const _xmlHead = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

Uint8List _zip(Map<String, String> files) {
  final a = Archive();
  for (final e in files.entries) {
    final bytes = utf8.encode(e.value);
    a.addFile(ArchiveFile(e.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

String _iso(DateTime t) => '${t.toUtc().toIso8601String().split('.').first}Z';

String _core(String title, DateTime now) =>
    '$_xmlHead<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
    'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
    'xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
    '<dc:title>${_x(title)}</dc:title><dc:creator>つづり</dc:creator>'
    '<dcterms:created xsi:type="dcterms:W3CDTF">${_iso(now)}</dcterms:created>'
    '<dcterms:modified xsi:type="dcterms:W3CDTF">${_iso(now)}</dcterms:modified>'
    '</cp:coreProperties>';

const _rootRels =
    '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="%MAIN%"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
    '</Relationships>';

// ============================================================== Word

Uint8List buildDocx(String title, DocData doc, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final body = StringBuffer();
  for (final b in doc.blocks) {
    final style = switch (b.type) {
      BlockType.title => 'Title',
      BlockType.h1 => 'Heading1',
      BlockType.h2 => 'Heading2',
      BlockType.quote => 'Quote',
      BlockType.bullet || BlockType.number => 'ListParagraph',
      BlockType.p => null,
    };
    final pPr = StringBuffer();
    if (style != null) pPr.write('<w:pStyle w:val="$style"/>');
    if (b.type == BlockType.bullet || b.type == BlockType.number) {
      pPr.write(
        '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="${b.type == BlockType.bullet ? 1 : 2}"/></w:numPr>',
      );
    }
    if (b.align != BlockAlign.left) {
      pPr.write(
        '<w:jc w:val="${b.align == BlockAlign.center ? 'center' : 'right'}"/>',
      );
    }
    body.write('<w:p>');
    if (pPr.isNotEmpty) body.write('<w:pPr>$pPr</w:pPr>');
    final lines = b.text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      if (i > 0) body.write('<w:r><w:br/></w:r>');
      if (lines[i].isEmpty) continue;
      body.write('<w:r>');
      if (b.bold) body.write('<w:rPr><w:b/></w:rPr>');
      body.write('<w:t xml:space="preserve">${_x(lines[i])}</w:t></w:r>');
    }
    body.write('</w:p>');
  }
  const ns =
      'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"';
  final document =
      '$_xmlHead<w:document $ns><w:body>$body'
      '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
      '<w:pgMar w:top="1701" w:right="1418" w:bottom="1701" w:left="1418" w:header="851" w:footer="992" w:gutter="0"/>'
      '</w:sectPr></w:body></w:document>';
  return _zip({
    '[Content_Types].xml':
        '$_xmlHead<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
        '<Override PartName="/word/numbering.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.numbering+xml"/>'
        '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
        '</Types>',
    '_rels/.rels': _rootRels.replaceFirst('%MAIN%', 'word/document.xml'),
    'docProps/core.xml': _core(title, t),
    'word/_rels/document.xml.rels':
        '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/numbering" Target="numbering.xml"/>'
        '</Relationships>',
    'word/document.xml': document,
    'word/styles.xml': _docStyles,
    'word/numbering.xml': _docNumbering,
  });
}

const _font =
    '<w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:eastAsia="Yu Gothic" w:cs="Arial"/>';

const _docStyles =
    '$_xmlHead<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
    '<w:docDefaults><w:rPrDefault><w:rPr>$_font<w:sz w:val="21"/><w:szCs w:val="21"/><w:lang w:val="en-US" w:eastAsia="ja-JP"/></w:rPr></w:rPrDefault>'
    '<w:pPrDefault><w:pPr><w:spacing w:after="120" w:line="300" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>'
    '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
    '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
    '<w:pPr><w:spacing w:after="240"/><w:jc w:val="center"/></w:pPr><w:rPr><w:b/><w:sz w:val="40"/><w:szCs w:val="40"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
    '<w:pPr><w:keepNext/><w:spacing w:before="360" w:after="120"/><w:pBdr><w:bottom w:val="single" w:sz="6" w:space="2" w:color="2F5597"/></w:pBdr><w:outlineLvl w:val="0"/></w:pPr>'
    '<w:rPr><w:b/><w:color w:val="1F3864"/><w:sz w:val="30"/><w:szCs w:val="30"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:next w:val="Normal"/><w:qFormat/>'
    '<w:pPr><w:keepNext/><w:spacing w:before="240" w:after="80"/><w:outlineLvl w:val="1"/></w:pPr>'
    '<w:rPr><w:b/><w:color w:val="2F5597"/><w:sz w:val="25"/><w:szCs w:val="25"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="Quote"><w:name w:val="Quote"/><w:basedOn w:val="Normal"/><w:qFormat/>'
    '<w:pPr><w:pBdr><w:left w:val="single" w:sz="18" w:space="8" w:color="A6A6A6"/></w:pBdr><w:ind w:left="567"/></w:pPr>'
    '<w:rPr><w:i/><w:color w:val="595959"/></w:rPr></w:style>'
    '<w:style w:type="paragraph" w:styleId="ListParagraph"><w:name w:val="List Paragraph"/><w:basedOn w:val="Normal"/><w:qFormat/>'
    '<w:pPr><w:spacing w:after="60"/><w:ind w:left="720"/><w:contextualSpacing/></w:pPr></w:style>'
    '</w:styles>';

const _docNumbering =
    '$_xmlHead<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
    '<w:abstractNum w:abstractNumId="0"><w:multiLevelType w:val="hybridMultilevel"/>'
    '<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="bullet"/><w:lvlText w:val="•"/><w:lvlJc w:val="left"/>'
    '<w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr></w:lvl></w:abstractNum>'
    '<w:abstractNum w:abstractNumId="1"><w:multiLevelType w:val="hybridMultilevel"/>'
    '<w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/><w:lvlJc w:val="left"/>'
    '<w:pPr><w:ind w:left="720" w:hanging="360"/></w:pPr></w:lvl></w:abstractNum>'
    '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
    '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>'
    '</w:numbering>';

// ============================================================== Excel

/// アプリの式を Excel の式にする（関数名を大文字、別名を Excel の名前に）
String excelFormula(String f) {
  const alias = {'AVG': 'AVERAGE', 'MEAN': 'AVERAGE', 'CEIL': 'CEILING.MATH'};
  return f
      .replaceAllMapped(RegExp(r'([A-Za-z_][A-Za-z_0-9.]*)\s*\('), (m) {
        final up = m[1]!.toUpperCase();
        return '${alias[up] ?? up}(';
      })
      .replaceAll('π', 'PI()');
}

Uint8List buildXlsx(String title, SheetData sheet, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final (mc, mr) = sheet.usedEnd;
  final rows = StringBuffer();
  for (var r = 0; r <= mr; r++) {
    final cells = StringBuffer();
    for (var c = 0; c <= mc; c++) {
      final raw = sheet.raw(c, r);
      if (raw.isEmpty) continue;
      final ref = SheetData.ref(c, r);
      final s = sheet.bold.contains(ref) ? ' s="1"' : '';
      if (raw.startsWith('=')) {
        final v = sheet.value(c, r);
        final f = '<f>${_x(excelFormula(raw.substring(1)))}</f>';
        if (v is num) {
          cells.write('<c r="$ref"$s>$f<v>$v</v></c>');
        } else if (v is bool) {
          cells.write('<c r="$ref"$s t="b">$f<v>${v ? 1 : 0}</v></c>');
        } else if (v is String) {
          cells.write('<c r="$ref"$s t="str">$f<v>${_x(v)}</v></c>');
        } else {
          cells.write('<c r="$ref"$s>$f</c>');
        }
        continue;
      }
      final n = num.tryParse(raw.replaceAll(',', '').trim());
      if (n != null) {
        cells.write('<c r="$ref"$s><v>$n</v></c>');
      } else {
        cells.write(
          '<c r="$ref"$s t="inlineStr"><is><t xml:space="preserve">${_x(raw)}</t></is></c>',
        );
      }
    }
    if (cells.isNotEmpty) rows.write('<row r="${r + 1}">$cells</row>');
  }
  final cols = StringBuffer();
  for (final e
      in sheet.widths.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key))) {
    // ピクセル → Excel の文字幅（だいたい 7px で1文字）
    final w = (e.value / 7).toStringAsFixed(2);
    cols.write(
      '<col min="${e.key + 1}" max="${e.key + 1}" width="$w" customWidth="1"/>',
    );
  }
  final dim = mc < 0 ? 'A1' : 'A1:${SheetData.ref(mc, mr)}';
  final sheetXml =
      '$_xmlHead<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<dimension ref="$dim"/>'
      '<sheetViews><sheetView workbookViewId="0"/></sheetViews>'
      '<sheetFormatPr defaultRowHeight="18"/>'
      '${cols.isEmpty ? '' : '<cols>$cols</cols>'}'
      '<sheetData>$rows</sheetData>'
      '<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3"/>'
      '</worksheet>';
  final sheetName = _sheetName(title);
  return _zip({
    '[Content_Types].xml':
        '$_xmlHead<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
        '<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
        '</Types>',
    '_rels/.rels': _rootRels.replaceFirst('%MAIN%', 'xl/workbook.xml'),
    'docProps/core.xml': _core(title, t),
    'xl/workbook.xml':
        '$_xmlHead<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<bookViews><workbookView/></bookViews>'
        '<sheets><sheet name="${_x(sheetName)}" sheetId="1" r:id="rId1"/></sheets>'
        '<calcPr calcId="191029" fullCalcOnLoad="1"/>'
        '</workbook>',
    'xl/_rels/workbook.xml.rels':
        '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
        '</Relationships>',
    'xl/worksheets/sheet1.xml': sheetXml,
    'xl/styles.xml':
        '$_xmlHead<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<fonts count="2"><font><sz val="11"/><name val="Yu Gothic"/><family val="3"/><charset val="128"/></font>'
        '<font><b/><sz val="11"/><name val="Yu Gothic"/><family val="3"/><charset val="128"/></font></fonts>'
        '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
        '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
        '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
        '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>'
        '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
        '</styleSheet>',
  });
}

/// シート名に使えない文字を落とし、31文字までにする
String _sheetName(String title) {
  final s = title.replaceAll(RegExp(r'[\\/?*\[\]:]'), ' ').trim();
  if (s.isEmpty) return 'Sheet1';
  return s.length > 31 ? s.substring(0, 31) : s;
}

// ============================================================== PowerPoint

/// スライドの大きさ（16:9、EMU）
const _slideW = 12192000, _slideH = 6858000;

String _hex(int rgb) => rgb.toRadixString(16).padLeft(6, '0').toUpperCase();

/// 文字の箱（位置は EMU）
String _textBox(
  int id,
  String name,
  int x,
  int y,
  int w,
  int h,
  String paragraphs, {
  String anchor = 't',
}) =>
    '<p:sp><p:nvSpPr><p:cNvPr id="$id" name="${_x(name)}"/><p:cNvSpPr txBox="1"/><p:nvPr/></p:nvSpPr>'
    '<p:spPr><a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$w" cy="$h"/></a:xfrm>'
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>'
    '<p:txBody><a:bodyPr wrap="square" lIns="91440" tIns="45720" rIns="91440" bIns="45720" anchor="$anchor"><a:normAutofit/></a:bodyPr>'
    '<a:lstStyle/>$paragraphs</p:txBody></p:sp>';

String _rect(int id, int x, int y, int w, int h, int rgb) =>
    '<p:sp><p:nvSpPr><p:cNvPr id="$id" name="Accent $id"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>'
    '<p:spPr><a:xfrm><a:off x="$x" y="$y"/><a:ext cx="$w" cy="$h"/></a:xfrm>'
    '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:solidFill><a:srgbClr val="${_hex(rgb)}"/></a:solidFill>'
    '<a:ln><a:noFill/></a:ln></p:spPr>'
    '<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:endParaRPr lang="ja-JP"/></a:p></p:txBody></p:sp>';

String _para(
  String text, {
  required int size,
  required int color,
  bool bold = false,
  String align = 'l',
  int level = -1,
  int? bulletColor,
}) {
  final pPr = level < 0
      ? '<a:pPr algn="$align"><a:buNone/></a:pPr>'
      : '<a:pPr marL="${342900 + level * 457200}" indent="-342900" algn="l">'
            '<a:spcBef><a:spcPts val="900"/></a:spcBef>'
            '<a:buClr><a:srgbClr val="${_hex(bulletColor ?? color)}"/></a:buClr>'
            '<a:buFont typeface="Arial"/><a:buChar char="${level == 0 ? '•' : '–'}"/></a:pPr>';
  final rPr =
      '<a:rPr lang="ja-JP" altLang="en-US" sz="$size"${bold ? ' b="1"' : ''} dirty="0">'
      '<a:solidFill><a:srgbClr val="${_hex(color)}"/></a:solidFill>'
      '<a:latin typeface="Arial"/><a:ea typeface="Yu Gothic"/></a:rPr>';
  if (text.isEmpty) {
    return '<a:p>$pPr<a:endParaRPr lang="ja-JP" sz="$size"/></a:p>';
  }
  return '<a:p>$pPr<a:r>$rPr<a:t>${_x(text)}</a:t></a:r></a:p>';
}

String _slideXml(Slide s, SlideTheme th) {
  final shapes = StringBuffer();
  var id = 2;
  const m = 685800; // 余白（0.75インチ）
  switch (s.layout) {
    case SlideLayout.title:
      shapes.write(_rect(id++, m, 3429000, 1828800, 60960, th.accent));
      shapes.write(
        _textBox(
          id++,
          'Title',
          m,
          1600200,
          _slideW - 2 * m,
          1714500,
          _para(s.title, size: 4400, color: th.title, bold: true),
          anchor: 'b',
        ),
      );
      shapes.write(
        _textBox(
          id++,
          'Subtitle',
          m,
          3657600,
          _slideW - 2 * m,
          1371600,
          [for (final (_, t) in s.bullets) _para(t, size: 2000, color: th.text)]
              .join()
              .ifEmpty(_para('', size: 2000, color: th.text)),
        ),
      );
    case SlideLayout.section:
      shapes.write(_rect(id++, 0, 0, 228600, _slideH, th.accent));
      shapes.write(
        _textBox(
          id++,
          'Title',
          914400,
          2286000,
          _slideW - 1828800,
          1600200,
          _para(s.title, size: 4000, color: th.title, bold: true),
          anchor: 'ctr',
        ),
      );
      if (s.body.trim().isNotEmpty) {
        shapes.write(
          _textBox(
            id++,
            'Text',
            914400,
            3886200,
            _slideW - 1828800,
            1143000,
            [
              for (final (_, t) in s.bullets)
                _para(t, size: 2000, color: th.text),
            ].join(),
          ),
        );
      }
    case SlideLayout.content:
      shapes.write(
        _textBox(
          id++,
          'Title',
          m,
          381000,
          _slideW - 2 * m,
          1066800,
          _para(s.title, size: 3200, color: th.title, bold: true),
          anchor: 'b',
        ),
      );
      shapes.write(_rect(id++, m, 1478280, 1219200, 45720, th.accent));
      final items = s.bullets;
      shapes.write(
        _textBox(
          id++,
          'Body',
          m,
          1752600,
          _slideW - 2 * m,
          _slideH - 1752600 - m,
          items.isEmpty
              ? _para('', size: 2400, color: th.text)
              : [
                  for (final (lv, t) in items)
                    _para(
                      t,
                      size: lv == 0 ? 2400 : 2000,
                      color: th.text,
                      level: lv,
                      bulletColor: th.accent,
                    ),
                ].join(),
        ),
      );
  }
  return '$_xmlHead<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">'
      '<p:cSld><p:bg><p:bgPr><a:solidFill><a:srgbClr val="${_hex(th.bg)}"/></a:solidFill><a:effectLst/></p:bgPr></p:bg>'
      '<p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
      '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>'
      '$shapes</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>';
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

Uint8List buildPptx(String title, SlidesData deck, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final th = deck.colors;
  final slides = deck.slides.isEmpty
      ? [Slide(layout: SlideLayout.title, title: title)]
      : deck.slides;
  final files = <String, String>{
    '_rels/.rels': _rootRels.replaceFirst('%MAIN%', 'ppt/presentation.xml'),
    'docProps/core.xml': _core(title, t),
    'ppt/slideMasters/slideMaster1.xml': _master,
    'ppt/slideMasters/_rels/slideMaster1.xml.rels':
        '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="../theme/theme1.xml"/>'
        '</Relationships>',
    'ppt/slideLayouts/slideLayout1.xml': _layout,
    'ppt/slideLayouts/_rels/slideLayout1.xml.rels':
        '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>'
        '</Relationships>',
    'ppt/theme/theme1.xml': _theme,
  };
  final sldIds = StringBuffer();
  final presRels = StringBuffer(
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/theme" Target="theme/theme1.xml"/>',
  );
  final overrides = StringBuffer();
  for (var i = 0; i < slides.length; i++) {
    final n = i + 1;
    files['ppt/slides/slide$n.xml'] = _slideXml(slides[i], th);
    files['ppt/slides/_rels/slide$n.xml.rels'] =
        '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>'
        '</Relationships>';
    sldIds.write('<p:sldId id="${255 + n}" r:id="rId${n + 2}"/>');
    presRels.write(
      '<Relationship Id="rId${n + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide$n.xml"/>',
    );
    overrides.write(
      '<Override PartName="/ppt/slides/slide$n.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>',
    );
  }
  files['ppt/presentation.xml'] =
      '$_xmlHead<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
      'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" saveSubsetFonts="1">'
      '<p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/></p:sldMasterIdLst>'
      '<p:sldIdLst>$sldIds</p:sldIdLst>'
      '<p:sldSz cx="$_slideW" cy="$_slideH"/><p:notesSz cx="6858000" cy="9144000"/>'
      '<p:defaultTextStyle><a:defPPr><a:defRPr lang="ja-JP"/></a:defPPr></p:defaultTextStyle>'
      '</p:presentation>';
  files['ppt/_rels/presentation.xml.rels'] =
      '$_xmlHead<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">$presRels</Relationships>';
  files['[Content_Types].xml'] =
      '$_xmlHead<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>'
      '<Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>'
      '<Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>'
      '<Override PartName="/ppt/theme/theme1.xml" ContentType="application/vnd.openxmlformats-officedocument.theme+xml"/>'
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
      '$overrides</Types>';
  return _zip(files);
}

const _emptyTree =
    '<p:spTree><p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
    '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/><a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr></p:spTree>';

const _pns =
    'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
    'xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main"';

const _master =
    '$_xmlHead<p:sldMaster $_pns><p:cSld><p:bg><p:bgRef idx="1001"><a:schemeClr val="bg1"/></p:bgRef></p:bg>$_emptyTree</p:cSld>'
    '<p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>'
    '<p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>'
    '<p:txStyles><p:titleStyle><a:lvl1pPr><a:defRPr sz="4400"/></a:lvl1pPr></p:titleStyle>'
    '<p:bodyStyle><a:lvl1pPr><a:defRPr sz="2400"/></a:lvl1pPr></p:bodyStyle>'
    '<p:otherStyle><a:lvl1pPr><a:defRPr sz="1800"/></a:lvl1pPr></p:otherStyle></p:txStyles></p:sldMaster>';

const _layout =
    '$_xmlHead<p:sldLayout $_pns type="blank" preserve="1"><p:cSld name="Blank">$_emptyTree</p:cSld>'
    '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>';

const _theme =
    '$_xmlHead<a:theme xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" name="Tsuzuri">'
    '<a:themeElements><a:clrScheme name="Tsuzuri">'
    '<a:dk1><a:srgbClr val="000000"/></a:dk1><a:lt1><a:srgbClr val="FFFFFF"/></a:lt1>'
    '<a:dk2><a:srgbClr val="1F2937"/></a:dk2><a:lt2><a:srgbClr val="F3F4F6"/></a:lt2>'
    '<a:accent1><a:srgbClr val="2563EB"/></a:accent1><a:accent2><a:srgbClr val="16A34A"/></a:accent2>'
    '<a:accent3><a:srgbClr val="F59E0B"/></a:accent3><a:accent4><a:srgbClr val="DC2626"/></a:accent4>'
    '<a:accent5><a:srgbClr val="7C3AED"/></a:accent5><a:accent6><a:srgbClr val="0891B2"/></a:accent6>'
    '<a:hlink><a:srgbClr val="2563EB"/></a:hlink><a:folHlink><a:srgbClr val="7C3AED"/></a:folHlink>'
    '</a:clrScheme>'
    '<a:fontScheme name="Tsuzuri"><a:majorFont><a:latin typeface="Arial"/><a:ea typeface="Yu Gothic"/><a:cs typeface=""/></a:majorFont>'
    '<a:minorFont><a:latin typeface="Arial"/><a:ea typeface="Yu Gothic"/><a:cs typeface=""/></a:minorFont></a:fontScheme>'
    '<a:fmtScheme name="Tsuzuri"><a:fillStyleLst>'
    '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill>'
    '</a:fillStyleLst><a:lnStyleLst>'
    '<a:ln w="9525"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>'
    '<a:ln w="19050"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>'
    '<a:ln w="28575"><a:solidFill><a:schemeClr val="phClr"/></a:solidFill></a:ln>'
    '</a:lnStyleLst><a:effectStyleLst>'
    '<a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle><a:effectStyle><a:effectLst/></a:effectStyle>'
    '</a:effectStyleLst><a:bgFillStyleLst>'
    '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill><a:solidFill><a:schemeClr val="phClr"/></a:solidFill>'
    '</a:bgFillStyleLst></a:fmtScheme></a:themeElements></a:theme>';

/// 列の名前（テスト用に公開）
String colName(int i) => Expr.colName(i);
