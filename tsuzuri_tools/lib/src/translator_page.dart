import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'translate.dart';

/// 文章の翻訳（日本語・英語・中国語・韓国語・フランス語・イタリア語・ポルトガル語・スペイン語 ほか）
class TranslatorPage extends StatefulWidget {
  const TranslatorPage({super.key, this.engine, this.offline});

  /// 翻訳のエンジン（省略すると MyMemory）
  final TranslateEngine? engine;

  /// ネットがないときの訳し方（端末の辞書で単語を訳すなど）。訳せなければ null
  final Future<String?> Function(String text, String from, String to)? offline;

  @override
  State<TranslatorPage> createState() => _TranslatorPageState();
}

class _TranslatorPageState extends State<TranslatorPage> {
  static const _prefsKey = 'tools_translate_langs';
  static const _historyKey = 'tools_translate_history';
  static const _maxChars = 3000;

  late final TranslateEngine _engine = widget.engine ?? MyMemoryEngine();
  final _input = TextEditingController();
  TransLang _from = TransLang.auto;
  TransLang _to = TransLang.of('en');
  String _result = '';
  String? _error;
  bool _busy = false;
  String? _detected;

  /// 端末の辞書で訳したか
  bool _offline = false;
  List<(String, String, String, String)> _history = [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final l = p.getStringList(_prefsKey);
      final h = p.getStringList(_historyKey) ?? const [];
      setState(() {
        if (l != null && l.length == 2) {
          _from = TransLang.of(l[0]);
          _to = TransLang.of(l[1]);
        }
        _history = [
          for (final s in h)
            if (s.split('\u0001').length == 4)
              (
                s.split('\u0001')[0],
                s.split('\u0001')[1],
                s.split('\u0001')[2],
                s.split('\u0001')[3],
              ),
        ];
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_prefsKey, [_from.code, _to.code]);
      await p.setStringList(_historyKey, [
        for (final (a, b, c, d) in _history.take(30))
          '$a\u0001$b\u0001$c\u0001$d',
      ]);
    } catch (_) {}
  }

