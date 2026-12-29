import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'export_menu.dart';
import 'model.dart';
import 'office_list_page.dart' show askFileName;
import 'ooxml.dart';
import 'store.dart';

/// 1枚のスライドの見た目（書き出す .pptx と同じ配置。1280×720 で描いて縮める）
class SlideView extends StatelessWidget {
  const SlideView({super.key, required this.slide, required this.theme});

  final Slide slide;
  final SlideTheme theme;

  static Color _c(int rgb) => Color(0xFF000000 | rgb);

  @override
  Widget build(BuildContext context) {
    final th = theme;
    const w = 1280.0, h = 720.0, m = 72.0;
    // .pptx の pt → この絵の px（1280px ＝ 960pt）
    double pt(double v) => v * 4 / 3;
    Text line(
      String t,
      double size,
      int color, {
      bool bold = false,
      TextAlign align = TextAlign.left,
    }) => Text(
      t,
      textAlign: align,
      style: TextStyle(
        fontSize: pt(size),
        color: _c(color),
        fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
        height: 1.25,
      ),
    );
    final bullets = slide.bullets;
    final children = <Widget>[];
    switch (slide.layout) {
      case SlideLayout.title:
        children.addAll([
          Positioned(
            left: m,
            right: m,
            top: 168,
            height: 192,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: line(
                slide.title.isEmpty ? 'タイトル' : slide.title,
                44,
                slide.title.isEmpty ? th.text : th.title,
                bold: true,
              ),
            ),
          ),
          Positioned(
            left: m,
            top: 360,
            width: 192,
            height: 6,
            child: ColoredBox(color: _c(th.accent)),
          ),
          Positioned(
            left: m,
            right: m,
            top: 384,
            height: 144,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final (_, t) in bullets) line(t, 20, th.text)],
            ),
          ),
        ]);
      case SlideLayout.section:
        children.addAll([
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 24,
            child: ColoredBox(color: _c(th.accent)),
          ),
          Positioned(
            left: 96,
            right: 96,
            top: 240,
            height: 168,
            child: Align(
              alignment: Alignment.centerLeft,
              child: line(
                slide.title.isEmpty ? '区切りの見出し' : slide.title,
                40,
                th.title,
                bold: true,
              ),
            ),
          ),
          Positioned(
            left: 96,
            right: 96,
            top: 408,
            height: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final (_, t) in bullets) line(t, 20, th.text)],
            ),
          ),
        ]);
      case SlideLayout.content:
        children.addAll([
          Positioned(
            left: m,
            right: m,
            top: 40,
            height: 112,
            child: Align(
              alignment: Alignment.bottomLeft,
              child: line(
                slide.title.isEmpty ? 'タイトル' : slide.title,
                32,
                th.title,
                bold: true,
              ),
            ),
          ),
          Positioned(
            left: m,
            top: 155,
            width: 128,
            height: 5,
            child: ColoredBox(color: _c(th.accent)),
          ),
          Positioned(
            left: m,
            right: m,
            top: 184,
            bottom: m,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (lv, t) in bullets)
                  Padding(
                    padding: EdgeInsets.only(left: lv * 48.0, top: 14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 36,
                          child: line(
                            lv == 0 ? '•' : '–',
                            lv == 0 ? 24 : 20,
                            th.accent,
                          ),
                        ),
                        Expanded(child: line(t, lv == 0 ? 24 : 20, th.text)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ]);
    }
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: FittedBox(
        child: SizedBox(
          width: w,
          height: h,
          child: ClipRect(
            child: DecoratedBox(
              decoration: BoxDecoration(color: _c(th.bg)),
              child: Stack(children: children),
            ),
          ),
        ),
      ),
    );
  }
}

/// プレゼン（スライドを作って、そのまま発表もできる）
class SlidesEditorPage extends StatefulWidget {
  const SlidesEditorPage({super.key, required this.store, required this.file});

  final OfficeStore store;
  final OfficeFile file;

  @override
  State<SlidesEditorPage> createState() => _SlidesEditorPageState();
}

class _SlidesEditorPageState extends State<SlidesEditorPage> {
  late final SlidesData _deck = SlidesData.fromJson(widget.file.data);
  int _cur = 0;
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _notes = TextEditingController();
  late final _saver = Debouncer(_save);

  @override
  void initState() {
    super.initState();
    if (_deck.slides.isEmpty) {
      _deck.slides.add(
        Slide(layout: SlideLayout.title, title: widget.file.title),
      );
    }
    _load();
  }

