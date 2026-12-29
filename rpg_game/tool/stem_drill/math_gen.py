#!/usr/bin/env python3
"""数学の計算ドリル：数を変えて、同じ型の問題をたくさん作る（答えはプログラムで計算するので正確）。

使い方：python3 tool/stem_drill/math_gen.py → assets/questions/math/math_gd_<型>.json、map.txt に追記
"""
import json
import math
import pathlib
import random
from fractions import Fraction as F

ROOT = pathlib.Path(__file__).resolve().parents[2]
QDIR = ROOT / 'assets' / 'questions' / 'math'
MAP = ROOT / 'tool' / 'curriculum' / 'map.txt'
N = 24  # 1つの型の問題数


def fs(x):
    """分数を文字に（3/4、-2、5）"""
    x = F(x)
    return str(x.numerator) if x.denominator == 1 else f'{x.numerator}/{x.denominator}'


def poly(cs, var='x'):
    """係数（高い次数から）→ 'x² − 3x + 2'"""
    sup = {2: '²', 3: '³', 4: '⁴'}
    deg = len(cs) - 1
    out = ''
    for i, c in enumerate(cs):
        d = deg - i
        if c == 0:
            continue
        sign = ' − ' if c < 0 else (' + ' if out else '')
        if not out and c < 0:
            sign = '−'
        a = abs(c)
        coef = '' if a == 1 and d > 0 else fs(a)
        term = coef + (var + sup.get(d, '') if d >= 1 else '')
        if d == 1:
            term = coef + var
        out += sign + term
    return out or '0'


def sgn(n):
    return f'+ {n}' if n >= 0 else f'− {-n}'


def num(prompt, value, expl, unit=''):
    return {'format': 'numeric', 'prompt': prompt, 'numeric': {'value': float(value), **({'unit': unit} if unit else {})},
            'explanation': expl}


def ch(prompt, right, wrongs, expl, r):
    opts = [right]
    for w in wrongs:
        if w not in opts and len(opts) < 4:
            opts.append(w)
    k = 2
    while len(opts) < 4:
        cand = f'{right}（{k}）'
        opts.append(cand)
        k += 1
    r.shuffle(opts)
    return {'prompt': prompt, 'choices': opts, 'answerIndex': opts.index(right), 'explanation': expl}


G = {}


def gen(key, title, unit):
    def deco(f):
        G[key] = (title, unit, f)
        return f
    return deco


@gen('expand', '展開', 'math.m1.numexpr.poly.expand')
def _(r):
    a, b, c, d = r.choice([1, 2, 3]), r.randint(-6, 6), r.choice([1, 2]), r.randint(-6, 6)
    co = [a * c, a * d + b * c, b * d]
    return ch(f'({poly([a, b])})({poly([c, d])}) を展開せよ。', poly(co),
              [poly([a * c, a * d - b * c, b * d]), poly([a * c, a * d + b * c, -b * d]), poly([a * c, b * c, b * d])],
              f'分配法則で展開：{poly(co)}。', r)


@gen('factor', '因数分解', 'math.m1.numexpr.poly.factor')
def _(r):
    p, q = r.sample([n for n in range(-7, 8) if n != 0], 2)
    e = poly([1, p + q, p * q])
    right = f'(x {sgn(p)})(x {sgn(q)})'
    return ch(f'{e} を因数分解せよ。', right,
              [f'(x {sgn(-p)})(x {sgn(-q)})', f'(x {sgn(p)})(x {sgn(-q)})', f'(x {sgn(p * q)})(x {sgn(1)})'],
              f'たして {p + q}、かけて {p * q} になる2数は {p} と {q}。', r)


@gen('sqrt', '根号の計算', 'math.m1.numexpr.real.sqrt')
def _(r):
    a, b = r.randint(2, 6), r.choice([2, 3, 5, 6, 7])
    n = a * a * b
    return ch(f'√{n} を簡単にせよ。', f'{a}√{b}', [f'{b}√{a}', f'{a * a}√{b}', f'{a}√{b * a}'],
              f'{n} = {a}² × {b} より √{n} = {a}√{b}。', r)


