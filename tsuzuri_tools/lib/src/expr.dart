/// 数式の計算（電卓と表計算で共通に使う）。
///
/// 四則演算・べき乗（^）・パーセント（%）・階乗（!）・かっこ・関数（sin, sqrt, log …）・
/// 定数（π, e）に加えて、表計算ではセル（A1）と範囲（A1:B3）、比較（= < > <= >= <>）、
/// SUM / AVERAGE / MIN / MAX / COUNT / ROUND / IF などを使える。
library;

import 'dart:math' as math;

/// 計算できなかったとき
class ExprError implements Exception {
  const ExprError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// セルの値を返す（空なら null、文字なら String、数なら num）
typedef CellResolver = Object? Function(int col, int row);

class Expr {
  Expr._(this._src, this._degrees, this._cells, this._ans);

  final String _src;
  final bool _degrees;
  final CellResolver? _cells;
  final num? _ans;
  int _i = 0;

  /// [src] を計算する。[degrees] なら三角関数は度、[cells] があればセル参照を使える
  static num eval(
    String src, {
    bool degrees = true,
    CellResolver? cells,
    num? ans,
  }) {
    final n = _num(evalAny(src, degrees: degrees, cells: cells, ans: ans));
    if (n.isNaN) throw const ExprError('計算できません');
    if (n.isInfinite) throw const ExprError('答えが大きすぎます（または0で割っています）');
    return n;
  }

  /// 計算した値をそのまま返す（数・文字・真偽。表計算の IF で文字を返すときなど）
  static Object? evalAny(
    String src, {
    bool degrees = true,
    CellResolver? cells,
    num? ans,
  }) {
    final p = Expr._(_normalize(src), degrees, cells, ans);
    final v = p._compare();
    p._skip();
    if (p._i < p._src.length) {
      throw ExprError('「${p._src.substring(p._i)}」が読めません');
    }
    if (v is List) throw const ExprError('範囲は SUM などの関数の中で使ってください');
    if (v is num && (v.isNaN || v.isInfinite)) {
      throw const ExprError('計算できません');
    }
    return v;
  }

  /// 見た目の記号を、計算用の記号に
  static String _normalize(String s) => s
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll('−', '-')
      .replaceAll('－', '-')
      .replaceAll('＋', '+')
      .replaceAll('（', '(')
      .replaceAll('）', ')')
      .replaceAll('，', ',')
      .replaceAll('π', 'pi')
      .replaceAll('√', 'sqrt');

  void _skip() {
    while (_i < _src.length && _src[_i].trim().isEmpty) {
      _i++;
    }
  }

  bool _eat(String t) {
    _skip();
    if (_src.startsWith(t, _i)) {
      _i += t.length;
      return true;
    }
    return false;
  }

  static num _num(Object? v) {
    if (v == null) return 0;
    if (v is num) return v;
    if (v is bool) return v ? 1 : 0;
    if (v is List) throw const ExprError('範囲は SUM などの関数の中で使ってください');
    if (v.toString().trim().isEmpty) return 0;
    final n = num.tryParse(v.toString().trim());
    if (n == null) throw ExprError('「$v」は数ではありません');
    return n;
  }

  // 比較（いちばん弱い）
  Object? _compare() {
    var a = _sum();
    while (true) {
      _skip();
      String? op;
      for (final o in const ['<=', '>=', '<>', '=', '<', '>']) {
        if (_src.startsWith(o, _i)) {
          op = o;
          break;
        }
      }
      if (op == null) return a;
      _i += op.length;
      final b = _sum();
      if (op == '=' || op == '<>') {
        final same = _same(a, b);
        a = op == '=' ? same : !same;
        continue;
      }
      final x = _num(a), y = _num(b);
      a = switch (op) {
        '<=' => x <= y,
        '>=' => x >= y,
        '<>' => x != y,
        '=' => x == y,
        '<' => x < y,
        _ => x > y,
      };
    }
  }

  /// = と <> の比べ方（どちらも数なら数で、そうでなければ文字で。空は "" と同じ）
  static bool _same(Object? a, Object? b) {
    String t(Object? v) => v == null ? '' : v.toString().trim();
    final x = num.tryParse(t(a)), y = num.tryParse(t(b));
    if (a is num || b is num || (x != null && y != null)) {
      if (x != null && y != null) return x == y;
      if (a is num && y != null) return a == y;
      if (b is num && x != null) return x == b;
    }
    return t(a) == t(b);
  }

  Object? _sum() {
    var a = _product();
    while (true) {
      if (_eat('+')) {
        a = _num(a) + _num(_product());
      } else if (_eat('-')) {
        a = _num(a) - _num(_product());
      } else {
        return a;
      }
    }
  }

