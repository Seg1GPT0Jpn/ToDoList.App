"""オフライン検索の「一次資料」（公的な機関が出している、もとのデータ）を作る。

  python3 make_docs.py constitution.xml periodic.json constants.txt ja_names.tsv docs.tsv

- 日本国憲法の全文：e-Gov 法令検索（デジタル庁）の API。法令は著作権の対象外（著作権法第13条）
  https://laws.e-gov.go.jp/api/1/lawdata/321CONSTITUTION
- 元素のデータ：PubChem（米国国立衛生研究所。パブリックドメイン）
  https://pubchem.ncbi.nlm.nih.gov/rest/pug/periodictable/JSON
- 物理定数：NIST CODATA 2022（米国国立標準技術研究所。パブリックドメイン）
  https://physics.nist.gov/cuu/Constants/Table/allascii.txt

ja_names.tsv：英語の題名 \t 日本語の題名（ウィキペディアの言語間リンクから。元素の日本語名に使う）

出力（1行1項目）：資料名 \t 見出し \t 別名(\x1f区切り) \t 本文 \t 出典 \t URL \t 教科
"""
import json
import re
import sys
import xml.etree.ElementTree as ET

CONST_XML, PERIODIC, CONSTANTS, JA_NAMES, OUT = sys.argv[1:6]

