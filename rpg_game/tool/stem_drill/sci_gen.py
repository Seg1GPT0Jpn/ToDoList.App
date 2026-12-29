#!/usr/bin/env python3
"""理科ドリル：計算問題（数を変えてたくさん）＋ 用語⇔説明の一問一答（同じ表から両方向）。

使い方：python3 tool/stem_drill/sci_gen.py → assets/questions/science/science_gd_<型>.json、map.txt に追記
"""
import json
import pathlib
import random

ROOT = pathlib.Path(__file__).resolve().parents[2]
QDIR = ROOT / 'assets' / 'questions' / 'science'
MAP = ROOT / 'tool' / 'curriculum' / 'map.txt'
N = 20
U = 'science.'


def num(prompt, value, expl, unit=''):
    v = round(float(value), 4)
    return {'format': 'numeric', 'prompt': prompt, 'numeric': {'value': v, 'tolerance': abs(v) * 0.01 + 1e-9, **({'unit': unit} if unit else {})},
            'explanation': expl}


def g(x):
    return f'{x:g}'


CALC = {}


def calc(key, title, unit):
    def deco(f):
        CALC[key] = (title, U + unit, f)
        return f
    return deco


@calc('speed', '速さ', 'physics.mechanics.kinematics.velocity')
def _(r):
    v, t = r.randint(2, 30), r.randint(2, 20)
    return num(f'{v * t} m の距離を {t} s で進んだ。平均の速さは何 m/s か。', v, f'速さ = 距離 ÷ 時間 = {v * t} ÷ {t} = {v} m/s。', 'm/s')


@calc('accel', '加速度', 'physics.mechanics.kinematics.accel')
def _(r):
    a, t, v0 = r.randint(1, 5), r.randint(2, 10), r.randint(0, 10)
    if r.random() < 0.5:
        return num(f'速さ {v0} m/s の物体が加速度 {a} m/s² で {t} s 進んだ。そのときの速さは何 m/s か。', v0 + a * t, f'v = v₀ + at = {v0} + {a}×{t} = {v0 + a * t}。', 'm/s')
    return num(f'静止していた物体が加速度 {a} m/s² で {t} s 動いた。進んだ距離は何 m か。', a * t * t / 2, f'x = ½at² = ½×{a}×{t}² = {g(a * t * t / 2)}。', 'm')


@calc('fall', '自由落下', 'physics.mechanics.kinematics.fall')
def _(r):
    t = r.randint(1, 5)
    if r.random() < 0.5:
        return num(f'物体を静かに落とした。{t} s 後の速さは何 m/s か（g = 9.8 m/s²）。', 9.8 * t, f'v = gt = 9.8×{t} = {g(9.8 * t)}。', 'm/s')
    return num(f'物体を静かに落とした。{t} s 間に落ちる距離は何 m か（g = 9.8 m/s²）。', 4.9 * t * t, f'y = ½gt² = 4.9×{t}² = {g(4.9 * t * t)}。', 'm')


@calc('newton', '運動方程式', 'physics.mechanics.newton.equation')
def _(r):
    m, a = r.randint(1, 20), r.randint(1, 6)
    if r.random() < 0.5:
        return num(f'質量 {m} kg の物体に加速度 {a} m/s² を生じさせる力は何 N か。', m * a, f'F = ma = {m}×{a} = {m * a}。', 'N')
    return num(f'質量 {m} kg の物体に {m * a} N の力を加えた。加速度は何 m/s² か。', a, f'a = F/m = {m * a}/{m} = {a}。', 'm/s²')


@calc('weight', '重力・摩擦力', 'physics.mechanics.force.friction')
def _(r):
    m, mu = r.randint(1, 10), r.choice([0.2, 0.25, 0.4, 0.5])
    return num(f'質量 {m} kg の物体が水平な床の上をすべっている。動摩擦係数が {g(mu)} のとき、動摩擦力は何 N か（g = 9.8 m/s²）。', mu * m * 9.8,
               f'F = μN = {g(mu)}×{m}×9.8 = {g(round(mu * m * 9.8, 3))}。', 'N')


@calc('pressure', '圧力', 'physics.mechanics.force.pressure')
def _(r):
    F, s = r.randint(10, 200) * 10, r.choice([0.1, 0.2, 0.5, 1, 2])
    return num(f'{F} N の力が {g(s)} m² の面に垂直にはたらく。圧力は何 Pa か。', F / s, f'p = F/S = {F}/{g(s)} = {g(F / s)}。', 'Pa')


@calc('work', '仕事・仕事率', 'physics.mechanics.energy.work')
def _(r):
    F, x, t = r.randint(5, 50), r.randint(2, 20), r.choice([2, 4, 5, 10])
    if r.random() < 0.5:
        return num(f'{F} N の力で物体を力の向きに {x} m 動かした。仕事は何 J か。', F * x, f'W = Fx = {F}×{x} = {F * x}。', 'J')
    return num(f'{F * x} J の仕事を {t} s でした。仕事率は何 W か。', F * x / t, f'P = W/t = {F * x}/{t} = {g(F * x / t)}。', 'W')


@calc('kinetic', '運動エネルギー', 'physics.mechanics.energy.kinetic')
def _(r):
    m, v = r.randint(1, 10) * 2, r.randint(1, 10)
    return num(f'質量 {m} kg の物体が {v} m/s で動いている。運動エネルギーは何 J か。', m * v * v / 2, f'K = ½mv² = ½×{m}×{v}² = {m * v * v // 2}。', 'J')


@calc('potential', '位置エネルギー', 'physics.mechanics.energy.potential')
def _(r):
    m, h = r.randint(1, 10), r.randint(1, 20)
    return num(f'質量 {m} kg の物体が高さ {h} m にある。重力による位置エネルギーは何 J か（g = 9.8 m/s²）。', m * 9.8 * h, f'U = mgh = {m}×9.8×{h} = {g(round(m * 9.8 * h, 2))}。', 'J')


@calc('conserv', '力学的エネルギー保存', 'physics.mechanics.energy.conservation')
def _(r):
    h = r.choice([0.8, 1.6, 2.5, 3.6, 4.9, 10, 20, 40])
    v = (2 * 9.8 * h) ** 0.5
    return num(f'高さ {g(h)} m から物体を静かに落とした。地面に着く直前の速さは何 m/s か（g = 9.8 m/s²、空気抵抗なし）。', v,
               f'mgh = ½mv² より v = √(2gh) = √(2×9.8×{g(h)}) ≒ {v:.1f}。', 'm/s')


@calc('moment', '力のモーメント', 'physics.mechanics.rigid.moment')
def _(r):
    F, d = r.randint(2, 30), r.choice([0.1, 0.2, 0.5, 1, 1.5, 2])
    return num(f'回転軸から {g(d)} m の点に、腕に垂直な {F} N の力を加えた。力のモーメントの大きさは何 N·m か。', F * d, f'M = Fd = {F}×{g(d)} = {g(F * d)}。', 'N·m')


@calc('momentum', '運動量・力積', 'physics.mechanics.momentum.impulse')
def _(r):
    m, v, t = r.randint(1, 10), r.randint(1, 20), r.choice([0.1, 0.2, 0.5])
    if r.random() < 0.5:
        return num(f'質量 {m} kg、速さ {v} m/s の物体の運動量の大きさは何 kg·m/s か。', m * v, f'p = mv = {m * v}。', 'kg·m/s')
    return num(f'質量 {m} kg、速さ {v} m/s で動く物体を {g(t)} s で止めた。平均の力の大きさは何 N か。', m * v / t,
               f'力積 = 運動量の変化：F×{g(t)} = {m * v}。F = {g(m * v / t)}。', 'N')