  Future<void> _translate() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final id = ++_request;
    final from = _from == TransLang.auto ? detectLang(text) : _from.code;
    setState(() {
      _busy = true;
      _error = null;
      _detected = _from == TransLang.auto ? from : null;
      _offline = false;
    });
    // 自動判定で入力と同じ言語になったら、日本語⇔英語に切りかえる
    var to = _to.code;
    if (to == from) to = from == 'ja' ? 'en' : 'ja';
    try {
      final r = await _engine.translate(text, from: from, to: to);
      if (id != _request || !mounted) return;
      setState(() {
        _result = r;
        _busy = false;
        if (to != _to.code) _to = TransLang.of(to);
        _history.removeWhere((h) => h.$1 == text && h.$4 == to);
        _history.insert(0, (text, r, from, to));
        if (_history.length > 30) _history.removeLast();
      });
      _save();
    } on TranslateError catch (e) {
      // ネットがなければ、端末の辞書で訳す
      String? off;
      if (widget.offline != null) {
        try {
          off = await widget.offline!(text, from, to);
        } catch (_) {}
      }
      if (id != _request || !mounted) return;
      if (off != null) {
        setState(() {
          _result = off!;
          _offline = true;
          _busy = false;
          if (to != _to.code) _to = TransLang.of(to);
        });
        return;
      }
      setState(() {
        _error = widget.offline == null
            ? e.message
            : '${e.message}\nネットがないときは、オフライン検索のデータで単語だけを訳せます（日本語・英語・中国語・韓国語・フランス語・イタリア語）。';
        _busy = false;
      });
    } catch (_) {
      if (id != _request || !mounted) return;
      setState(() {
        _error = '翻訳できませんでした。少し時間をおいて、もう一度ためしてください。';
        _busy = false;
      });
    }
  }

  void _swap() {
    final from = _from == TransLang.auto
        ? TransLang.of(_detected ?? detectLang(_input.text))
        : _from;
    setState(() {
      _from = _to;
      _to = from;
      if (_result.isNotEmpty) {
        _input.text = _result;
        _result = '';
      }
    });
    _save();
  }

  Future<void> _pick({required bool source}) async {
    final langs = [if (source) TransLang.auto, ...TransLang.all];
    final picked = await showModalBottomSheet<TransLang>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            ListTile(
              title: Text(
                source ? '翻訳する前の言語' : '翻訳したあとの言語',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            for (final l in langs)
              ListTile(
                key: ValueKey('lang-${l.code}'),
                title: Text(l.name),
                trailing: (source ? _from : _to) == l
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, l),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      if (source) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
    _save();
    if (_input.text.trim().isNotEmpty) _translate();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final over = _input.text.length > _maxChars;
    return Scaffold(
      appBar: AppBar(title: const Text('翻訳')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _langButton(
                        key: const ValueKey('trans-from'),
                        label: _from == TransLang.auto && _detected != null
                            ? '自動（${TransLang.of(_detected!).name}）'
                            : _from.name,
                        onTap: () => _pick(source: true),
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('trans-swap'),
                      tooltip: '入れかえる',
                      onPressed: _swap,
                      icon: const Icon(Icons.swap_horiz),
                    ),
                    Expanded(
                      child: _langButton(
                        key: const ValueKey('trans-to'),
                        label: _to.name,
                        onTap: () => _pick(source: false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final code in const [
                      'en',
                      'ja',
                      'zh-CN',
                      'ko',
                      'fr',
                      'es',
                      'de',
                      'it',
                      'pt',
                    ])
                      ChoiceChip(
                        key: ValueKey('trans-quick-$code'),
                        label: Text(TransLang.of(code).name.split('（').first),
                        selected: _to.code == code,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) {
                          setState(() => _to = TransLang.of(code));
                          _save();
                          if (_input.text.trim().isNotEmpty) _translate();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 6, 6),
                    child: Column(
                      children: [
                        TextField(
                          key: const ValueKey('trans-input'),
                          controller: _input,
                          minLines: 4,
                          maxLines: 12,
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            hintText: '翻訳したい文を入れてください',
                          ),
                        ),
                        Row(
                          children: [
                            Text(
                              '${_input.text.length} / $_maxChars',
                              style: TextStyle(
                                fontSize: 12,
                                color: over ? cs.error : cs.onSurfaceVariant,
                              ),
                            ),
                            const Spacer(),
                            if (_input.text.isNotEmpty)
                              IconButton(
                                tooltip: '消す',
                                onPressed: () => setState(() {
                                  _input.clear();
                                  _result = '';
                                  _error = null;
                                  _detected = null;
                                }),
                                icon: const Icon(Icons.close),
                              ),
                            IconButton(
                              tooltip: 'はりつける',
                              onPressed: () async {
                                final d = await Clipboard.getData('text/plain');
                                if (d?.text != null) _input.text = d!.text!;
                              },
                              icon: const Icon(Icons.content_paste),
                            ),
                            const SizedBox(width: 4),
                            FilledButton.icon(
                              key: const ValueKey('trans-go'),
                              onPressed:
                                  _busy || over || _input.text.trim().isEmpty
                                  ? null
                                  : _translate,
                              icon: const Icon(Icons.translate),
                              label: const Text('翻訳する'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_busy) const LinearProgressIndicator(),
                if (_error != null)
                  Card(
                    color: cs.errorContainer,
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _error!,
                        key: const ValueKey('trans-error'),
                        style: TextStyle(color: cs.onErrorContainer),
                      ),
                    ),
                  ),
                if (_result.isNotEmpty && _error == null)
                  Card(
                    color: cs.secondaryContainer,
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _to.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: cs.onSecondaryContainer,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            _result,
                            key: const ValueKey('trans-result'),
                            style: TextStyle(
                              fontSize: 18,
                              height: 1.5,
                              color: cs.onSecondaryContainer,
                            ),
                          ),
                          Row(
                            children: [
                              Text(
                                _offline
                                    ? '翻訳：端末の辞書（オフライン・単語だけ）'
                                    : '翻訳：${_engine.name}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: cs.onSecondaryContainer,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'コピー',
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: _result),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('コピーしました')),
                                  );
                                },
                                icon: const Icon(Icons.copy),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Text(
                        '最近の翻訳',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setState(() => _history = []);
                          _save();
                        },
                        child: const Text('消す'),
                      ),
                    ],
                  ),
                  for (final (src, dst, from, to) in _history.take(10))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        src,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${TransLang.of(to).name}：$dst',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => setState(() {
                        _input.text = src;
                        _result = dst;
                        _from = TransLang.of(from);
                        _to = TransLang.of(to);
                        _error = null;
                      }),
                    ),
                ],
                const SizedBox(height: 16),
                Text(
                  '${_engine.notice}\n機械翻訳なので、まちがえることがあります。大事な文は確かめてから使ってください。',
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _langButton({
    required Key key,
    required String label,
    required VoidCallback onTap,
  }) => OutlinedButton(
    key: key,
    onPressed: onTap,
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        const Icon(Icons.arrow_drop_down),
      ],
    ),
  );
}