@gen('abs', '絶対値', 'math.m1.numexpr.real.absolute')
def _(r):
    a, b = r.randint(-9, 9), r.randint(-9, 9)
    return num(f'|{a} − ({b})| + |{b}| の値を求めよ。', abs(a - b) + abs(b), f'|{a - b}| + |{b}| = {abs(a - b)} + {abs(b)} = {abs(a - b) + abs(b)}。')


@gen('ineq1', '1次不等式', 'math.m1.numexpr.ineq1.solve')
def _(r):
    a = r.choice([2, 3, 4, 5, -2, -3])
    x0 = r.randint(-5, 5)
    b = r.randint(-9, 9)
    c = a * x0 + b
    right = f'x > {x0}' if a > 0 else f'x < {x0}'
    return ch(f'不等式 {poly([a, b])} > {c} を解け。', right,
              [f'x < {x0}' if a > 0 else f'x > {x0}', f'x > {-x0}', f'x < {-x0}'],
              f'{a}x > {c - b} の両辺を {a} で割る。' + ('負の数で割るので不等号の向きが変わる。' if a < 0 else ''), r)


@gen('absineq', '絶対値を含む不等式', 'math.m1.numexpr.ineq1.absineq')
def _(r):
    a, b = r.randint(-5, 5), r.randint(1, 6)
    return ch(f'不等式 |x {sgn(-a)}| < {b} を解け。', f'{a - b} < x < {a + b}',
              [f'x < {a - b}, {a + b} < x', f'{-a - b} < x < {-a + b}', f'{a - b} ≦ x ≦ {a + b}'],
              f'|x − {a}| < {b} ⇔ −{b} < x − {a} < {b}。', r)


@gen('vertex', '2次関数の頂点', 'math.m1.quad.graph.vertex')
def _(r):
    p, q = r.randint(-5, 5), r.randint(-9, 9)
    b, c = -2 * p, p * p + q
    return ch(f'y = {poly([1, b, c])} の頂点の座標は？', f'({p}, {q})', [f'({-p}, {q})', f'({p}, {-q})', f'({-p}, {c})'],
              f'y = (x {sgn(-p)})² {sgn(q)} と平方完成。頂点は ({p}, {q})。', r)


@gen('quadmin', '2次関数の最小値', 'math.m1.quad.maxmin.basic')
def _(r):
    a, p, q = r.choice([1, 2, 3]), r.randint(-4, 4), r.randint(-9, 9)
    b, c = -2 * a * p, a * p * p + q
    return num(f'y = {poly([a, b, c])} の最小値を求めよ。', q, f'y = {a if a > 1 else ""}(x {sgn(-p)})² {sgn(q)}。x = {p} のとき最小値 {q}。')


@gen('disc', '判別式', 'math.m1.quad.eqineq.discriminant')
def _(r):
    a, b, c = r.choice([1, 2]), r.randint(-6, 6), r.randint(-6, 6)
    D = b * b - 4 * a * c
    n = 2 if D > 0 else 1 if D == 0 else 0
    return ch(f'2次方程式 {poly([a, b, c])} = 0 の実数解の個数は？', f'{n}個', [f'{x}個' for x in (0, 1, 2, 3) if x != n],
              f'判別式 D = {b}² − 4·{a}·{c} = {D}。D > 0 なら2個、D = 0 なら1個、D < 0 なら0個。', r)


@gen('quadeq', '2次方程式', 'math.m1.quad.eqineq.equation')
def _(r):
    p, q = sorted(r.sample(range(-8, 9), 2))
    return ch(f'2次方程式 {poly([1, -(p + q), p * q])} = 0 を解け。', f'x = {p}, {q}', [f'x = {-p}, {-q}', f'x = {p}, {-q}', f'x = {-p}, {q}'],
              f'(x {sgn(-p)})(x {sgn(-q)}) = 0。', r)