@calc('collide', '衝突（一体化）', 'physics.mechanics.momentum.conservation')
def _(r):
    m1, m2, v = r.randint(1, 5), r.randint(1, 5), r.randint(2, 12)
    return num(f'質量 {m1} kg、速さ {v} m/s の物体が、静止している質量 {m2} kg の物体に衝突して一体となった。衝突後の速さは何 m/s か。', m1 * v / (m1 + m2),
               f'運動量保存：{m1}×{v} = ({m1}+{m2})V。V = {g(round(m1 * v / (m1 + m2), 3))}。', 'm/s')


@calc('circular', '等速円運動', 'physics.mechanics.circular.circular')
def _(r):
    m, v, rr = r.randint(1, 5), r.randint(2, 10), r.choice([0.5, 1, 2, 4])
    return num(f'質量 {m} kg の物体が半径 {g(rr)} m の円周上を速さ {v} m/s で等速円運動している。向心力の大きさは何 N か。', m * v * v / rr,
               f'F = mv²/r = {m}×{v}²/{g(rr)} = {g(m * v * v / rr)}。', 'N')


@calc('heat', '熱量', 'physics.thermo.heat.capacity')
def _(r):
    m, dt = r.randint(1, 20) * 50, r.randint(2, 40)
    return num(f'水 {m} g の温度を {dt} K 上げるのに必要な熱量は何 J か（水の比熱 4.2 J/(g·K)）。', m * 4.2 * dt, f'Q = mcΔT = {m}×4.2×{dt} = {g(round(m * 4.2 * dt, 2))}。', 'J')


@calc('gaslaw', '気体の法則（物理）', 'physics.thermo.gas.law')
def _(r):
    p, v, k = r.randint(1, 5) * 100, r.randint(1, 10), r.choice([2, 4, 5])
    return num(f'温度一定で、圧力 {p} kPa・体積 {v * k} L の気体を {k} 倍の圧力にした。体積は何 L か。', v, f'ボイルの法則 pV = 一定：{p}×{v * k} = {p * k}×V。V = {v}。', 'L')


@calc('wave', '波の式', 'physics.waves.basic.describe')
def _(r):
    f, lam = r.randint(2, 50) * 10, r.choice([0.5, 1, 1.7, 2, 3.4, 4])
    if r.random() < 0.5:
        return num(f'振動数 {f} Hz、波長 {g(lam)} m の波の速さは何 m/s か。', f * lam, f'v = fλ = {f}×{g(lam)} = {g(f * lam)}。', 'm/s')
    T = r.choice([0.1, 0.2, 0.5, 0.25, 0.05])
    return num(f'周期 {g(T)} s の波の振動数は何 Hz か。', 1 / T, f'f = 1/T = 1/{g(T)} = {g(1 / T)}。', 'Hz')


@calc('soundstr', '弦の振動', 'physics.waves.sound.string')
def _(r):
    L, n, v = r.choice([0.3, 0.5, 0.6, 0.8, 1.0]), r.randint(1, 3), r.randint(10, 40) * 10
    return num(f'長さ {g(L)} m の弦に {n} 倍振動の定常波ができた。弦を伝わる波の速さが {v} m/s のとき、振動数は何 Hz か。', n * v / (2 * L),
               f'λ = 2L/n = {g(round(2 * L / n, 4))} m。f = v/λ = {g(round(n * v / (2 * L), 2))}。', 'Hz')


@calc('beat', 'うなり', 'physics.waves.sound.beat')
def _(r):
    f1 = r.randint(400, 450)
    d = r.randint(1, 6)
    return num(f'振動数 {f1} Hz と {f1 + d} Hz のおんさを同時に鳴らした。1 秒間のうなりの回数は？', d, f'うなりの回数 = |f₁ − f₂| = {d}。', '回')


@calc('ohm', 'オームの法則', 'physics.em.current.ohm')
def _(r):
    R, I = r.randint(2, 50), r.choice([0.1, 0.2, 0.5, 1, 2, 3])
    k = r.randint(0, 2)
    if k == 0:
        return num(f'{R} Ω の抵抗に {g(I)} A の電流が流れている。抵抗にかかる電圧は何 V か。', R * I, f'V = RI = {R}×{g(I)} = {g(R * I)}。', 'V')
    if k == 1:
        return num(f'{R} Ω の抵抗に {g(R * I)} V の電圧をかけた。流れる電流は何 A か。', I, f'I = V/R = {g(R * I)}/{R} = {g(I)}。', 'A')
    R2 = r.randint(2, 50)
    if r.random() < 0.5:
        return num(f'{R} Ω と {R2} Ω の抵抗を直列につないだ。合成抵抗は何 Ω か。', R + R2, f'直列：R = R₁ + R₂ = {R + R2}。', 'Ω')
    return num(f'{R} Ω と {R2} Ω の抵抗を並列につないだ。合成抵抗は何 Ω か（小数第2位まで）。', R * R2 / (R + R2),
               f'並列：1/R = 1/{R} + 1/{R2}。R = {R * R2 / (R + R2):.2f}。', 'Ω')


@calc('epower', '電力・電力量', 'physics.em.current.power')
def _(r):
    V, I, t = r.choice([100, 12, 6, 3]), r.choice([0.5, 1, 2, 5]), r.randint(1, 10) * 60
    if r.random() < 0.5:
        return num(f'{V} V の電圧で {g(I)} A の電流が流れる電気器具の消費電力は何 W か。', V * I, f'P = VI = {g(V * I)}。', 'W')
    return num(f'{g(V * I)} W の電気器具を {t} s 使った。電力量は何 J か。', V * I * t, f'W = Pt = {g(V * I)}×{t} = {g(V * I * t)}。', 'J')


@calc('coulomb', 'クーロンの法則', 'physics.em.field.coulomb')
def _(r):
    q1, q2, rr = r.randint(1, 5), r.randint(1, 5), r.choice([1, 2, 3])
    v = 9e9 * q1 * 1e-6 * q2 * 1e-6 / rr ** 2
    return num(f'{q1}×10⁻⁶ C と {q2}×10⁻⁶ C の点電荷が {rr} m 離れている。静電気力の大きさは何 N か（k = 9.0×10⁹ N·m²/C²）。', v,
               f'F = kq₁q₂/r² = 9.0×10⁹×{q1}×10⁻⁶×{q2}×10⁻⁶/{rr}² = {v:.4g}。', 'N')


@calc('capacitor', 'コンデンサー', 'physics.em.field.capacitor')
def _(r):
    C, V = r.choice([1, 2, 5, 10, 20]), r.choice([2, 5, 10, 12, 100])
    return num(f'電気容量 {C} μF のコンデンサーに {V} V の電圧をかけた。たくわえられる電気量は何 μC か。', C * V, f'Q = CV = {C}×{V} = {C * V}。', 'μC')


@calc('photon', '光子のエネルギー', 'physics.atom.quantum.photo')
def _(r):
    f = r.choice([4, 5, 6, 7.5, 8, 10])
    v = 6.6e-34 * f * 1e14
    return num(f'振動数 {g(f)}×10¹⁴ Hz の光子1個のエネルギーは何 J か（h = 6.6×10⁻³⁴ J·s）。', v, f'E = hν = 6.6×10⁻³⁴×{g(f)}×10¹⁴ = {v:.3g}。', 'J')


@calc('halflife', '半減期', 'physics.atom.nucleus.decay')
def _(r):
    T, n = r.choice([5, 8, 10, 30, 5730]), r.randint(1, 4)
    return num(f'半減期 {T} 年の放射性原子核は、{T * n} 年後にはじめの何分の1になるか（分母の数を答えよ）。', 2 ** n, f'{n} 回半減するので (1/2)^{n} = 1/{2 ** n}。', '')