  @override
  void dispose() {
    _saver.flush();
    _title.dispose();
    _body.dispose();
    _notes.dispose();
    super.dispose();
  }

  Slide get _slide => _deck.slides[_cur];

  void _load() {
    _title.text = _slide.title;
    _body.text = _slide.body;
    _notes.text = _slide.notes;
  }

  Future<void> _save() async {
    widget.file.data = _deck.toJson();
    await widget.store.save(widget.file);
  }

  void _go(int i) {
    setState(() {
      _cur = i.clamp(0, _deck.slides.length - 1);
      _load();
    });
  }

  void _add(SlideLayout l) {
    setState(() {
      _deck.slides.insert(_cur + 1, Slide(layout: l));
      _cur++;
      _load();
    });
    _saver();
  }

  void _slideMenu(String v) {
    setState(() {
      switch (v) {
        case 'dup':
          final s = _slide;
          _deck.slides.insert(
            _cur + 1,
            Slide(
              layout: s.layout,
              title: s.title,
              body: s.body,
              notes: s.notes,
            ),
          );
          _cur++;
        case 'left':
          if (_cur > 0) {
            final s = _deck.slides.removeAt(_cur);
            _deck.slides.insert(--_cur, s);
          }
        case 'right':
          if (_cur < _deck.slides.length - 1) {
            final s = _deck.slides.removeAt(_cur);
            _deck.slides.insert(++_cur, s);
          }
        case 'delete':
          if (_deck.slides.length > 1) {
            _deck.slides.removeAt(_cur);
            if (_cur >= _deck.slides.length) _cur = _deck.slides.length - 1;
          }
      }
      _load();
    });
    _saver();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      onPopInvokedWithResult: (_, _) => _saver.flush(),
      child: Scaffold(
        appBar: AppBar(
          title: InkWell(
            onTap: () async {
              final t = await askFileName(context, widget.file.title);
              if (t == null) return;
              setState(() => widget.file.title = t);
              _saver();
            },
            child: Text(widget.file.title, overflow: TextOverflow.ellipsis),
          ),
          actions: [
            PopupMenuButton<int>(
              key: const ValueKey('slides-theme'),
              tooltip: '色の組み合わせ',
              icon: const Icon(Icons.palette_outlined),
              onSelected: (i) {
                setState(() => _deck.theme = i);
                _saver();
              },
              itemBuilder: (_) => [
                for (final (i, t) in SlideTheme.all.indexed)
                  PopupMenuItem(
                    value: i,
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 18,
                          decoration: BoxDecoration(
                            color: SlideView._c(t.bg),
                            border: Border.all(color: cs.outlineVariant),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          alignment: Alignment.bottomLeft,
                          child: Container(
                            width: 14,
                            height: 4,
                            color: SlideView._c(t.accent),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(t.name),
                        if (i == _deck.theme) ...[
                          const Spacer(),
                          const Icon(Icons.check, size: 18),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
            IconButton(
              key: const ValueKey('slides-play'),
              tooltip: '発表する',
              icon: const Icon(Icons.play_arrow),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => SlideShowPage(deck: _deck, start: _cur),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('slides-export'),
              tooltip: '書き出す',
              icon: const Icon(Icons.ios_share),
              onPressed: () async {
                await _save();
                if (!context.mounted) return;
                await showExportMenu(
                  context,
                  title: widget.file.title,
                  options: [
                    ExportOption(
                      'PowerPoint ファイル（.pptx）',
                      'PowerPoint・Google スライド・Keynote で開けます',
                      Icons.slideshow_outlined,
                      'pptx',
                      () => buildPptx(widget.file.title, _deck),
                    ),
                  ],
                  copyText: () => [
                    for (final s in _deck.slides)
                      [
                        s.title,
                        for (final (_, t) in s.bullets) '・$t',
                      ].join('\n'),
                  ].join('\n\n'),
                );
              },
            ),
          ],
        ),
        body: Column(
          children: [
            // スライドの一覧
            Container(
              height: 96,
              color: cs.surfaceContainerLow,
              child: ListView(
                key: const ValueKey('slides-strip'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                children: [
                  for (final (i, s) in _deck.slides.indexed)
                    GestureDetector(
                      key: ValueKey('slide-thumb-$i'),
                      onTap: () => _go(i),
                      child: Container(
                        width: 128,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: i == _cur ? cs.primary : cs.outlineVariant,
                            width: i == _cur ? 3 : 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Stack(
                          children: [
                            SlideView(slide: s, theme: _deck.colors),
                            Positioned(
                              left: 3,
                              bottom: 2,
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: SlideView._c(_deck.colors.text),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  PopupMenuButton<SlideLayout>(
                    key: const ValueKey('slides-add'),
                    tooltip: 'スライドを足す',
                    onSelected: _add,
                    itemBuilder: (_) => [
                      for (final l in SlideLayout.values)
                        PopupMenuItem(value: l, child: Text(l.label)),
                    ],
                    child: Container(
                      width: 72,
                      decoration: BoxDecoration(
                        border: Border.all(color: cs.outlineVariant),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.add),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: [
                      Material(
                        elevation: 2,
                        child: SlideView(slide: _slide, theme: _deck.colors),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<SlideLayout>(
                              showSelectedIcon: false,
                              segments: [
                                for (final l in SlideLayout.values)
                                  ButtonSegment(
                                    value: l,
                                    label: Text(
                                      l.label,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              selected: {_slide.layout},
                              onSelectionChanged: (s) {
                                setState(() => _slide.layout = s.first);
                                _saver();
                              },
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'このスライド',
                            onSelected: _slideMenu,
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'dup', child: Text('複製する')),
                              PopupMenuItem(
                                value: 'left',
                                child: Text('前へ動かす'),
                              ),
                              PopupMenuItem(
                                value: 'right',
                                child: Text('後ろへ動かす'),
                              ),
                              PopupMenuItem(value: 'delete', child: Text('消す')),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const ValueKey('slide-title'),
                        controller: _title,
                        decoration: const InputDecoration(
                          labelText: 'タイトル',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) {
                          setState(() => _slide.title = v);
                          _saver();
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const ValueKey('slide-body'),
                        controller: _body,
                        minLines: 4,
                        maxLines: 12,
                        decoration: InputDecoration(
                          labelText: _slide.layout == SlideLayout.content
                              ? '箇条書き'
                              : 'サブタイトル',
                          helperText: _slide.layout == SlideLayout.content
                              ? '1行が1つの項目。行のはじめにスペースを2つ入れると、1段下がります'
                              : null,
                          helperMaxLines: 2,
                          border: const OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        onChanged: (v) {
                          setState(() => _slide.body = v);
                          _saver();
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _notes,
                        minLines: 2,
                        maxLines: 6,
                        decoration: const InputDecoration(
                          labelText: '発表メモ（スライドには出ません）',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        onChanged: (v) {
                          _slide.notes = v;
                          _saver();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 発表（画面いっぱいにスライドを出す。タップ・矢印キーで進む）
class SlideShowPage extends StatefulWidget {
  const SlideShowPage({super.key, required this.deck, this.start = 0});

  final SlidesData deck;
  final int start;

  @override
  State<SlideShowPage> createState() => _SlideShowPageState();
}

class _SlideShowPageState extends State<SlideShowPage> {
  late final _page = PageController(initialPage: widget.start);
  late int _i = widget.start;
  bool _notes = false;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _step(int d) {
    final j = _i + d;
    if (j < 0 || j >= widget.deck.slides.length) return;
    _page.animateToPage(
      j,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final slides = widget.deck.slides;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.space): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () => _step(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.pageUp): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.pop(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Stack(
              children: [
                PageView.builder(
                  key: const ValueKey('slideshow'),
                  controller: _page,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _i = i),
                  itemBuilder: (_, i) => LayoutBuilder(
                    builder: (_, box) => GestureDetector(
                      onTapUp: (d) {
                        final w = box.maxWidth;
                        _step(d.localPosition.dx < w / 3 ? -1 : 1);
                      },
                      child: Center(
                        child: SlideView(
                          slide: slides[i],
                          theme: widget.deck.colors,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  top: 4,
                  child: IconButton(
                    tooltip: '発表をおわる',
                    color: Colors.white70,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 4,
                  child: Row(
                    children: [
                      if (slides[_i].notes.isNotEmpty)
                        IconButton(
                          tooltip: '発表メモ',
                          color: Colors.white70,
                          icon: const Icon(Icons.speaker_notes_outlined),
                          onPressed: () => setState(() => _notes = !_notes),
                        ),
                      Text(
                        '${_i + 1} / ${slides.length}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ),
                ),
                if (_notes && slides[_i].notes.isNotEmpty)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      color: const Color(0xCC000000),
                      child: Text(
                        slides[_i].notes,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                        ),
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
}