  Object? _product() {
    var a = _unary();
    while (true) {
      _skip();
      if (_eat('*')) {
        a = _num(a) * _num(_unary());
      } else if (_eat('/')) {
        final b = _num(_unary());
        if (b == 0) throw const ExprError('0 で割ることはできません');
        a = _num(a) / b;
      } else if (_i < _src.length && _startsFactor()) {
        // 2pi、3(4+1)、2sqrt(9) のようなかけ算の省略
        a = _num(a) * _num(_unary());
      } else {
        return a;
      }
    }
  }

  bool _startsFactor() {
    final c = _src[_i];
    return c == '(' || RegExp(r'[a-zA-Z]').hasMatch(c);
  }

  Object? _unary() {
    if (_eat('-')) return -_num(_unary());
    if (_eat('+')) return _num(_unary());
    return _power();
  }

  Object? _power() {
    final base = _postfix();
    if (_eat('^')) {
      // 右から：2^3^2 = 2^(3^2)
      final e = _num(_unary());
      return math.pow(_num(base), e);
    }
    return base;
  }

  Object? _postfix() {
    var v = _atom();
    while (true) {
      if (_eat('!')) {
        v = _factorial(_num(v));
      } else if (_eat('%')) {
        v = _num(v) / 100;
      } else {
        return v;
      }
    }
  }

  static num _factorial(num n) {
    if (n < 0 || n != n.roundToDouble()) {
      throw const ExprError('階乗（!）は0以上の整数だけです');
    }
    if (n > 170) throw const ExprError('答えが大きすぎます');
    var r = 1.0;
    for (var k = 2; k <= n; k++) {
      r *= k;
    }
    return r;
  }

  Object? _atom() {
    _skip();
    if (_i >= _src.length) throw const ExprError('式が途中で終わっています');
    if (_eat('(')) {
      final v = _compare();
      if (!_eat(')')) throw const ExprError('かっこ「)」が足りません');
      return v;
    }
    if (_eat('"')) {
      final end = _src.indexOf('"', _i);
      if (end < 0) throw const ExprError('「"」が閉じていません');
      final s = _src.substring(_i, end);
      _i = end + 1;
      return s;
    }
    final num = RegExp(r'(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?')
        .matchAsPrefix(_src, _i);
    if (num != null) {
      _i = num.end;
      return double.parse(num[0]!);
    }
    final id = RegExp(r'[a-zA-Z_][a-zA-Z_0-9]*').matchAsPrefix(_src, _i);
    if (id == null) throw ExprError('「${_src[_i]}」が読めません');
    final name = id[0]!;
    // セル・範囲（A1、B12、A1:C3）
    final cell = RegExp(r'^\$?([A-Za-z]{1,2})\$?(\d+)$').firstMatch(name);
    if (_cells != null && cell != null) {
      _i = id.end;
      final c1 = colIndex(cell[1]!), r1 = int.parse(cell[2]!) - 1;
      _skip();
      if (_src.startsWith(':', _i)) {
        _i++;
        _skip();
        final m2 = RegExp(r'\$?([A-Za-z]{1,2})\$?(\d+)')
            .matchAsPrefix(_src, _i);
        if (m2 == null) throw const ExprError('範囲の終わりが読めません');
        _i = m2.end;
        final c2 = colIndex(m2[1]!), r2 = int.parse(m2[2]!) - 1;
        return [
          for (var r = math.min(r1, r2); r <= math.max(r1, r2); r++)
            for (var c = math.min(c1, c2); c <= math.max(c1, c2); c++)
              _cells(c, r),
        ];
      }
      return _cells(c1, r1);
    }
    _i = id.end;
    final lower = name.toLowerCase();
    _skip();
    if (_src.startsWith('(', _i)) {
      _i++;
      final args = <Object?>[];
      _skip();
      if (!_eat(')')) {
        do {
          args.add(_compare());
        } while (_eat(',') || _eat(';'));
        if (!_eat(')')) throw const ExprError('かっこ「)」が足りません');
      }
      return _call(lower, args);
    }
    return switch (lower) {
      'pi' => math.pi,
      'e' => math.e,
      'ans' => _ans ?? 0,
      'true' => true,
      'false' => false,
      _ => throw ExprError('「$name」がわかりません'),
    };
  }

  /// 関数の引数を数の並びにする（範囲は広げ、空・文字は飛ばす）
  static List<num> _flat(List<Object?> args) {
    final out = <num>[];
    void add(Object? v, {required bool strict}) {
      if (v == null) return;
      if (v is List) {
        for (final x in v) {
          add(x, strict: false);
        }
        return;
      }
      if (v is num) {
        out.add(v);
      } else if (v is bool) {
        out.add(v ? 1 : 0);
      } else {
        final n = num.tryParse(v.toString().trim());
        if (n != null) {
          out.add(n);
        } else if (strict) {
          throw ExprError('「$v」は数ではありません');
        }
      }
    }

    for (final a in args) {
      add(a, strict: true);
    }
    return out;
  }