@gen('quadineq', '2次不等式', 'math.m1.quad.eqineq.inequality')
def _(r):
    p, q = sorted(r.sample(range(-6, 7), 2))
    if r.random() < 0.5:
        return ch(f'不等式 {poly([1, -(p + q), p * q])} < 0 を解け。', f'{p} < x < {q}',
                  [f'x < {p}, {q} < x', f'{-q} < x < {-p}', f'{p} ≦ x ≦ {q}'], f'(x {sgn(-p)})(x {sgn(-q)}) < 0 なので、2つの解のあいだ。', r)
    return ch(f'不等式 {poly([1, -(p + q), p * q])} > 0 を解け。', f'x < {p}, {q} < x',
              [f'{p} < x < {q}', f'x < {-q}, {-p} < x', f'x ≦ {p}, {q} ≦ x'], f'(x {sgn(-p)})(x {sgn(-q)}) > 0 なので、2つの解の外側。', r)


TRIG = {30: ('1/2', '√3/2', '1/√3'), 45: ('1/√2', '1/√2', '1'), 60: ('√3/2', '1/2', '√3'),
        120: ('√3/2', '−1/2', '−√3'), 135: ('1/√2', '−1/√2', '−1'), 150: ('1/2', '−√3/2', '−1/√3'), 90: ('1', '0', 'なし'), 0: ('0', '1', '0'), 180: ('0', '−1', '0')}


@gen('trigval', '三角比の値', 'math.m1.trig.ratio.define')
def _(r):
    t = r.choice([30, 45, 60, 120, 135, 150])
    k = r.randint(0, 2)
    name = ['sin', 'cos', 'tan'][k]
    right = TRIG[t][k]
    pool = ['1/2', '√3/2', '1/√2', '−1/2', '−√3/2', '√3', '1/√3', '−1', '1', '−1/√2']
    return ch(f'{name} {t}° の値は？', right, [x for x in pool if x != right][r.randint(0, 3):][:3], f'単位円で考える。{name} {t}° = {right}。', r)


@gen('cosrule', '余弦定理', 'math.m1.trig.solve.cosine')
def _(r):
    a, b = r.randint(2, 9), r.randint(2, 9)
    C = r.choice([60, 90, 120])
    c2 = a * a + b * b - (a * b if C == 60 else 0 if C == 90 else -a * b)
    return num(f'△ABC で a = {a}、b = {b}、C = {C}° のとき、c² を求めよ。', c2,
               f'c² = a² + b² − 2ab cos C = {a * a} + {b * b} − 2·{a}·{b}·cos{C}° = {c2}。')


@gen('triarea', '三角形の面積', 'math.m1.trig.solve.area')
def _(r):
    a, b = r.randint(2, 12), r.randint(2, 12)
    C = r.choice([30, 90, 150])
    s = F(a * b, 2) * (F(1, 2) if C != 90 else 1)
    return num(f'△ABC で a = {a}、b = {b}、C = {C}° のとき、面積を求めよ。', float(s),
               f'S = ½ab sin C = ½·{a}·{b}·sin{C}° = {fs(s)}。')