ELEM = [('H', 1), ('C', 12), ('N', 14), ('O', 16), ('Na', 23), ('Mg', 24), ('Al', 27), ('S', 32), ('Cl', 35.5), ('K', 39), ('Ca', 40), ('Fe', 56), ('Cu', 64)]
MOL = [('H₂O', 18), ('CO₂', 44), ('NaCl', 58.5), ('NH₃', 17), ('CH₄', 16), ('O₂', 32), ('H₂', 2), ('N₂', 28), ('HCl', 36.5), ('NaOH', 40),
       ('H₂SO₄', 98), ('C₆H₁₂O₆', 180), ('CaCO₃', 100), ('C₂H₅OH', 46), ('CH₃COOH', 60), ('KCl', 74.5), ('MgO', 40), ('SO₂', 64)]
AW = '（原子量 H=1, C=12, N=14, O=16, Na=23, Mg=24, S=32, Cl=35.5, K=39, Ca=40）'


@calc('molar', '分子量・式量', 'chemistry.change.mole.mass')
def _(r):
    f, m = r.choice(MOL)
    return num(f'{f} の分子量（式量）を求めよ。{AW}', m, f'構成する原子の原子量を足す：{g(m)}。')


@calc('mole', '物質量', 'chemistry.change.mole.mole')
def _(r):
    f, m = r.choice(MOL)
    n = r.choice([0.1, 0.2, 0.5, 1, 1.5, 2, 3])
    k = r.randint(0, 2)
    if k == 0:
        return num(f'{f} {g(m * n)} g の物質量は何 mol か。{AW}', n, f'n = 質量 ÷ モル質量 = {g(m * n)} ÷ {g(m)} = {g(n)}。', 'mol')
    if k == 1:
        return num(f'{f} {g(n)} mol の質量は何 g か。{AW}', m * n, f'{g(n)} × {g(m)} = {g(m * n)}。', 'g')
    return num(f'標準状態（0℃、1.013×10⁵ Pa）で、気体 {g(n)} mol の体積は何 L か（1 mol = 22.4 L）。', 22.4 * n, f'22.4 × {g(n)} = {g(round(22.4 * n, 3))}。', 'L')


@calc('conc', '濃度', 'chemistry.change.mole.concentration')
def _(r):
    k = r.randint(0, 2)
    if k == 0:
        s, w = r.randint(1, 20) * 5, r.randint(5, 40) * 10
        return num(f'水 {w} g に食塩 {s} g を溶かした。質量パーセント濃度は何 % か（小数第1位まで）。', 100 * s / (s + w), f'{s} ÷ ({s} + {w}) × 100 ≒ {100 * s / (s + w):.1f}。', '%')
    f, m = r.choice([('NaOH', 40), ('NaCl', 58.5), ('C₆H₁₂O₆', 180), ('KCl', 74.5)])
    n, V = r.choice([0.1, 0.2, 0.5, 1]), r.choice([100, 200, 250, 500, 1000])
    if k == 1:
        return num(f'{f} {g(m * n)} g を水に溶かして {V} mL にした。モル濃度は何 mol/L か。{AW}', n * 1000 / V,
                   f'{g(n)} mol ÷ {g(V / 1000)} L = {g(n * 1000 / V)}。', 'mol/L')
    return num(f'{g(n)} mol/L の {f} 水溶液 {V} mL に含まれる溶質は何 mol か。', n * V / 1000, f'{g(n)} × {g(V / 1000)} = {g(n * V / 1000)}。', 'mol')


@calc('reaction', '化学反応式の量的関係', 'chemistry.change.equation.quantity')
def _(r):
    n = r.choice([0.5, 1, 2, 3, 4])
    k = r.randint(0, 2)
    if k == 0:
        return num(f'2H₂ + O₂ → 2H₂O の反応で、水素 {g(n)} mol を完全に反応させるのに必要な酸素は何 mol か。', n / 2, f'係数の比 H₂ : O₂ = 2 : 1。{g(n / 2)} mol。', 'mol')
    if k == 1:
        return num(f'CH₄ + 2O₂ → CO₂ + 2H₂O の反応で、メタン {g(n)} mol が完全燃焼すると水は何 mol できるか。', 2 * n, f'係数の比 CH₄ : H₂O = 1 : 2。{g(2 * n)} mol。', 'mol')
    return num(f'CaCO₃ + 2HCl → CaCl₂ + H₂O + CO₂ の反応で、炭酸カルシウム {g(100 * n)} g から発生する二酸化炭素は何 g か。{AW}', 44 * n,
               f'CaCO₃ {g(n)} mol から CO₂ {g(n)} mol（44 g/mol）。{g(44 * n)} g。', 'g')


@calc('ph', 'pH', 'chemistry.change.acid.ph')
def _(r):
    k = r.randint(1, 5)
    if r.random() < 0.5:
        return num(f'[H⁺] = 1.0×10⁻{k} mol/L の水溶液の pH はいくらか。', k, f'pH = −log[H⁺] = {k}。')
    return num(f'[OH⁻] = 1.0×10⁻{k} mol/L の水溶液の pH はいくらか（25℃、Kw = 1.0×10⁻¹⁴）。', 14 - k, f'[H⁺] = 10⁻{14 - k} より pH = {14 - k}。')


@calc('neutral', '中和の計算', 'chemistry.change.acid.neutral')
def _(r):
    c1, v1, c2 = r.choice([0.1, 0.2, 0.5]), r.choice([10, 20, 25, 50]), r.choice([0.1, 0.2, 0.25, 0.5])
    acid = r.choice([('塩酸', 1), ('硫酸', 2)])
    v2 = acid[1] * c1 * v1 / c2
    return num(f'{g(c1)} mol/L の{acid[0]} {v1} mL を中和するのに必要な {g(c2)} mol/L の水酸化ナトリウム水溶液は何 mL か。', v2,
               f'酸の価数×濃度×体積 = 塩基の価数×濃度×体積：{acid[1]}×{g(c1)}×{v1} = 1×{g(c2)}×V。V = {g(v2)}。', 'mL')


@calc('oxnum', '酸化数', 'chemistry.change.redox.oxnum')
def _(r):
    f, atom, v = r.choice([('H₂SO₄', 'S', 6), ('SO₂', 'S', 4), ('H₂S', 'S', -2), ('KMnO₄', 'Mn', 7), ('MnO₂', 'Mn', 4), ('HNO₃', 'N', 5),
                           ('NH₃', 'N', -3), ('NO₂', 'N', 4), ('H₂O₂', 'O', -1), ('K₂Cr₂O₇', 'Cr', 6), ('Fe₂O₃', 'Fe', 3), ('CO₂', 'C', 4), ('CH₄', 'C', -4), ('Cl₂', 'Cl', 0)])
    return num(f'{f} の中の {atom} の酸化数はいくらか。', v, f'化合物全体の酸化数の和は 0（H は +1、O は −2 として計算）。{atom} は {v:+d}。')


@calc('gaslaw2', '気体の状態方程式', 'chemistry.state.gas.law')
def _(r):
    n, T, V = r.choice([0.1, 0.2, 0.5, 1]), r.choice([300, 400, 600]), r.choice([1, 2, 5, 10])
    p = n * 8.3e3 * T / V
    return num(f'{g(n)} mol の気体が {T} K、{V} L の容器に入っている。圧力は何 Pa か（R = 8.3×10³ Pa·L/(K·mol)）。', p,
               f'pV = nRT より p = {g(n)}×8.3×10³×{T}/{V} = {p:.3g}。', 'Pa')