  num _rad(num x) => _degrees ? x * math.pi / 180 : x;
  num _deg(num x) => _degrees ? x * 180 / math.pi : x;

  Object? _call(String f, List<Object?> args) {
    num one() {
      if (args.length != 1) throw ExprError('$f は1つの数をとります');
      return _num(args.first);
    }

    switch (f) {
      case 'sum':
        return _flat(args).fold<num>(0, (a, b) => a + b);
      case 'average':
      case 'avg':
      case 'mean':
        final xs = _flat(args);
        if (xs.isEmpty) throw const ExprError('平均する数がありません');
        return xs.fold<num>(0, (a, b) => a + b) / xs.length;
      case 'min':
        final xs = _flat(args);
        return xs.isEmpty ? 0 : xs.reduce(math.min);
      case 'max':
        final xs = _flat(args);
        return xs.isEmpty ? 0 : xs.reduce(math.max);
      case 'count':
        return _flat(args).length;
      case 'product':
        return _flat(args).fold<num>(1, (a, b) => a * b);
      case 'round':
      case 'rounddown':
      case 'roundup':
        if (args.isEmpty || args.length > 2) {
          throw ExprError('$f は（数, けた）をとります');
        }
        final x = _num(args[0]);
        final d = args.length > 1 ? _num(args[1]).toInt() : 0;
        final k = math.pow(10, d);
        final v = x * k;
        final r = f == 'round'
            ? (v.abs() + 0.5).floor() * v.sign
            : f == 'roundup'
            ? v.abs().ceil() * v.sign
            : v.abs().floor() * v.sign;
        return r / k;
      case 'if':
        if (args.length < 2 || args.length > 3) {
          throw const ExprError('IF は（条件, 正しいとき, ちがうとき）をとります');
        }
        return _num(args[0]) != 0
            ? args[1]
            : (args.length > 2 ? args[2] : false);
      case 'abs':
        return one().abs();
      case 'sqrt':
        final x = one();
        if (x < 0) throw const ExprError('負の数の √ は計算できません');
        return math.sqrt(x);
      case 'cbrt':
        final x = one();
        return x < 0 ? -math.pow(-x, 1 / 3) : math.pow(x, 1 / 3);
      case 'sin':
        return _clean(math.sin(_rad(one())));
      case 'cos':
        return _clean(math.cos(_rad(one())));
      case 'tan':
        final x = one();
        if (_degrees && ((x - 90) % 180) == 0) {
          throw const ExprError('tan 90° は計算できません');
        }
        return _clean(math.tan(_rad(x)));
      case 'asin':
        return _deg(math.asin(one()));
      case 'acos':
        return _deg(math.acos(one()));
      case 'atan':
        return _deg(math.atan(one()));
      case 'log':
        if (args.length == 2) {
          return math.log(_num(args[1])) / math.log(_num(args[0]));
        }
        final x = one();
        if (x <= 0) throw const ExprError('log は正の数だけです');
        return math.log(x) / math.ln10;
      case 'ln':
        final x = one();
        if (x <= 0) throw const ExprError('ln は正の数だけです');
        return math.log(x);
      case 'exp':
        return math.exp(one());
      case 'floor':
      case 'int':
        return one().floor();
      case 'ceil':
        return one().ceil();
      case 'mod':
        if (args.length != 2) throw const ExprError('MOD は（数, 割る数）をとります');
        final b = _num(args[1]);
        if (b == 0) throw const ExprError('0 で割ることはできません');
        return _num(args[0]) % b;
      case 'power':
        if (args.length != 2) throw const ExprError('POWER は（数, 指数）をとります');
        return math.pow(_num(args[0]), _num(args[1]));
      case 'pi':
        return math.pi;
    }
    throw ExprError('関数「${f.toUpperCase()}」はありません');
  }

  /// sin 180° が 1.2e-16 のようになるのをそろえる
  static num _clean(num x) => x.abs() < 1e-12 ? 0 : x;

  /// 列の名前（A, B, …, Z, AA …）→ 0 から
  static int colIndex(String name) {
    var n = 0;
    for (final ch in name.toUpperCase().codeUnits) {
      n = n * 26 + (ch - 64);
    }
    return n - 1;
  }

  /// 0 から → 列の名前
  static String colName(int i) {
    var n = i + 1;
    var s = '';
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(65 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }

  /// 数を見やすい文字にする（12桁ほどで丸め、余分な 0 を落とす）
  static String format(num v) {
    if (v is int || v == v.roundToDouble() && v.abs() < 1e15) {
      return v.round().toString();
    }
    if (v.abs() >= 1e15 || v.abs() < 1e-9) {
      return v.toStringAsExponential(8).replaceFirst(RegExp(r'\.?0+e'), 'e');
    }
    var s = v.toStringAsPrecision(12);
    if (s.contains('.') && !s.contains('e')) {
      s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return s;
  }
}