@gen('mean', '平均値・中央値', 'math.m1.data.stats.center')
def _(r):
    xs = [r.randint(1, 20) for _ in range(r.choice([5, 7]))]
    if r.random() < 0.5:
        s = sum(xs)
        xs[-1] += (len(xs) - s % len(xs)) % len(xs)
        return num(f'データ {", ".join(map(str, xs))} の平均値を求めよ。', sum(xs) / len(xs), f'合計 {sum(xs)} ÷ {len(xs)} = {sum(xs) // len(xs)}。')
    return num(f'データ {", ".join(map(str, xs))} の中央値を求めよ。', sorted(xs)[len(xs) // 2],
               f'小さい順に並べると {", ".join(map(str, sorted(xs)))}。真ん中の値は {sorted(xs)[len(xs) // 2]}。')


@gen('variance', '分散', 'math.m1.data.stats.variance')
def _(r):
    m = r.randint(3, 10)
    d = r.choice([[-2, -1, 0, 1, 2], [-3, -1, 1, 3], [-4, 0, 4], [-2, 0, 0, 2], [-3, 0, 3]])
    xs = [m + x for x in d]
    v = F(sum(x * x for x in d), len(d))
    return num(f'データ {", ".join(map(str, xs))} の分散を求めよ。', float(v), f'平均は {m}。偏差の2乗の平均 = {fs(v)}。')


@gen('perm', '順列', 'math.ma.prob.count.permutation')
def _(r):
    n, k = r.randint(4, 9), r.randint(2, 4)
    return num(f'{n}人から{k}人を選んで1列に並べる方法は何通りか。', math.perm(n, k), f'{n}P{k} = {math.perm(n, k)}。')


@gen('comb', '組合せ', 'math.ma.prob.count.combination')
def _(r):
    n, k = r.randint(5, 12), r.randint(2, 4)
    return num(f'{n}人から{k}人の委員を選ぶ方法は何通りか。', math.comb(n, k), f'{n}C{k} = {math.comb(n, k)}。')


@gen('circular', '円順列', 'math.ma.prob.count.circular')
def _(r):
    n = r.randint(4, 8)
    return num(f'{n}人が円形のテーブルに座る方法は何通りか（回して同じになるものは同じとする）。', math.factorial(n - 1),
               f'1人を固定して残りを並べる：({n}−1)! = {math.factorial(n - 1)}。')


@gen('dice', '確率（さいころ）', 'math.ma.prob.probability.basic')
def _(r):
    s = r.randint(3, 11)
    k = sum(1 for a in range(1, 7) for b in range(1, 7) if a + b == s)
    p = F(k, 36)
    return ch(f'2個のさいころを投げるとき、出た目の和が {s} になる確率は？', fs(p),
              [fs(F(k + 1, 36)), fs(F(max(1, k - 1), 36) if k > 1 else F(1, 6)), fs(F(k, 6) if k < 6 else F(1, 12))],
              f'全部で 36 通り。和が {s} になるのは {k} 通り。{k}/36 = {fs(p)}。', r)


@gen('complement', '余事象の確率', 'math.ma.prob.probability.complement')
def _(r):
    n = r.randint(2, 4)
    p = 1 - F(1, 2 ** n)
    return ch(f'硬貨を{n}回投げるとき、少なくとも1回表が出る確率は？', fs(p), [fs(F(1, 2 ** n)), fs(F(1, 2)), fs(F(n, 2 ** n))],
              f'「1回も表が出ない」確率 1/{2 ** n} を 1 から引く。', r)


@gen('gcd', '最大公約数・最小公倍数', 'math.ma.integer.divisor.gcd')
def _(r):
    g = r.randint(2, 12)
    a, b = g * r.randint(2, 9), g * r.randint(2, 9)
    if r.random() < 0.5:
        return num(f'{a} と {b} の最大公約数を求めよ。', math.gcd(a, b), f'素因数分解して共通の部分をかける。答えは {math.gcd(a, b)}。')
    return num(f'{a} と {b} の最小公倍数を求めよ。', a * b // math.gcd(a, b), f'a × b ÷ 最大公約数 = {a * b // math.gcd(a, b)}。')


@gen('divcount', '約数の個数', 'math.ma.integer.divisor.divisor')
def _(r):
    p, q = r.randint(1, 4), r.randint(1, 3)
    n = 2 ** p * 3 ** q * r.choice([1, 5])
    c = sum(1 for k in range(1, n + 1) if n % k == 0)
    return num(f'{n} の正の約数の個数を求めよ。', c, f'素因数分解して（指数＋1）をかけ合わせる。{c} 個。')


@gen('nary', 'n進法', 'math.ma.integer.base.nary')
def _(r):
    n = r.randint(5, 60)
    return num(f'2進法で {bin(n)[2:]}₍₂₎ と表される数を10進法で表せ。', n, f'各けたに 2 の累乗をかけて足す：{n}。')


@gen('inscribed', '円周角', 'math.ma.geometry.circle.inscribed')
def _(r):
    c = r.choice(range(40, 300, 10))
    return num(f'同じ弧に対する中心角が {c}° のとき、円周角は何度か。', c / 2, '円周角は、同じ弧に対する中心角の半分。', '°')


@gen('setcount', '集合の要素の個数', 'math.m1.logic.set.operation')
def _(r):
    a, b = r.randint(10, 40), r.randint(10, 40)
    i = r.randint(1, min(a, b) - 1)
    return num(f'n(A) = {a}、n(B) = {b}、n(A∩B) = {i} のとき、n(A∪B) を求めよ。', a + b - i, f'n(A∪B) = n(A) + n(B) − n(A∩B) = {a + b - i}。')


@gen('deriv', '微分係数', 'math.m2.calculus.diff.derivative')
def _(r):
    a, b, c = r.randint(-3, 3) or 1, r.randint(-5, 5), r.randint(-9, 9)
    x0 = r.randint(-3, 3)
    v = 3 * a * x0 * x0 + 2 * b * x0 + c
    return num(f'f(x) = {poly([a, b, c, r.randint(-5, 5)])} のとき、f′({x0}) を求めよ。', v,
               f"f′(x) = {poly([3 * a, 2 * b, c])}。x = {x0} を代入して {v}。")


@gen('tangent', '接線の傾き', 'math.m2.calculus.diff.tangent')
def _(r):
    a, b = r.randint(-3, 3) or 1, r.randint(-5, 5)
    x0 = r.randint(-3, 3)
    return num(f'曲線 y = {poly([a, b, 1])} 上の点（x = {x0}）における接線の傾きを求めよ。', 2 * a * x0 + b,
               f"y′ = {poly([2 * a, b])}。x = {x0} で {2 * a * x0 + b}。")


@gen('definite', '定積分', 'math.m2.calculus.integ.definite')
def _(r):
    a, b = r.choice([3, 6, 9]), r.choice([2, 4, 6, 8])
    lo, hi = 0, r.randint(1, 3)
    v = F(a, 3) * (hi ** 3) + F(b, 2) * (hi ** 2)
    return num(f'∫₀^{hi} ({poly([a, b, 0])}) dx を求めよ。', float(v), f'[{fs(F(a, 3))}x³ + {fs(F(b, 2))}x²] を 0 から {hi} まで：{fs(v)}。')


@gen('logval', '対数の値', 'math.m2.explog.log.property')
def _(r):
    b = r.choice([2, 3, 5, 10])
    k = r.randint(-2, 5)
    v = F(b) ** k
    return num(f'log_{b} {fs(v)} の値を求めよ。', k, f'{b} を {k} 乗すると {fs(v)} になるので、答えは {k}。')


@gen('expeq', '指数方程式', 'math.m2.explog.exp.equation')
def _(r):
    b = r.choice([2, 3, 5])
    k = r.randint(1, 6)
    return num(f'{b}^x = {b ** k} を満たす x を求めよ。', k, f'{b ** k} = {b}^{k} なので x = {k}。')


@gen('distance', '2点間の距離', 'math.m2.coord.lines.distance')
def _(r):
    dx, dy, d = r.choice([(3, 4, 5), (6, 8, 10), (5, 12, 13), (8, 15, 17), (9, 12, 15)])
    x1, y1 = r.randint(-5, 5), r.randint(-5, 5)
    return num(f'2点 ({x1}, {y1})、({x1 + dx}, {y1 + dy}) の距離を求めよ。', d, f'√({dx}² + {dy}²) = {d}。')


@gen('midpoint', '中点', 'math.m2.coord.lines.point')
def _(r):
    x1, y1, x2, y2 = [r.randint(-8, 8) * 2 for _ in range(4)]
    m = f'({(x1 + x2) // 2}, {(y1 + y2) // 2})'
    return ch(f'2点 ({x1}, {y1})、({x2}, {y2}) を結ぶ線分の中点は？', m,
              [f'({x1 + x2}, {y1 + y2})', f'({(x2 - x1) // 2}, {(y2 - y1) // 2})', f'({(y1 + y2) // 2}, {(x1 + x2) // 2})'],
              '中点は (x₁+x₂)/2, (y₁+y₂)/2。', r)


@gen('circle', '円の方程式', 'math.m2.coord.circles.equation')
def _(r):
    a, b, rr = r.randint(-5, 5), r.randint(-5, 5), r.randint(1, 6)
    e = f'x² + y² {sgn(-2 * a)}x {sgn(-2 * b)}y {sgn(a * a + b * b - rr * rr)} = 0'.replace('+ 0x ', '').replace('+ 0y ', '')
    return ch(f'円 {e} の中心と半径は？', f'中心 ({a}, {b})、半径 {rr}',
              [f'中心 ({-a}, {-b})、半径 {rr}', f'中心 ({a}, {b})、半径 {rr * rr}', f'中心 ({b}, {a})、半径 {rr}'],
              f'(x {sgn(-a)})² + (y {sgn(-b)})² = {rr * rr} と変形する。', r)


@gen('complexmul', '複素数の計算', 'math.m2.expr.complex.complex')
def _(r):
    a, b, c, d = [r.randint(-5, 5) or 1 for _ in range(4)]
    re, im = a * c - b * d, a * d + b * c
    f = lambda x, y: f'{x} {sgn(y)}i'
    return ch(f'({f(a, b)})({f(c, d)}) を計算せよ。', f(re, im), [f(a * c + b * d, im), f(re, a * d - b * c), f(a * c, b * d)],
              f'i² = −1 を使う。実部 {a * c} − ({b * d}) = {re}、虚部 {im}。', r)


@gen('remainder', '剰余の定理', 'math.m2.expr.complex.remainder')
def _(r):
    cs = [1] + [r.randint(-5, 5) for _ in range(3)]
    a = r.randint(-3, 3)
    v = sum(c * a ** (3 - i) for i, c in enumerate(cs))
    return num(f'P(x) = {poly(cs)} を x {sgn(-a)} で割った余りを求めよ。', v, f'剰余の定理より、余りは P({a}) = {v}。')


@gen('radian', '弧度法', 'math.m2.trigfunc.general.radian')
def _(r):
    d = r.choice([30, 45, 60, 90, 120, 135, 150, 180, 210, 240, 270, 300, 330, 360])
    f = F(d, 180)
    s = lambda q: ('π' if q == 1 else f'{q.numerator}π' if q.denominator == 1 else (f'π/{q.denominator}' if q.numerator == 1 else f'{q.numerator}π/{q.denominator}'))
    return ch(f'{d}° を弧度法で表せ。', s(f), [s(F(d, 90)), s(F(d, 360)), s(F(180, d))], f'180° = π より、{d}° = {s(f)}。', r)


@gen('arith', '等差数列', 'math.mb.seq.arith.arithmetic')
def _(r):
    a, d, n = r.randint(-10, 10), r.randint(-5, 6) or 2, r.randint(5, 20)
    if r.random() < 0.5:
        return num(f'初項 {a}、公差 {d} の等差数列の第 {n} 項を求めよ。', a + (n - 1) * d, f'aₙ = a + (n−1)d = {a + (n - 1) * d}。')
    return num(f'初項 {a}、公差 {d} の等差数列の初項から第 {n} 項までの和を求めよ。', n * (2 * a + (n - 1) * d) // 2,
               f'Sₙ = n{{2a + (n−1)d}}/2 = {n * (2 * a + (n - 1) * d) // 2}。')


@gen('geom', '等比数列', 'math.mb.seq.arith.geometric')
def _(r):
    a, q, n = r.randint(1, 5), r.choice([2, 3, -2]), r.randint(3, 7)
    if r.random() < 0.5:
        return num(f'初項 {a}、公比 {q} の等比数列の第 {n} 項を求めよ。', a * q ** (n - 1), f'aₙ = a·r^(n−1) = {a * q ** (n - 1)}。')
    return num(f'初項 {a}、公比 {q} の等比数列の初項から第 {n} 項までの和を求めよ。', a * (q ** n - 1) // (q - 1),
               f'Sₙ = a(rⁿ − 1)/(r − 1) = {a * (q ** n - 1) // (q - 1)}。')


@gen('sigma', 'Σの計算', 'math.mb.seq.sum.sigma')
def _(r):
    n = r.randint(5, 20)
    if r.random() < 0.5:
        return num(f'Σ(k=1→{n}) k を求めよ。', n * (n + 1) // 2, f'n(n+1)/2 = {n * (n + 1) // 2}。')
    return num(f'Σ(k=1→{n}) k² を求めよ。', n * (n + 1) * (2 * n + 1) // 6, f'n(n+1)(2n+1)/6 = {n * (n + 1) * (2 * n + 1) // 6}。')


@gen('binom', '二項分布', 'math.mb.stat.random.binomial')
def _(r):
    n = r.choice([10, 20, 30, 50, 100, 200])
    p = r.choice([F(1, 2), F(1, 5), F(1, 10), F(2, 5)])
    if r.random() < 0.5:
        return num(f'確率変数 X が二項分布 B({n}, {fs(p)}) に従うとき、期待値 E(X) を求めよ。', float(n * p), f'E(X) = np = {fs(n * p)}。')
    return num(f'確率変数 X が二項分布 B({n}, {fs(p)}) に従うとき、分散 V(X) を求めよ。', float(n * p * (1 - p)), f'V(X) = np(1−p) = {fs(n * p * (1 - p))}。')


@gen('inner', 'ベクトルの内積', 'math.mc.vector.plane.inner')
def _(r):
    a, b, c, d = [r.randint(-6, 6) for _ in range(4)]
    return num(f'a⃗ = ({a}, {b})、b⃗ = ({c}, {d}) のとき、内積 a⃗·b⃗ を求めよ。', a * c + b * d, f'a₁b₁ + a₂b₂ = {a * c + b * d}。')


@gen('vlen', 'ベクトルの大きさ', 'math.mc.vector.space.coord')
def _(r):
    x, y, z, d = r.choice([(1, 2, 2, 3), (2, 3, 6, 7), (1, 4, 8, 9), (2, 6, 9, 11), (4, 4, 7, 9), (2, 10, 11, 15)])
    sx, sy = r.choice([1, -1]), r.choice([1, -1])
    return num(f'a⃗ = ({sx * x}, {sy * y}, {z}) の大きさ |a⃗| を求めよ。', d, f'√({x}² + {y}² + {z}²) = {d}。')


@gen('infgeom', '無限等比級数', 'math.m3.limit.seq.geometric')
def _(r):
    a, q = r.randint(1, 9), r.choice([F(1, 2), F(1, 3), F(-1, 2), F(2, 3), F(1, 4)])
    s = a / (1 - q)
    return ch(f'初項 {a}、公比 {fs(q)} の無限等比級数の和は？', fs(s), [fs(a / (1 + q)), fs(a * q / (1 - q)), fs(s * 2)],
              f'|r| < 1 なので収束し、和は a/(1−r) = {fs(s)}。', r)


@gen('integbasic', '定積分（多項式）', 'math.m3.integ.method.basic')
def _(r):
    n, a = r.randint(1, 4), r.randint(1, 3)
    v = F(a ** (n + 1), n + 1)
    return num(f'∫₀^{a} x^{n} dx を求めよ。', float(v), f'[x^{n + 1}/{n + 1}] を 0 から {a} まで：{fs(v)}。')


def main():
    existing = MAP.read_text(encoding='utf-8')
    add = []
    total = 0
    sets = []
    for key, (title, unit, f) in G.items():
        r = random.Random('math-' + key)
        qs, seen = [], set()
        tries = 0
        while len(qs) < N and tries < N * 20:
            tries += 1
            q = f(r)
            k = q['prompt']
            if k in seen:
                continue
            seen.add(k)
            q.update({'id': f'math_gd_{key}_{len(qs) + 1:03d}', 'unit': unit, 'unitLocked': True, 'category': 'calculation'})
            qs.append(q)
        set_id = f'math_gd_{key}'
        (QDIR / f'{set_id}.json').write_text(json.dumps({'setId': set_id, 'worldId': 'math', 'origin': 'original', 'version': 1,
                                                          'questions': qs}, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
        total += len(qs)
        sets.append([set_id, title])
        if f'\n{set_id} ' not in '\n' + existing:
            add.append(f'{set_id} math {unit}')
    if add:
        with MAP.open('a', encoding='utf-8') as fh:
            fh.write('\n'.join(add) + '\n')
    (pathlib.Path(__file__).parent / 'math_sets.json').write_text(json.dumps(sets, ensure_ascii=False) + '\n', encoding='utf-8')
    print('math', len(G), 'sets', total, 'questions')


if __name__ == '__main__':
    main()
