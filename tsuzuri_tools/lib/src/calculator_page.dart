import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'expr.dart';

/// 電卓（ふつうの計算と関数電卓）。式をそのまま見ながら打てて、履歴が残る
class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  static const _historyKey = 'tools_calc_history';

  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _sci = false;
  bool _deg = true;
  num? _ans;
  String? _error;
  List<(String, String)> _history = [];

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() => setState(() => _error = null));
    _loadHistory();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getStringList(_historyKey) ?? const [];
      setState(() {
        _history = [
          for (final s in raw)
            if (s.contains('\u0001'))
              (s.split('\u0001')[0], s.split('\u0001')[1]),
        ];
      });
    } catch (_) {}
  }

  Future<void> _saveHistory() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_historyKey, [
        for (final (a, b) in _history.take(50)) '$a\u0001$b',
      ]);
    } catch (_) {}
  }

  /// 打っている途中の答え（計算できなければ null）
  String? get _preview {
    final t = _ctrl.text.trim();
    if (t.isEmpty || RegExp(r'^-?[\d.]+$').hasMatch(t)) return null;
    try {
      return Expr.format(Expr.eval(t, degrees: _deg, ans: _ans));
    } catch (_) {
      return null;
    }
  }

  void _insert(String s) {
    final v = _ctrl.value;
    final sel = v.selection.isValid
        ? v.selection
        : TextSelection.collapsed(offset: v.text.length);
    final text = v.text.replaceRange(sel.start, sel.end, s);
    // 関数は「sin(」まで入れて、かっこの中にカーソル
    _ctrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: sel.start + s.length),
    );
  }

  void _backspace() {
    final v = _ctrl.value;
    if (v.text.isEmpty) return;
    final sel = v.selection.isValid
        ? v.selection
        : TextSelection.collapsed(offset: v.text.length);
    if (sel.start != sel.end) {
      _ctrl.value = TextEditingValue(
        text: v.text.replaceRange(sel.start, sel.end, ''),
        selection: TextSelection.collapsed(offset: sel.start),
      );
      return;
    }
    if (sel.start == 0) return;
    // 「sin(」のような関数名はまとめて消す
    final before = v.text.substring(0, sel.start);
    final m = RegExp(r'(sqrt|asin|acos|atan|sin|cos|tan|log|ln|abs)\($')
        .firstMatch(before);
    final n = m != null ? m[0]!.length : 1;
    _ctrl.value = TextEditingValue(
      text: v.text.replaceRange(sel.start - n, sel.start, ''),
      selection: TextSelection.collapsed(offset: sel.start - n),
    );
  }

  void _equals() {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;
    try {
      final v = Expr.eval(t, degrees: _deg, ans: _ans);
      final s = Expr.format(v);
      setState(() {
        _ans = v;
        _history.insert(0, (t, s));
        if (_history.length > 50) _history.removeLast();
      });
      _ctrl.value = TextEditingValue(
        text: s,
        selection: TextSelection.collapsed(offset: s.length),
      );
      _saveHistory();
    } on ExprError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = '計算できません');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(
        title: const Text('電卓'),
        actions: [
          IconButton(
            tooltip: '履歴',
            icon: const Icon(Icons.history),
            onPressed: _history.isEmpty ? null : _showHistory,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (_history.isNotEmpty)
                          Flexible(
                            child: ListView(
                              reverse: true,
                              shrinkWrap: true,
                              children: [
                                for (final (q, a) in _history.take(4))
                                  InkWell(
                                    onTap: () => _insert(a),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        '$q = $a',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          color: cs.onSurfaceVariant,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        CallbackShortcuts(
                          bindings: {
                            const SingleActivator(LogicalKeyboardKey.enter):
                                _equals,
                            const SingleActivator(
                              LogicalKeyboardKey.numpadEnter,
                            ): _equals,
                          },
                          child: TextField(
                            key: const ValueKey('calc-input'),
                            controller: _ctrl,
                            focusNode: _focus,
                            autofocus: true,
                            // スマホでは画面のキーで打つ（ソフトキーボードを出さない）
                            keyboardType: TextInputType.none,
                            textAlign: TextAlign.right,
                            maxLines: 3,
                            minLines: 1,
                            style: TextStyle(
                              fontSize: _ctrl.text.length > 16 ? 26 : 38,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: '0',
                            ),
                            onSubmitted: (_) => _equals(),
                          ),
                        ),
                        SizedBox(
                          height: 26,
                          child: Text(
                            _error ?? (preview == null ? '' : '= $preview'),
                            key: const ValueKey('calc-preview'),
                            style: TextStyle(
                              fontSize: 18,
                              color: _error != null ? cs.error : cs.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      FilterChip(
                        key: const ValueKey('calc-sci'),
                        label: const Text('関数'),
                        selected: _sci,
                        onSelected: (v) => setState(() => _sci = v),
                      ),
                      const SizedBox(width: 8),
                      if (_sci)
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: true, label: Text('度')),
                            ButtonSegment(value: false, label: Text('ラジアン')),
                          ],
                          selected: {_deg},
                          onSelectionChanged: (s) =>
                              setState(() => _deg = s.first),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                if (_sci) _keys(_sciKeys, cs, small: true),
                _keys(_mainKeys, cs),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _sciKeys = [
    ['sin', 'cos', 'tan', 'π', 'e'],
    ['√', 'x²', 'x^y', 'log', 'ln'],
    ['asin', 'acos', 'atan', 'n!', 'Ans'],
  ];

  static const _mainKeys = [
    ['C', '(', ')', '⌫', '÷'],
    ['7', '8', '9', '%', '×'],
    ['4', '5', '6', '±', '−'],
    ['1', '2', '3', '.', '+'],
    ['0', '00', '='],
  ];

  Widget _keys(List<List<String>> rows, ColorScheme cs, {bool small = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          for (final row in rows)
            Row(
              children: [
                for (final k in row)
                  Expanded(
                    flex: k == '=' ? 3 : 1,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: SizedBox(
                        height: small ? 44 : 58,
                        child: _key(k, cs, small),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _key(String k, ColorScheme cs, bool small) {
    final isOp = const {'÷', '×', '−', '+', '%'}.contains(k);
    final isEq = k == '=';
    final isFn = small || const {'C', '(', ')', '⌫', '±'}.contains(k);
    final bg = isEq
        ? cs.primary
        : isOp
        ? cs.primaryContainer
        : isFn
        ? cs.surfaceContainerHighest
        : cs.surfaceContainerLow;
    final fg = isEq
        ? cs.onPrimary
        : isOp
        ? cs.onPrimaryContainer
        : cs.onSurface;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('calc-key-$k'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => _press(k),
        onLongPress: k == '⌫' ? () => _ctrl.clear() : null,
        child: Center(
          child: k == '⌫'
              ? Icon(Icons.backspace_outlined, color: fg)
              : Text(
                  k,
                  style: TextStyle(
                    fontSize: small ? 17 : 24,
                    fontWeight: isEq ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
        ),
      ),
    );
  }

  void _press(String k) {
    switch (k) {
      case 'C':
        _ctrl.clear();
      case '⌫':
        _backspace();
      case '=':
        _equals();
      case '±':
        final t = _ctrl.text.trim();
        if (t.isEmpty) {
          _insert('-');
        } else if (t.startsWith('-(') && t.endsWith(')')) {
          _ctrl.text = t.substring(2, t.length - 1);
        } else {
          _ctrl.text = '-($t)';
        }
      case 'x²':
        _insert('^2');
      case 'x^y':
        _insert('^');
      case 'n!':
        _insert('!');
      case 'Ans':
        _insert('ans');
      case 'π':
        _insert('π');
      case '√':
        _insert('√(');
      case 'sin' ||
          'cos' ||
          'tan' ||
          'asin' ||
          'acos' ||
          'atan' ||
          'log' ||
          'ln':
        _insert('$k(');
      default:
        _insert(k);
    }
    // 画面のキーを押したあとも、パソコンのキーボードで続けて打てるように
    if (!_focus.hasFocus) _focus.requestFocus();
  }

  void _showHistory() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('計算の履歴'),
              subtitle: const Text('タップすると、答えを式に入れます'),
              trailing: TextButton(
                onPressed: () {
                  setState(() => _history = []);
                  _saveHistory();
                  Navigator.pop(ctx);
                },
                child: const Text('すべて消す'),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (q, a) in _history)
                    ListTile(
                      dense: true,
                      title: Text(q),
                      trailing: Text(
                        '= $a',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onTap: () {
                        _insert(a);
                        Navigator.pop(ctx);
                      },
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
