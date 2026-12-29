import 'package:flutter_test/flutter_test.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart';

void main() {
  String f(String s, {bool deg = true}) =>
      Expr.format(Expr.eval(s, degrees: deg));

  test('四則演算・かっこ・べき乗・単項マイナス・記号の言いかえ', () {
    expect(f('1+2*3'), '7');
    expect(f('(1+2)*3'), '9');
    expect(f('2^3^2'), '512');
    expect(f('-2^2'), '-4');
    expect(f('10÷4'), '2.5');
    expect(f('3×（2−5）'), '-9');
    expect(f('0.1+0.2'), '0.3');
    expect(f('50%'), '0.5');
    expect(f('5!'), '120');
    expect(f('2π'), '6.28318530718');
  });

  test('関数（度とラジアン）', () {
    expect(f('sin(30)'), '0.5');
    expect(f('cos(90)'), '0');
    expect(f('sin(pi/2)', deg: false), '1');
    expect(f('√(16)+sqrt(9)'), '7');
    expect(f('log(1000)'), '3');
    expect(f('ln(e)'), '1');
    expect(f('asin(1)'), '90');
  });

  test('まちがった式は ExprError', () {
    for (final s in ['1/0', '(1+2', '2**3', 'tan(90)', 'sqrt(-1)', 'foo(1)']) {
      expect(() => Expr.eval(s), throwsA(isA<ExprError>()), reason: s);
    }
  });

  test('セル・範囲・比較・文字', () {
    final cells = {(0, 0): 3, (0, 1): 4, (1, 0): 'あ'};
    Object? r(int c, int row) => cells[(c, row)];
    expect(Expr.eval('A1*A2', cells: r), 12);
    expect(Expr.eval('SUM(A1:A3)+1', cells: r), 8);
    expect(Expr.evalAny('IF(A1>2,"大","小")', cells: r), '大');
    expect(Expr.evalAny('B1="あ"', cells: r), true);
    expect(Expr.evalAny('C1=""', cells: r), true);
    expect(Expr.colName(27), 'AB');
    expect(Expr.colIndex('AB'), 27);
  });
}