@calc('faraday', '電気分解の量', 'chemistry.equilibrium.energy.electrolysis')
def _(r):
    I, t = r.choice([1, 2, 5, 10]), r.choice([965, 1930, 4825, 9650])
    e = I * t / 96500
    return num(f'{I} A の電流を {t} s 流した。流れた電子は何 mol か（F = 9.65×10⁴ C/mol）。', e, f'Q = It = {I * t} C。{I * t} ÷ 96500 = {g(e)}。', 'mol')


@calc('rate', '反応速度', 'chemistry.equilibrium.rate.rate')
def _(r):
    c0, dc, t = r.choice([1.0, 0.8, 0.6]), r.choice([0.1, 0.2, 0.3]), r.choice([10, 20, 50])
    return num(f'ある物質の濃度が {t} s の間に {g(c0)} mol/L から {g(round(c0 - dc, 2))} mol/L に減った。平均の分解速度は何 mol/(L·s) か。', dc / t,
               f'v = 濃度の変化 ÷ 時間 = {g(dc)} ÷ {t} = {g(dc / t)}。', 'mol/(L·s)')


@calc('quakedist', '震源距離', 'earth.solid.quake.wave')
def _(r):
    vp, vs = 6, 3
    T = r.randint(2, 20)
    d = T * vp * vs / (vp - vs)
    return num(f'P波の速さ 6 km/s、S波の速さ 3 km/s とする。初期微動継続時間が {T} s のとき、震源距離は何 km か。', d,
               f'd/3 − d/6 = {T} より d = {g(d)}。（大森公式 d = kT、k = 6 km/s）', 'km')


@calc('humidity', '湿度', 'earth.atmos.structure.water')
def _(r):
    sat = r.choice([(10, 9.4), (15, 12.8), (20, 17.3), (25, 23.1), (30, 30.4)])
    w = round(sat[1] * r.choice([0.4, 0.5, 0.6, 0.7, 0.8]), 1)
    return num(f'気温 {sat[0]}℃（飽和水蒸気量 {sat[1]} g/m³）の空気 1 m³ に {w} g の水蒸気が含まれている。湿度は何 % か（小数第1位まで）。', 100 * w / sat[1],
               f'{w} ÷ {sat[1]} × 100 ≒ {100 * w / sat[1]:.1f}。', '%')


@calc('mag', '等級と明るさ', 'earth.space.star.brightness')
def _(r):
    d = r.randint(1, 3)
    return num(f'{d * 5} 等級の差は、明るさで何倍の差になるか。', 100 ** d, f'5 等級で 100 倍。{d * 5} 等級なら 100^{d} = {100 ** d} 倍。', '倍')


@calc('genetics', '遺伝の分離比', 'biology.gene.development.inheritance')
def _(r):
    k = r.randint(0, 2)
    if k == 0:
        return num('Aa どうしを交配したとき、子で優性（顕性）の形質が現れる割合は何 % か。', 75, 'AA : Aa : aa = 1 : 2 : 1。顕性は 3/4 = 75%。', '%')
    if k == 1:
        n = r.choice([400, 800, 1200, 1600])
        return num(f'Aa どうしを交配して子が {n} 個体できた。劣性（潜性）の形質を示す個体はおよそ何個体か。', n / 4, f'aa は 1/4。{n} ÷ 4 = {n // 4}。', '個体')
    n = r.choice([160, 320, 640])
    return num(f'AaBb どうしを交配して子が {n} 個体できた（A・B は独立）。両方とも潜性の形質を示す個体はおよそ何個体か。', n / 16, f'aabb は 1/16。{n} ÷ 16 = {n // 16}。', '個体')


@calc('dna', 'DNAの塩基組成', 'biology.cell.dna.structure')
def _(r):
    a = r.randint(10, 40)
    return num(f'2本鎖DNAで、アデニン（A）の割合が {a}% のとき、グアニン（G）の割合は何 % か。', 50 - a, f'A = T、G = C より A + G = 50%。G = {50 - a}%。', '%')