KANJI = {'〇': 0, '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9}


def kanji_num(s):
    """漢数字（百三 まで）を数にする"""
    n = 0
    cur = 0
    for ch in s:
        if ch in KANJI:
            cur = KANJI[ch]
        elif ch == '十':
            n += (cur or 1) * 10
            cur = 0
        elif ch == '百':
            n += (cur or 1) * 100
            cur = 0
    return n + cur


def text_of(el):
    return ''.join(el.itertext()).strip()


def constitution():
    root = ET.parse(CONST_XML).getroot()
    law = root.find('.//Law')
    body = law.find('LawBody')
    src = 'e-Gov 法令検索（デジタル庁）'
    url = 'https://laws.e-gov.go.jp/law/321CONSTITUTION'
    out = []
    pre = body.find('Preamble')
    if pre is not None:
        text = '\n'.join(text_of(p) for p in pre.findall('Paragraph'))
        out.append(('日本国憲法', '前文', ['憲法前文'], text, src, url, '社会'))
    for ch in body.iter('Chapter'):
        chap = text_of(ch.find('ChapterTitle'))
        for art in ch.findall('Article'):
            title = text_of(art.find('ArticleTitle'))  # 第九条
            cap = art.find('ArticleCaption')
            paras = []
            for p in art.findall('Paragraph'):
                num = text_of(p.find('ParagraphNum')) if p.find('ParagraphNum') is not None else ''
                sent = text_of(p.find('ParagraphSentence'))
                items = [text_of(i) for i in p.findall('Item')]
                paras.append(' '.join(x for x in [num, sent] if x) + ('\n' + '\n'.join(items) if items else ''))
            n = kanji_num(title.replace('第', '').replace('条', ''))
            aliases = [f'憲法{n}条', f'第{n}条', f'憲法第{n}条', f'日本国憲法第{n}条']
            heading = f'{title}（{chap}）'
            if cap is not None:
                heading += text_of(cap)
            out.append(('日本国憲法', heading, aliases, '\n'.join(paras), src, url, '社会'))
    return out


STATE = {'Gas': '気体', 'Liquid': '液体', 'Solid': '固体', 'Expected to be a Solid': '固体（予想）',
         'Expected to be a Gas': '気体（予想）'}
BLOCK = {'Nonmetal': '非金属', 'Noble gas': '貴ガス', 'Alkali metal': 'アルカリ金属',
         'Alkaline earth metal': 'アルカリ土類金属', 'Metalloid': '半金属', 'Halogen': 'ハロゲン',
         'Post-transition metal': '典型金属（遷移後金属）', 'Transition metal': '遷移金属',
         'Lanthanide': 'ランタノイド', 'Actinide': 'アクチノイド'}


def elements(ja):
    d = json.load(open(PERIODIC, encoding='utf-8'))['Table']
    cols = d['Columns']['Column']
    out = []
    for row in d['Row']:
        c = dict(zip(cols, row['Cell']))
        en = c['Name']
        # PubChem は米国のつづり（ウィキペディアは英国のつづり）
        alt = {'Aluminum': 'Aluminium', 'Cesium': 'Caesium', 'Sulfur': 'Sulphur'}.get(en, en)
        name = ja.get(en) or ja.get(alt) or ja.get(f'{en} (element)') or en
        name = re.sub(r'\s*\(.*\)$', '', name)
        parts = [f"原子番号 {c['AtomicNumber']}", f"元素記号 {c['Symbol']}", f'英語名 {en}']
        if c.get('AtomicWeight'):
            parts.append(f"原子量 {c['AtomicWeight']}")
        if c.get('ElectronConfiguration'):
            parts.append(f"電子配置 {c['ElectronConfiguration']}")
        if c.get('Electronegativity'):
            parts.append(f"電気陰性度（ポーリング） {c['Electronegativity']}")
        if c.get('IonizationEnergy'):
            parts.append(f"イオン化エネルギー {c['IonizationEnergy']} eV")
        if c.get('OxidationStates'):
            parts.append(f"酸化数 {c['OxidationStates']}")
        def celsius(k):
            try:
                return f'（{float(k) - 273.15:.2f} ℃）'
            except ValueError:
                return ''

        if c.get('MeltingPoint'):
            parts.append(f"融点 {c['MeltingPoint']} K{celsius(c['MeltingPoint'])}")
        if c.get('BoilingPoint'):
            parts.append(f"沸点 {c['BoilingPoint']} K{celsius(c['BoilingPoint'])}")
        if c.get('Density'):
            parts.append(f"密度 {c['Density']} g/cm³")
        if c.get('StandardState'):
            parts.append(f"常温での状態 {STATE.get(c['StandardState'], c['StandardState'])}")
        if c.get('GroupBlock'):
            parts.append(f"分類 {BLOCK.get(c['GroupBlock'], c['GroupBlock'])}")
        if c.get('YearDiscovered'):
            y = c['YearDiscovered']
            parts.append('発見 ' + ('古代から知られていた' if y == 'Ancient' else f'{y}年'))
        out.append(('元素のデータ', f"{name}（{c['Symbol']}）", [name, c['Symbol'], en, f"{name}の性質"],
                    '\n'.join(parts), 'PubChem（米国国立衛生研究所）',
                    f"https://pubchem.ncbi.nlm.nih.gov/element/{c['AtomicNumber']}", '理科'))
    return out


# よく使う物理定数（NIST の名前 → 日本語の名前）
CONST_JA = {
    'speed of light in vacuum': '真空中の光速（光の速さ）',
    'Planck constant': 'プランク定数',
    'elementary charge': '電気素量',
    'Avogadro constant': 'アボガドロ定数',
    'Boltzmann constant': 'ボルツマン定数',
    'Newtonian constant of gravitation': '万有引力定数',
    'standard acceleration of gravity': '標準重力加速度',
    'molar gas constant': '気体定数',
    'Faraday constant': 'ファラデー定数',
    'electron mass': '電子の質量',
    'proton mass': '陽子の質量',
    'neutron mass': '中性子の質量',
    'vacuum electric permittivity': '真空の誘電率',
    'vacuum mag. permeability': '真空の透磁率',
    'Rydberg constant': 'リュードベリ定数',
    'Bohr radius': 'ボーア半径',
    'atomic mass constant': '原子質量定数（統一原子質量単位）',
    'fine-structure constant': '微細構造定数',
    'standard atmosphere': '標準大気圧',
    'Stefan-Boltzmann constant': 'シュテファン＝ボルツマン定数',
    'molar volume of ideal gas (273.15 K, 101.325 kPa)': '理想気体のモル体積（0℃・1気圧）',
    'Coulomb constant': 'クーロン定数',
    'electron volt': '電子ボルト',
    'Wien wavelength displacement law constant': 'ウィーンの変位則の定数',
    'Loschmidt constant (273.15 K, 101.325 kPa)': 'ロシュミット数（0℃・1気圧）',
}


def constants():
    out = []
    for line in open(CONSTANTS, encoding='utf-8'):
        m = re.match(r'^(\S.*?)\s{2,}(\S.*?)\s{2,}(\S.*?)(?:\s{2,}(\S.*))?$', line.rstrip('\n'))
        if not m:
            continue
        name, value, unc, unit = m.group(1), m.group(2), m.group(3), m.group(4) or ''
        ja = CONST_JA.get(name)
        if not ja:
            continue
        exact = '(exact)' in unc
        text = f"値 {value.replace('...', '').strip()} {unit.strip()}".strip()
        text += '（定義された値・誤差なし）' if exact else f'\n標準不確かさ {unc.strip()}'
        text += f'\n英語名 {name}'
        out.append(('物理定数（CODATA 2022）', ja, [ja.split('（')[0], name], text,
                    'NIST（米国国立標準技術研究所）', 'https://physics.nist.gov/cuu/Constants/', '理科'))
    return out


def main():
    ja = {}
    try:
        for line in open(JA_NAMES, encoding='utf-8'):
            p = line.rstrip('\n').split('\t')
            if len(p) == 2:
                ja.setdefault(p[0], p[1])
    except FileNotFoundError:
        pass
    rows = constitution() + elements(ja) + constants()
    with open(OUT, 'w', encoding='utf-8') as f:
        for doc, head, aliases, text, src, url, subj in rows:
            f.write('\t'.join([
                doc, head.replace('\t', ' '), '\x1f'.join(aliases),
                text.replace('\t', ' ').replace('\n', '\x1f'), src, url, subj,
            ]) + '\n')
    print('docs', len(rows))


main()