# ── 一問一答（用語, 説明, 単元） ──────────────────────────────────────────
FACTS = {
    'bio_cell': ('細胞と分子', [
        ('核', 'DNAを含み、細胞の遺伝情報を保持する構造', 'biology.cell.common.structure'),
        ('ミトコンドリア', '呼吸によりATPをつくる細胞小器官', 'biology.cell.common.structure'),
        ('葉緑体', '光合成を行う細胞小器官', 'biology.cell.common.structure'),
        ('リボソーム', 'タンパク質合成の場となる粒子', 'biology.cell.common.structure'),
        ('細胞膜', '細胞の内外を仕切り、物質の出入りを調節する膜', 'biology.molecule.protein.membrane'),
        ('細胞壁', '植物細胞の外側にあり、セルロースを主成分とする構造', 'biology.cell.common.structure'),
        ('液胞', '植物細胞で発達し、細胞液を含む構造', 'biology.cell.common.structure'),
        ('原核細胞', '核膜に包まれた核をもたない細胞', 'biology.cell.common.kinds'),
        ('真核細胞', '核膜に包まれた核をもつ細胞', 'biology.cell.common.kinds'),
        ('ATP', 'アデノシンに3つのリン酸が結合した、エネルギーの通貨となる物質', 'biology.cell.energy.atp'),
        ('酵素', '生体内の化学反応を促進する、主にタンパク質からなる触媒', 'biology.cell.energy.enzyme'),
        ('基質特異性', '酵素が特定の物質にだけはたらく性質', 'biology.cell.energy.enzyme'),
        ('最適温度', '酵素の反応速度が最大になる温度', 'biology.cell.energy.enzyme'),
        ('二重らせん構造', 'DNAの2本のヌクレオチド鎖がねじれて巻きついた構造', 'biology.cell.dna.structure'),
        ('半保存的複製', '新しいDNAがもとの1本鎖と新しい1本鎖からなる複製のしかた', 'biology.gene.expression.replication'),
        ('転写', 'DNAの塩基配列をもとにRNAを合成すること', 'biology.gene.expression.transcription'),
        ('翻訳', 'mRNAの塩基配列をもとにタンパク質を合成すること', 'biology.cell.dna.expression'),
        ('コドン', 'mRNAの連続する3つの塩基の並びで、1つのアミノ酸を指定するもの', 'biology.cell.dna.expression'),
        ('ゲノム', 'ある生物の生存に必要な遺伝情報のひとそろい', 'biology.cell.dna.structure'),
        ('セントラルドグマ', '遺伝情報がDNA→RNA→タンパク質の順に流れるという考え', 'biology.cell.dna.expression'),
        ('解糖系', 'グルコースをピルビン酸に分解する、細胞質基質での反応系', 'biology.molecule.metabolism.respiration'),
        ('クエン酸回路', 'ミトコンドリアのマトリックスで進む、呼吸の反応系', 'biology.molecule.metabolism.respiration'),
        ('電子伝達系', 'ミトコンドリア内膜で多くのATPを合成する反応系', 'biology.molecule.metabolism.respiration'),
        ('アルコール発酵', '酵母がグルコースをエタノールと二酸化炭素に分解する反応', 'biology.molecule.metabolism.fermentation'),
        ('乳酸発酵', '乳酸菌がグルコースを乳酸に分解する反応', 'biology.molecule.metabolism.fermentation'),
        ('カルビン回路', '葉緑体のストロマで二酸化炭素を固定する反応系', 'biology.molecule.metabolism.photosynthesis'),
        ('化学合成', '無機物の酸化で得たエネルギーで炭酸同化を行うこと', 'biology.molecule.metabolism.chemosynthesis'),
        ('減数分裂', '染色体数が半分になる、配偶子をつくる細胞分裂', 'biology.evolution.origin.meiosis'),
        ('乗換え', '減数分裂で相同染色体の一部が交換されること', 'biology.evolution.origin.meiosis'),
        ('PCR法', 'DNAの特定の領域を短時間で大量に増やす方法', 'biology.gene.development.technology'),
        ('制限酵素', 'DNAの特定の塩基配列を認識して切断する酵素', 'biology.gene.development.technology'),
    ]),
    'bio_body': ('からだと生態', [
        ('交感神経', '興奮・緊張時にはたらき、心拍数を増やす自律神経', 'biology.body.nerve.autonomic'),
        ('副交感神経', '安静時にはたらき、消化管の運動を促す自律神経', 'biology.body.nerve.autonomic'),
        ('インスリン', 'すい臓のランゲルハンス島B細胞から分泌され、血糖濃度を下げるホルモン', 'biology.body.homeostasis.glucose'),
        ('グルカゴン', 'すい臓のランゲルハンス島A細胞から分泌され、血糖濃度を上げるホルモン', 'biology.body.homeostasis.glucose'),
        ('アドレナリン', '副腎髄質から分泌され、血糖濃度を上げるホルモン', 'biology.body.nerve.hormone'),
        ('チロキシン', '甲状腺から分泌され、代謝を促進するホルモン', 'biology.body.nerve.hormone'),
        ('バソプレシン', '脳下垂体後葉から分泌され、腎臓での水の再吸収を促すホルモン', 'biology.body.homeostasis.organ'),
        ('負のフィードバック', '結果が原因を抑えるようにはたらく調節のしくみ', 'biology.body.nerve.feedback'),
        ('間脳視床下部', '自律神経系と内分泌系の中枢', 'biology.body.nerve.hormone'),
        ('赤血球', 'ヘモグロビンを含み、酸素を運ぶ血球', 'biology.body.homeostasis.fluid'),
        ('血小板', '血液凝固にはたらく血球', 'biology.body.homeostasis.fluid'),
        ('肝臓', '尿素の合成やグリコーゲンの貯蔵を行う器官', 'biology.body.homeostasis.organ'),
        ('腎臓', '血液をろ過して尿をつくる器官', 'biology.body.homeostasis.organ'),
        ('食作用', '好中球やマクロファージが異物を取り込んで分解するはたらき', 'biology.body.immunity.innate'),
        ('抗体', 'B細胞が分化した形質細胞がつくる、抗原と特異的に結合するタンパク質', 'biology.body.immunity.adaptive'),
        ('免疫記憶', '一度侵入した抗原の情報を記憶細胞が保持すること', 'biology.body.immunity.adaptive'),
        ('ワクチン', '弱毒化した病原体などを接種し、免疫記憶をつくらせるもの', 'biology.body.immunity.disease'),
        ('アレルギー', '免疫反応が過敏に起こり、からだに不利益をもたらすこと', 'biology.body.immunity.disease'),
        ('遷移', '植生が時間とともに移り変わっていくこと', 'biology.ecology.vegetation.succession'),
        ('極相', '遷移の最終段階で、構成種が大きく変化しない安定した状態', 'biology.ecology.vegetation.succession'),
        ('陽樹', '強い光の下でよく成長し、遷移の初期に森林をつくる樹木', 'biology.ecology.vegetation.succession'),
        ('バイオーム', 'ある地域の植生とそこにすむ動物などを含めた生物のまとまり', 'biology.ecology.vegetation.biome'),
        ('生産者', '光合成などで無機物から有機物をつくる生物', 'biology.ecology.ecosystem.structure'),
        ('分解者', '遺体や排出物の有機物を無機物に分解する生物', 'biology.ecology.ecosystem.structure'),
        ('食物網', '食う・食われるの関係が網目状につながったもの', 'biology.ecology.ecosystem.structure'),
        ('生物濃縮', '特定の物質が食物連鎖を通じて高次の消費者に高濃度で蓄積する現象', 'biology.ecology.ecosystem.conservation'),
        ('外来生物', '人間の活動によって本来の生息地から別の地域に持ち込まれた生物', 'biology.ecology.ecosystem.conservation'),
        ('キーストーン種', '生態系のバランスを保つうえで大きな影響を与える種', 'biology.ecology.ecosystem.conservation'),
        ('相利共生', '2種の生物がたがいに利益を受ける関係', 'biology.ecology.population.interaction'),
        ('種間競争', '生活に必要な資源が共通する異種の生物どうしの争い', 'biology.ecology.population.interaction'),
        ('自然選択', '環境に適した形質をもつ個体がより多くの子を残すこと', 'biology.evolution.origin.mechanism'),
        ('遺伝的浮動', '偶然によって集団内の遺伝子頻度が変化すること', 'biology.evolution.origin.mechanism'),
        ('3ドメイン説', '生物を細菌・アーキア・真核生物の3つに分ける考え', 'biology.evolution.phylogeny.domain'),
        ('オーキシン', '植物の成長を促し、屈性に関わる植物ホルモン', 'biology.response.plant.hormone'),
        ('アブシシン酸', '気孔を閉じさせ、種子の休眠を維持する植物ホルモン', 'biology.response.plant.hormone'),
        ('ジベレリン', '茎の伸長や種子の発芽を促進する植物ホルモン', 'biology.response.plant.hormone'),
        ('フィトクロム', '赤色光と遠赤色光を吸収する植物の光受容体', 'biology.response.plant.light'),
        ('光周性', '日長の変化に反応して花芽形成などが起こる性質', 'biology.response.plant.light'),
        ('活動電位', 'ニューロンが興奮したときに生じる膜電位の一時的な変化', 'biology.response.animal.neuron'),
        ('シナプス', 'ニューロンどうしの接続部分', 'biology.response.animal.neuron'),
        ('小脳', 'からだの平衡を保ち、運動を調節する脳の部分', 'biology.response.animal.brain'),
        ('延髄', '呼吸や心臓拍動の中枢がある脳の部分', 'biology.response.animal.brain'),
        ('かぎ刺激', '動物に特定の行動を引き起こす刺激', 'biology.response.animal.behavior'),
        ('刷込み', '生まれて間もない時期に、見たものを親として記憶する学習', 'biology.response.animal.behavior'),
    ]),
    'chem_term': ('化学の用語', [
        ('ろ過', '液体と、その液体に溶けない固体をろ紙で分ける操作', 'chemistry.structure.life.separation'),
        ('蒸留', '液体を加熱して気体にし、冷やして再び液体にして分ける操作', 'chemistry.structure.life.separation'),
        ('昇華法', '固体が直接気体になる性質を利用して分ける操作', 'chemistry.structure.life.separation'),
        ('再結晶', '温度による溶解度の差を利用して固体を精製する操作', 'chemistry.structure.life.separation'),
        ('同素体', '同じ元素からなる単体で、性質が異なるもの', 'chemistry.structure.life.element'),
        ('炎色反応', '物質を炎の中に入れたとき、元素特有の色を示す現象', 'chemistry.structure.life.test'),
        ('同位体', '原子番号が同じで質量数が異なる原子', 'chemistry.structure.atom.structure'),
        ('価電子', '最外殻にあり、化学結合などに関わる電子', 'chemistry.structure.atom.config'),
        ('イオン化エネルギー', '原子から電子1個を取り去って1価の陽イオンにするのに必要なエネルギー', 'chemistry.structure.atom.ion'),
        ('電子親和力', '原子が電子1個を受け取って1価の陰イオンになるときに放出されるエネルギー', 'chemistry.structure.atom.ion'),
        ('電気陰性度', '原子が共有電子対を引きつける強さの尺度', 'chemistry.structure.bond.polarity'),
        ('イオン結合', '陽イオンと陰イオンが静電気的な引力で結びついた結合', 'chemistry.structure.bond.ionic'),
        ('共有結合', '原子どうしが電子を出し合い、電子対を共有してできる結合', 'chemistry.structure.bond.covalent'),
        ('配位結合', '一方の原子の非共有電子対を共有してできる結合', 'chemistry.structure.bond.covalent'),
        ('金属結合', '自由電子によって金属原子どうしが結びついた結合', 'chemistry.structure.bond.metal'),
        ('水素結合', 'F・O・N に結合した H が、別の分子の F・O・N と引き合う結合', 'chemistry.structure.bond.intermolecular'),
        ('ファンデルワールス力', 'すべての分子間にはたらく弱い引力', 'chemistry.structure.bond.intermolecular'),
        ('アボガドロ定数', '1 mol あたりの粒子の数（約 6.0×10²³ /mol）', 'chemistry.change.mole.mole'),
        ('アレニウスの定義', '水に溶けて H⁺ を生じる物質を酸、OH⁻ を生じる物質を塩基とする定義', 'chemistry.change.acid.define'),
        ('ブレンステッド・ローリーの定義', 'H⁺ を与える物質を酸、受け取る物質を塩基とする定義', 'chemistry.change.acid.define'),
        ('中和', '酸と塩基が反応して、たがいの性質を打ち消し合う反応', 'chemistry.change.acid.neutral'),
        ('塩の加水分解', '弱酸や弱塩基からなる塩が水と反応して酸性や塩基性を示すこと', 'chemistry.change.acid.salt'),
        ('酸化剤', '相手の物質を酸化し、自身は還元される物質', 'chemistry.change.redox.agent'),
        ('還元剤', '相手の物質を還元し、自身は酸化される物質', 'chemistry.change.redox.agent'),
        ('イオン化傾向', '金属の単体が水溶液中で陽イオンになろうとする性質', 'chemistry.change.redox.ionization'),
        ('ダニエル電池', '亜鉛と銅を電極とし、硫酸亜鉛水溶液と硫酸銅(II)水溶液を用いる電池', 'chemistry.change.redox.cell'),
        ('蒸気圧', '気液平衡のときに蒸気が示す圧力', 'chemistry.state.gas.vapor'),
        ('分圧', '混合気体の各成分が単独で全体積を占めたときに示す圧力', 'chemistry.state.gas.mixture'),
        ('理想気体', '分子自身の体積と分子間力がないと仮定した気体', 'chemistry.state.gas.real'),
        ('凝固点降下', '溶液の凝固点が純溶媒より低くなる現象', 'chemistry.state.solution.colligative'),
        ('浸透圧', '半透膜を通って溶媒が溶液側へ移動しようとする圧力', 'chemistry.state.solution.colligative'),
        ('チンダル現象', 'コロイド溶液に光を当てると光の通路が見える現象', 'chemistry.state.solution.colloid'),
        ('ヘスの法則', '反応熱は反応の初めと終わりの状態だけで決まり、経路によらないという法則', 'chemistry.equilibrium.energy.hess'),
        ('活性化エネルギー', '反応が起こるために必要な最小のエネルギー', 'chemistry.equilibrium.rate.rate'),
        ('触媒', '自身は変化せず、反応の活性化エネルギーを小さくして反応を速める物質', 'chemistry.equilibrium.rate.rate'),
        ('ルシャトリエの原理', '平衡状態の条件を変えると、その影響をやわらげる向きに平衡が移動するという原理', 'chemistry.equilibrium.rate.shift'),
        ('緩衝液', '少量の酸や塩基を加えても pH がほとんど変化しない溶液', 'chemistry.equilibrium.rate.ionic'),
        ('ハーバー・ボッシュ法', '窒素と水素からアンモニアを合成する工業的製法', 'chemistry.inorganic.metal.industry'),
        ('オストワルト法', 'アンモニアを原料に硝酸をつくる工業的製法', 'chemistry.inorganic.nonmetal.nitrogen'),
        ('接触法', '二酸化硫黄を酸化して硫酸をつくる工業的製法', 'chemistry.inorganic.nonmetal.oxygen'),
        ('アンモニアソーダ法', '炭酸ナトリウムをつくる工業的製法（ソルベー法）', 'chemistry.inorganic.metal.alkali'),
        ('両性金属', 'Al・Zn・Sn・Pb など、酸とも強塩基とも反応する金属', 'chemistry.inorganic.metal.amphoteric'),
        ('錯イオン', '金属イオンに配位子が配位結合してできたイオン', 'chemistry.inorganic.metal.transition'),
        ('構造異性体', '分子式は同じだが、原子のつながり方が異なる化合物', 'chemistry.organic.basic.isomer'),
        ('鏡像異性体', '鏡に映した関係にあり、重ね合わせることができない立体異性体', 'chemistry.organic.basic.isomer'),
        ('付加反応', '二重結合などが開いて、他の原子や原子団が結合する反応', 'chemistry.organic.aliphatic.hydrocarbon'),
        ('ヨードホルム反応', 'CH₃CO− などの構造をもつ化合物で黄色沈殿が生じる反応', 'chemistry.organic.aliphatic.carbonyl'),
        ('銀鏡反応', 'アルデヒドがアンモニア性硝酸銀水溶液を還元して銀を析出させる反応', 'chemistry.organic.aliphatic.carbonyl'),
        ('エステル化', 'カルボン酸とアルコールから水がとれてエステルができる反応', 'chemistry.organic.aliphatic.acid'),
        ('けん化', 'エステルを塩基で加水分解すること', 'chemistry.organic.aliphatic.fat'),
        ('置換反応', '分子中の原子が別の原子や原子団に置き換わる反応', 'chemistry.organic.aromatic.benzene'),
        ('ジアゾ化', 'アニリンに亜硝酸ナトリウムと塩酸を低温で反応させる反応', 'chemistry.organic.aromatic.amine'),
        ('付加重合', '二重結合をもつ単量体が次々に付加してつながる重合', 'chemistry.organic.polymer.synthetic'),
        ('縮合重合', '単量体から水などの小さな分子がとれてつながる重合', 'chemistry.organic.polymer.synthetic'),
        ('ペプチド結合', 'アミノ酸どうしのカルボキシ基とアミノ基が縮合してできる結合', 'chemistry.organic.polymer.protein'),
        ('ビウレット反応', 'トリペプチド以上のペプチドで赤紫色を示す反応', 'chemistry.organic.polymer.protein'),
        ('ニンヒドリン反応', 'アミノ酸の検出に使われ、赤紫〜青紫色を示す反応', 'chemistry.organic.polymer.protein'),
    ]),
    'phys_term': ('物理の用語', [
        ('慣性の法則', '力がはたらかなければ、物体は静止または等速直線運動を続けるという法則', 'physics.mechanics.newton.laws'),
        ('作用・反作用の法則', '物体Aが物体Bに力を加えると、BもAに同じ大きさで逆向きの力を加えるという法則', 'physics.mechanics.newton.laws'),
        ('終端速度', '空気抵抗と重力がつり合い、一定になった落下の速さ', 'physics.mechanics.newton.resistance'),
        ('重心', '物体の各部分にはたらく重力の合力の作用点', 'physics.mechanics.rigid.center'),
        ('反発係数', '衝突前後の相対速度の大きさの比', 'physics.mechanics.momentum.collision'),
        ('慣性力', '加速度運動する観測者から見たときに現れる見かけの力', 'physics.mechanics.circular.inertial'),
        ('単振動', '等速円運動の正射影として表される往復運動', 'physics.mechanics.circular.shm'),
        ('万有引力', '質量をもつすべての物体の間にはたらく引力', 'physics.mechanics.circular.gravity'),
        ('ケプラーの第3法則', '惑星の公転周期の2乗が、軌道の長半径の3乗に比例するという法則', 'physics.mechanics.circular.gravity'),
        ('絶対温度', '−273℃を0とする温度目盛り（単位 K）', 'physics.thermo.heat.temperature'),
        ('潜熱', '状態変化のために使われ、温度変化を起こさない熱', 'physics.thermo.heat.state'),
        ('熱力学第一法則', '気体が得た熱量は、内部エネルギーの増加と外部にした仕事の和に等しいという法則', 'physics.thermo.gas.first'),
        ('断熱変化', '外部と熱のやりとりをせずに起こる気体の状態変化', 'physics.thermo.gas.first'),
        ('熱効率', '熱機関が得た熱量のうち、仕事に変わった割合', 'physics.thermo.gas.cycle'),
        ('横波', '媒質の振動方向が波の進行方向と垂直な波', 'physics.waves.basic.kinds'),
        ('縦波', '媒質の振動方向が波の進行方向と平行な波（疎密波）', 'physics.waves.basic.kinds'),
        ('重ね合わせの原理', '2つの波が出会うと、変位がたし合わされるという原理', 'physics.waves.basic.superposition'),
        ('定常波', '逆向きに進む同じ波が重なってできる、進まない波', 'physics.waves.basic.superposition'),
        ('回折', '波が障害物の裏側にも回り込む現象', 'physics.waves.basic.reflection'),
        ('屈折', '波が異なる媒質に進むとき、進む向きが変わる現象', 'physics.waves.basic.reflection'),
        ('共鳴', '物体が固有振動数と等しい振動数の外力で大きく振動する現象', 'physics.waves.sound.column'),
        ('ドップラー効果', '音源や観測者が動くことで、聞こえる音の振動数が変わる現象', 'physics.waves.sound.doppler'),
        ('全反射', '屈折率の大きい媒質から小さい媒質へ進む光が、境界ですべて反射される現象', 'physics.waves.light.nature'),
        ('分散', '光が屈折するとき、波長によって屈折率が異なり色に分かれる現象', 'physics.waves.light.nature'),
        ('焦点', 'レンズの光軸に平行な光線が屈折後に集まる点', 'physics.waves.light.lens'),
        ('干渉', '2つ以上の波が重なり合って強め合ったり弱め合ったりする現象', 'physics.waves.light.interference'),
        ('電気量保存の法則', '電荷のやりとりの前後で電気量の総和は変わらないという法則', 'physics.em.current.charge'),
        ('ジュール熱', '抵抗に電流を流したときに発生する熱', 'physics.em.current.power'),
        ('実効値', '交流の電圧や電流を、同じ電力を生じる直流の値で表したもの', 'physics.em.current.ac'),
        ('等電位面', '電位が等しい点を連ねた面', 'physics.em.field.potential'),
        ('キルヒホッフの法則', '回路の分岐点での電流の和と、閉回路での電圧の関係を表す法則', 'physics.em.field.circuit'),
        ('右ねじの法則', '電流の向きと、そのまわりにできる磁場の向きの関係を表す法則', 'physics.em.magnetism.field'),
        ('ローレンツ力', '磁場中を運動する荷電粒子が受ける力', 'physics.em.magnetism.force'),
        ('電磁誘導', 'コイルを貫く磁束が変化すると、コイルに起電力が生じる現象', 'physics.em.magnetism.induction'),
        ('レンツの法則', '誘導電流は、磁束の変化をさまたげる向きに流れるという法則', 'physics.em.magnetism.induction'),
        ('自己誘導', 'コイル自身を流れる電流の変化によって、そのコイルに起電力が生じる現象', 'physics.em.magnetism.inductance'),
        ('変圧器', '電磁誘導を利用して交流の電圧を変える装置', 'physics.em.magnetism.ac'),
        ('電子の比電荷', '電子の電気量の大きさを質量で割った値', 'physics.atom.quantum.electron'),
        ('光電効果', '金属に光を当てると電子が飛び出す現象', 'physics.atom.quantum.photo'),
        ('限界振動数', '光電効果が起こる最小の光の振動数', 'physics.atom.quantum.photo'),
        ('ブラッグ反射', '結晶にX線を当てたとき、特定の条件で反射X線が強め合う現象', 'physics.atom.quantum.xray'),
        ('物質波', '電子などの粒子が示す波動性を表す波（ド・ブロイ波）', 'physics.atom.quantum.wave'),
        ('エネルギー準位', '原子内の電子がとりうるとびとびのエネルギーの値', 'physics.atom.nucleus.bohr'),
        ('α線', 'ヘリウム原子核の流れで、電離作用が強く透過力が弱い放射線', 'physics.atom.nucleus.decay'),
        ('β線', '原子核から放出される電子の流れ', 'physics.atom.nucleus.decay'),
        ('γ線', '波長が非常に短い電磁波で、透過力が強い放射線', 'physics.atom.nucleus.decay'),
        ('核分裂', '重い原子核が分裂して、より軽い原子核になる反応', 'physics.atom.nucleus.reaction'),
        ('質量欠損', '原子核の質量が、構成する核子の質量の和より小さいこと', 'physics.atom.nucleus.reaction'),
        ('クォーク', '陽子や中性子を構成する素粒子', 'physics.atom.nucleus.particle'),
    ]),
    'earth_term': ('地学の用語', [
        ('ジオイド', '平均海水面を陸地まで延長して地球全体をおおうと考えた面', 'earth.solid.shape.shape'),
        ('モホロビチッチ不連続面', '地殻とマントルの境界', 'earth.solid.shape.interior'),
        ('外核', '主に液体の鉄からなる、地球の核の外側の部分', 'earth.solid.shape.interior'),
        ('プレート', '地球の表面をおおう、厚さ100 km程度のかたい岩盤', 'earth.solid.plate.plate'),
        ('海溝', '海洋プレートが沈み込む場所にできる深い溝', 'earth.solid.plate.plate'),
        ('海嶺', 'プレートが生まれる、海底の大山脈', 'earth.solid.plate.plate'),
        ('大陸移動説', 'ウェゲナーが唱えた、大陸が移動するという説', 'earth.solid.plate.history'),
        ('ホットスポット', 'プレートの下から上昇するマントルによって火山ができる場所', 'earth.solid.plate.hotspot'),
        ('震源', '地下で地震の岩盤の破壊が始まった点', 'earth.solid.quake.mechanism'),
        ('活断層', '最近の地質時代にくり返し活動し、今後も活動する可能性のある断層', 'earth.solid.quake.mechanism'),
        ('マグニチュード', '地震の規模（放出されたエネルギー）を表す尺度', 'earth.solid.quake.scale'),
        ('震度', 'ある地点での地震のゆれの強さ', 'earth.solid.quake.scale'),
        ('初期微動', '地震で最初に届くP波によるゆれ', 'earth.solid.quake.wave'),
        ('液状化', '地震のゆれで砂の地盤が液体のようになる現象', 'earth.solid.quake.disaster'),
        ('マグマ', '地下の岩石がとけてできた高温の物質', 'earth.solid.volcano.magma'),
        ('火山岩', 'マグマが地表付近で急に冷えてできた、斑状組織の岩石', 'earth.solid.volcano.rock'),
        ('深成岩', 'マグマが地下深くでゆっくり冷えてできた、等粒状組織の岩石', 'earth.solid.volcano.rock'),
        ('造岩鉱物', '岩石をつくる鉱物', 'earth.solid.volcano.mineral'),
        ('造山運動', '大規模な地殻変動によって山脈ができる運動', 'earth.solid.deform.orogeny'),
        ('変成岩', '既存の岩石が熱や圧力で別の岩石に変わったもの', 'earth.solid.deform.metamorphic'),
        ('地層累重の法則', '地層は下にあるものほど古いという法則', 'earth.history.strata.stratum'),
        ('不整合', '地層の堆積が一時中断したことを示す上下の地層の関係', 'earth.history.strata.stratum'),
        ('続成作用', '堆積物が長い時間をかけて固まり、堆積岩になる作用', 'earth.history.strata.sediment'),
        ('示準化石', '地層が堆積した時代を知る手がかりとなる化石', 'earth.history.strata.fossil'),
        ('示相化石', '地層が堆積した当時の環境を知る手がかりとなる化石', 'earth.history.strata.fossil'),
        ('放射年代', '放射性同位体の崩壊を利用して求めた岩石の年代', 'earth.history.strata.age'),
        ('ストロマトライト', 'シアノバクテリアがつくった層状の岩石', 'earth.history.life.early'),
        ('カンブリア紀の爆発', '古生代のはじめに多様な動物が急に出現したこと', 'earth.history.life.paleozoic'),
        ('アンモナイト', '中生代の代表的な示準化石となる頭足類', 'earth.history.life.mesozoic'),
        ('大量絶滅', '短い期間に多くの生物種が絶滅したできごと', 'earth.history.life.extinction'),
        ('付加体', '海洋プレートの沈み込みで、海溝で陸側にはぎ取られて付け加わった地質体', 'earth.history.life.japan'),
        ('対流圏', '地表から高度約11 kmまでの、天気の変化が起こる大気の層', 'earth.atmos.structure.layer'),
        ('成層圏', '対流圏の上にあり、オゾン層を含む大気の層', 'earth.atmos.structure.layer'),
        ('温室効果', '大気中の気体が地表からの赤外線を吸収し、地表をあたためるはたらき', 'earth.atmos.structure.radiation'),
        ('露点', '空気中の水蒸気が凝結しはじめる温度', 'earth.atmos.structure.water'),
        ('偏西風', '中緯度の上空を西から東へふく風', 'earth.atmos.circulation.atmos'),
        ('貿易風', '低緯度で東から西へふく風', 'earth.atmos.circulation.atmos'),
        ('黒潮', '日本の太平洋側を北上する暖流', 'earth.atmos.circulation.ocean'),
        ('エルニーニョ現象', '東太平洋赤道域の海面水温が平年より高くなる現象', 'earth.atmos.circulation.interaction'),
        ('転向力', '地球の自転によって運動する物体にはたらく見かけの力（コリオリの力）', 'earth.atmos.weather.wind'),
        ('寒冷前線', '寒気が暖気の下にもぐり込んで進む前線', 'earth.atmos.weather.front'),
        ('温暖前線', '暖気が寒気の上をはい上がって進む前線', 'earth.atmos.weather.front'),
        ('台風', '北西太平洋で発達した熱帯低気圧のうち、最大風速が約17 m/s以上のもの', 'earth.atmos.weather.typhoon'),
        ('梅雨前線', '初夏にオホーツク海気団と小笠原気団の間にできる停滞前線', 'earth.atmos.weather.japan'),
        ('オゾンホール', '南極上空のオゾン量が極端に少なくなる現象', 'earth.atmos.environment.ozone'),
        ('黒点', '太陽の光球に見える、周囲より温度の低い暗い部分', 'earth.space.solar.sun'),
        ('地球型惑星', '岩石と金属からなり、密度の大きい惑星', 'earth.space.solar.planet'),
        ('木星型惑星', '主に水素やヘリウムからなり、大きくて密度の小さい惑星', 'earth.space.solar.planet'),
        ('原始太陽系円盤', '原始太陽のまわりにできた、ガスと塵の円盤', 'earth.space.solar.origin'),
        ('年周視差', '地球の公転によって恒星の見える方向が変わる角度の半分', 'earth.space.solar.motion'),
        ('HR図', '恒星の表面温度と絶対等級の関係を示した図', 'earth.space.star.hr'),
        ('主系列星', '中心部で水素の核融合を行っている恒星', 'earth.space.star.hr'),
        ('白色矮星', '太陽程度の質量の恒星が最後に残る、小さく高密度の天体', 'earth.space.star.evolution'),
        ('銀河系', '太陽系を含む、約2000億個の恒星からなる銀河', 'earth.space.universe.galaxy'),
        ('ハッブル・ルメートルの法則', '遠い銀河ほど速い速さで遠ざかっているという法則', 'earth.space.universe.expansion'),
        ('ビッグバン', '宇宙が高温・高密度の状態から始まったとする考え', 'earth.space.universe.expansion'),
    ]),
}


def facts(key, rows, r):
    qs = []
    for i, (term, desc, unit) in enumerate(rows):
        others = [x for x in rows if x[0] != term]
        w = r.sample(others, 3)
        a = [term] + [x[0] for x in w]
        r.shuffle(a)
        qs.append({'prompt': '次の説明にあてはまる用語は？', 'sentence': desc, 'choices': a, 'answerIndex': a.index(term),
                   'explanation': f'{term}：{desc}。', 'unit': U + unit, 'category': 'knowledge'})
        w = r.sample(others, 3)
        b = [desc] + [x[1] for x in w]
        r.shuffle(b)
        qs.append({'prompt': f'「{term}」の説明として正しいものは？', 'choices': b, 'answerIndex': b.index(desc),
                   'explanation': f'{term}：{desc}。' + ' ほかの選択肢は ' + '、'.join(x[0] for x in w) + ' の説明。', 'unit': U + unit, 'category': 'knowledge'})
        qs.append({'format': 'written', 'prompt': '次の説明にあてはまる用語を書きなさい。', 'sentence': desc,
                   'written': {'modelAnswer': term, 'rubric': [{'point': f'「{term}」と書けている', 'score': 1}]},
                   'explanation': f'{term}：{desc}。', 'unit': U + unit, 'category': 'knowledge'})
    return qs


def main():
    existing = MAP.read_text(encoding='utf-8')
    add, sets, total = [], [], 0

    def write(set_id, title, unit, qs):
        nonlocal total
        for i, q in enumerate(qs):
            q['id'] = f'{set_id}_{i + 1:03d}'
            q.setdefault('unit', unit)
            q['unitLocked'] = True
            q.setdefault('category', 'calculation')
        (QDIR / f'{set_id}.json').write_text(json.dumps({'setId': set_id, 'worldId': 'science', 'origin': 'original', 'version': 1,
                                                          'questions': qs}, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
        total += len(qs)
        sets.append([set_id, title])
        if f'\n{set_id} ' not in '\n' + existing:
            add.append(f'{set_id} science {unit}')

    for key, (title, unit, f) in CALC.items():
        r = random.Random('sci-' + key)
        qs, seen, tries = [], set(), 0
        while len(qs) < N and tries < N * 20:
            tries += 1
            q = f(r)
            if q['prompt'] in seen:
                continue
            seen.add(q['prompt'])
            qs.append(q)
        write(f'science_gd_{key}', title, unit, qs)
    for key, (title, rows) in FACTS.items():
        write(f'science_gd_{key}', title, U + rows[0][2], facts(key, rows, random.Random('sci-' + key)))
    if add:
        with MAP.open('a', encoding='utf-8') as fh:
            fh.write('\n'.join(add) + '\n')
    (pathlib.Path(__file__).parent / 'science_sets.json').write_text(json.dumps(sets, ensure_ascii=False) + '\n', encoding='utf-8')
    print('science', len(sets), 'sets', total, 'questions')


if __name__ == '__main__':
    main()
