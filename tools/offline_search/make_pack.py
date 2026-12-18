"""オフライン検索のデータ（offline_search/v1）を作る。

  python3 make_pack.py candidates.jsonl.gz langlinks.tsv wikt.tsv ejdict_src_dir docs.tsv OUT_DIR [core件数]

- 百科事典（基本）：人気と被リンク数（勉強の教科の記事は少し上に）で選んだ記事。冒頭の文章・別名・読み・
  分類・教科・外国語の題名・出典のリンク（人気の高い順）
- すべての記事：のこりの記事の、見出し・読み・1文・教科・外国語の題名。見出しの形の1文字目で 64 に分ける
- 辞書：ウィクショナリー（extract_wikt.py の出力）
- 英和辞典：EJDict-hand（パブリックドメイン）
- 一次資料：日本国憲法・元素のデータ・物理定数（make_docs.py の出力）

ファイルは gzip（1つ 18MB まで。CDN が 20MB までしか配らないため）。manifest.json に一覧を書く。
"""
import datetime
import glob
import gzip
import json
import math
import os
import re
import sys

CAND, LANGLINKS, WIKT, EJDIR, DOCS, OUT = sys.argv[1:7]
CORE = int(sys.argv[7]) if len(sys.argv) > 7 else 50000
LANGS = ['en', 'fr', 'it', 'zh', 'ko']
BUCKETS = 64
MAX_FILE = 18 * 1024 * 1024

# ── くらべる形（アプリの SearchText.norm と同じ）
HALF = 'ヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン'
VOICED = 'カキクケコサシスセソタチツテトハヒフヘホウ'
DROP = {0x20, 0x30FB, 0x00B7, 0x2010, 0x2D, 0x5F, 0x2F}


def full_kana(s):
    out = []
    for ch in s:
        r = ord(ch)
        if 0xFF66 <= r <= 0xFF9D:
            out.append(HALF[r - 0xFF66])
        elif r in (0xFF9E, 0xFF9F) and out:
            p = out[-1]
            if r == 0xFF9E and p in VOICED:
                out[-1] = 'ヴ' if p == 'ウ' else chr(ord(p) + 1)
            elif r == 0xFF9F and p in 'ハヒフヘホ':
                out[-1] = chr(ord(p) + 2)
        else:
            out.append(ch)
    return ''.join(out)


def norm(s):
    b = []
    for ch in full_kana(s):
        c = ord(ch)
        if 0xFF01 <= c <= 0xFF5E:
            c -= 0xFEE0
        if c == 0x3000:
            c = 0x20
        if 0x30A1 <= c <= 0x30F6:
            c -= 0x60
        if 0x41 <= c <= 0x5A:
            c += 0x20
        if c in DROP:
            continue
        b.append(chr(c))
    return ''.join(b)


def bucket_of(key):
    """アプリの OfflineIndex.bucketOf と同じ（1文字目のコードポイント % 64）"""
    return ord(key[0]) % BUCKETS if key else 0


# ── 教科（ウィキペディアの分野の予測と、分類・題名のことばから。迷うものはつけない）
KW = {
    '社会': r'時代|幕府|戦争|の戦い|の乱|の変|政治|経済|法律|憲法|条約|天皇|将軍|藩|地理|歴史|国際|政党|選挙|裁判|'
            r'都道府県|市町村|国家|首都|大名|貿易|革命|王朝|帝国|宗教|世界遺産|地形|気候区|産業|農業|工業',
    '理科': r'化合物|元素|物理|化学|生物|植物|動物|細胞|遺伝|天文|地学|気象|鉱物|岩石|酸化物|化学反応|エネルギー|力学|'
            r'電磁気|光学|惑星|恒星|銀河|分子|原子|イオン|酵素|ホルモン|器官|生態|進化|地震|火山|プレート|天気',
    '数学': r'数学|幾何|代数|解析学|定理|関数|方程式|数論|確率|統計学|微分|積分|行列|ベクトル|集合|数列|図形',
    '情報': r'コンピュータ|プログラミング|ソフトウェア|インターネット|アルゴリズム|情報|データ|ネットワーク|暗号|'
            r'セキュリティ|プロトコル|オペレーティングシステム|プログラミング言語',
    '国語': r'日本語の文法|日本語の表記|国語学|品詞|敬語|古典文学|和歌|俳句|短歌|随筆|漢字|故事成語|四字熟語|ことわざ|'
            r'日本の小説|日本の文学|日本の文学作品|歌人|俳人|日本の小説家|日本の詩人|万葉集|古今和歌集|物語文学|近代文学|漢文',
    '英語': r'英文法|英単語|英語の文法|英語教育|英語の発音|英語の品詞|^英語$',
    '音楽': r'作曲家|音楽理論|楽器|交響曲|クラシック音楽|楽曲形式|音階|和声|オペラ|雅楽|民謡',
    '美術': r'画家|絵画|彫刻|美術|建築様式|浮世絵|版画|彫刻家',
    '保健体育': r'疾患|病気|感染症|医学|栄養|保健|陸上競技の種目|水泳の泳法|体操競技|球技|競技規則|オリンピック競技|応急処置',
}
MEDIA = re.compile(r'アニメ|漫画|ゲーム|映画|テレビ|ドラマ|声優|アイドル|バンド|タレント|歌手|ライトノベル|特撮|'
                   r'ユーチューバー|VTuber|俳優|女優|お笑い|番組|シングル|アルバム|楽曲$|の曲')


def subjects(rec):
    topics = {n: s for n, s in rec.get('k') or []}
    text = ' '.join(rec.get('c') or []) + ' ' + rec['t']

    def has(prefix, th=500):
        return any(n.startswith(prefix) and s >= th for n, s in topics.items())

    def kw(subj):
        return re.search(KW[subj], text) is not None

    media = has('Culture.Media', 400) or MEDIA.search(text) is not None
    bio = has('Culture.Biography', 400)
    sport_bio = bio and has('Culture.Sports', 400)
    out = []
    if kw('英語') or rec['t'] in ('英語', '英文法'):
        out.append('英語')
    elif not media and (kw('国語') or (has('Culture.Linguistics') and re.search('日本語|漢字|文法', text))):
        out.append('国語')
    if kw('数学') or (has('STEM.Mathematics', 600) and not media):
        out.append('数学')
    if not media and (kw('理科') or any(has(p, 600) for p in (
            'STEM.Physics', 'STEM.Chemistry', 'STEM.Biology', 'STEM.Earth_and_environment', 'STEM.Space'))):
        out.append('理科')
    if not media and not sport_bio and (kw('社会') or any(has(p, 600) for p in (
            'History_and_Society.History', 'History_and_Society.Politics_and_government',
            'History_and_Society.Business_and_economics', 'Geography.Geographical'))):
        out.append('社会')
    if not media and (kw('情報') and (has('STEM.Computing', 300) or has('STEM.Technology', 300) or
                                     re.search(r'コンピュータ|プログラミング|アルゴリズム|インターネット', text))):
        out.append('情報')
    if not media and (kw('音楽') or (has('Culture.Music', 700) and not re.search('ジャズ|ロック|ポップ|ヒップホップ', text))):
        out.append('音楽')
    if not media and kw('美術'):
        out.append('美術')
    if not media and not sport_bio and kw('保健体育') and not re.search(r'競技場|スタジアム|運動公園|球場|体育館|アリーナ', text):
        out.append('保健体育')
    return out[:3]


SUP = str.maketrans('0123456789+-=()n', '⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿ')
SUB = str.maketrans('0123456789+-=()', '₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎')
TEX = {r'\times': '×', r'\cdot': '·', r'\pm': '±', r'\leq': '≤', r'\le': '≤', r'\geq': '≥', r'\ge': '≥',
       r'\neq': '≠', r'\approx': '≈', r'\pi': 'π', r'\theta': 'θ', r'\alpha': 'α', r'\beta': 'β',
       r'\gamma': 'γ', r'\delta': 'δ', r'\Delta': 'Δ', r'\lambda': 'λ', r'\mu': 'μ', r'\sigma': 'σ',
       r'\omega': 'ω', r'\Omega': 'Ω', r'\infty': '∞', r'\rightarrow': '→', r'\to': '→',
       r'\longrightarrow': '→', r'\leftrightarrow': '↔', r'\sum': 'Σ', r'\int': '∫', r'\partial': '∂',
       r'\sin': 'sin', r'\cos': 'cos', r'\tan': 'tan', r'\log': 'log', r'\ln': 'ln', r'\lim': 'lim',
       r'\exp': 'exp', r'\max': 'max', r'\min': 'min', r'\equiv': '≡', r'\propto': '∝', r'\circ': '°'}


def _braced(t, i):
    """t[i] が '{' のとき、対応する '}' までの中身と、そのあとの位置"""
    depth = 0
    for j in range(i, len(t)):
        if t[j] == '{':
            depth += 1
        elif t[j] == '}':
            depth -= 1
            if depth == 0:
                return t[i + 1:j], j + 1
    return t[i + 1:], len(t)


def tex(t):
    """かんたんな数式（LaTeX）を、ふつうの文字の式にする（c^{2} → c²、\\ce{CO2} → CO₂）"""
    t = re.sub(r'(\\[A-Za-z]+)\s+(?=\{)', r'\1', t)
    out = ''
    i = 0
    while i < len(t):
        if t.startswith('\\ce{', i):
            inner, i = _braced(t, i + 3)
            out += re.sub(r'([A-Za-z\)])(\d+)', lambda m: m.group(1) + m.group(2).translate(SUB), tex(inner))
            continue
        if t.startswith('\\frac{', i):
            a, i = _braced(t, i + 5)
            b, i = _braced(t, i) if i < len(t) and t[i] == '{' else ('', i)
            out += f'({tex(a)})/({tex(b)})'
            continue
        if t.startswith('\\sqrt{', i):
            a, i = _braced(t, i + 5)
            out += f'√({tex(a)})'
            continue
        if t[i] in '^_' and i + 1 < len(t):
            if t[i + 1] == '{':
                inner, j = _braced(t, i + 1)
            else:
                inner, j = t[i + 1], i + 2
            inner = tex(inner)
            table = SUP if t[i] == '^' else SUB
            conv = inner.translate(table)
            out += conv if all(ch in '⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁼⁽⁾ⁿ₀₁₂₃₄₅₆₇₈₉₊₋₌₍₎' for ch in conv) else ('^' if t[i] == '^' else '_') + '(' + inner + ')'
            i = j
            continue
        m = re.match(r'\\[A-Za-z]+', t[i:])
        if m:
            out += TEX.get(m.group(0), '')
            i += len(m.group(0))
            continue
        if t[i] in '{}':
            i += 1
            continue
        out += t[i]
        i += 1
    return re.sub(r'\s+', ' ', out.replace('->', '→').replace('<=>', '⇄')).strip()


def fix_math(text):
    """本文の {\\displaystyle …} を、読める式にする"""
    out = ''
    i = 0
    key = '{\\displaystyle'
    while True:
        j = text.find(key, i)
        if j < 0:
            return out + text[i:]
        inner, k = _braced(text, j)
        out += text[i:j] + '（' + tex(inner[len('\\displaystyle'):]) + '）'
        i = k


def fix_start(title, text):
    """国などの記事のはじめにある表の文字（標語・国歌など）を取り、題名から始まる文にする"""
    plain = re.sub(r'\s*\(.*\)$', '', title)
    for pat in (plain + '（', '『' + plain + '』', plain + 'は', plain + '(', '「' + plain + '」'):
        k = text.find(pat, 1)
        if 0 < k < 500 and '。' not in text[:k]:
            return text[k:]
    return text


def clean(s):
    return (s or '').replace('\t', ' ').replace('\n', ' ').replace('\x1f', ' ').strip()


# 記事のはじめにある、ウィキペディアの案内の文（本文ではない）
NOTICE = re.compile(r'閲覧環境|表示されていない|表示できない文字|ウィキバーシティ|ウィキブックス|ウィキソース|ウィキクォート|'
                    r'コモンズ|この項目では|この記事では|この項目は|この記事は|記事名の制約|加筆|出典|ウィキペディアへようこそ|'
                    r'曖昧さ回避|転送されています|も参照してください')


def strip_notice(text):
    """はじめの方の案内の文を取る"""
    text = fix_math(text)
    parts = re.split(r'(?<=。)', text)
    while parts and len(parts) > 1 and NOTICE.search(parts[0][:80]):
        parts.pop(0)
    return ''.join(parts).strip()


def cut(text, limit):
    """[limit] 文字まで（文の終わりで切る）"""
    if len(text) <= limit:
        return text
    c = text.rfind('。', 0, limit)
    return text[:c + 1] if c >= limit * 0.4 else text[:limit] + '…'


def sentence(text, limit):
    """はじめの1文（[limit] 文字まで）"""
    text = strip_notice(clean(text))
    i = text.find('。')
    if 0 <= i < limit:
        return text[:i + 1]
    return text[:limit] + ('…' if len(text) > limit else '')


def longer(rec, limit):
    """勉強の教科の記事は、冒頭のあとの本文も少し（文の終わりで切る）"""
    lead = strip_notice(clean(rec['l']))
    if len(lead) >= limit:
        return cut(lead, limit)
    x = strip_notice(clean(rec.get('x') or ''))
    i = x.find(lead[:20]) if lead else -1
    if i >= 0 and len(x) - i > len(lead):
        more = cut(x[i:i + limit], limit)
        if len(more) > len(lead):
            return more
    return lead


def ref_rank(u):
    """公的な機関・大学・論文のリンクを先に（一次情報に近いもの）"""
    if re.search(r'\.go\.jp|\.lg\.jp|\.gov|e-gov|ndl\.go\.jp|jstage|doi\.org|ci\.nii|\.ac\.jp|\.edu|who\.int|un\.org', u):
        return 0
    return 1


def good_ref(u):
    return not re.search(r'web\.archive\.org|archive\.(is|today|ph)|wikipedia\.org|wikidata|google\.(com|co\.jp)/(search|books)|amazon\.|twitter\.com|x\.com|facebook\.com|youtube\.com|instagram', u)


def langs_of(links, pid):
    d = links.get(pid)
    if not d:
        return ''
    return '\x1f'.join(f'{l}={clean(v)}' for l, v in zip(LANGS, d) if v)


def write_parts(prefix, lines, kind, files, pack):
    """[lines] を、gzip で 18MB までのファイルに分けて書く"""
    part = []
    size = 0
    n = 0

    def flush():
        nonlocal part, size, n
        if not part:
            return
        name = f'{prefix}-{n:02d}.tsv.gz'
        data = gzip.compress('\n'.join(part).encode('utf-8'), 9)
        with open(os.path.join(OUT, name), 'wb') as f:
            f.write(data)
        files[pack].append({'name': name, 'kind': kind, 'bytes': len(data)})
        print(name, len(part), len(data), flush=True)
        part, size, n = [], 0, n + 1

    check = MAX_FILE * 1.6
    for ln in lines:
        part.append(ln)
        size += len(ln.encode('utf-8'))
        # 日本語の文は gzip でおよそ 0.4〜0.5 倍。大きくなってきたら、本当に縮めて大きさをたしかめる
        if size > check:
            if len(gzip.compress('\n'.join(part).encode('utf-8'), 6)) > MAX_FILE * 0.92:
                flush()
                check = MAX_FILE * 1.6
            else:
                check = size * 1.04
    flush()


def main():
    os.makedirs(OUT, exist_ok=True)
    print('langlinks…', flush=True)
    links = {}
    with open(LANGLINKS, encoding='utf-8') as f:
        for line in f:
            p = line.rstrip('\n').split('\t')
            links[int(p[0])] = p[1:6]

    print('candidates…', flush=True)
    recs = []
    with gzip.open(CAND, 'rt', encoding='utf-8') as f:
        for line in f:
            r = json.loads(line)
            if r['t'].startswith(('Wikipedia:', 'Portal:')) or r['t'] == 'メインページ':
                continue
            subj = subjects(r)
            pop = math.log10((r.get('p') or 0) + 1e-9)
            inc = math.log10((r.get('i') or 0) + 1)
            score = 2 * pop + inc + (0.8 if subj else 0)
            if '曖昧さ回避' in r['t'] or '一覧' in r['t']:
                score -= 1.5
            r['_s'] = score
            r['_subj'] = subj
            for k in ('k', 'b', 'h', 'q'):
                r.pop(k, None)
            recs.append(r)
    recs.sort(key=lambda r: -r['_s'])
    print('articles', len(recs), flush=True)

    files = {'basic': [], 'full': []}

    # 1. 百科事典（基本）
    core = recs[:CORE]
    lines = []
    for r in core:
        subj = r['_subj']
        lead = longer(r, 360) if subj else cut(strip_notice(clean(r['l'])), 140)
        lead = fix_start(r['t'], lead)
        refs = sorted((u for u in r.get('e') or [] if good_ref(u)), key=ref_rank)[:2]
        lines.append('\t'.join([
            clean(r['t']),
            '\x1f'.join(clean(a) for a in (r.get('r') or [])[:8]),
            clean(r.get('y') or ''),
            lead,
            '\x1f'.join(clean(c) for c in (r.get('c') or [])[:2]),
            '\x1f'.join(subj),
            langs_of(links, r.get('id')),
            '\x1f'.join(clean(u) for u in refs),
        ]))
    write_parts('wiki', lines, 'wiki', files, 'basic')

    # 2. 辞書（ウィクショナリー）
    # 意味は3つまで・1つ80文字まで（メモリを使いすぎないように）
    wikt = []
    with open(WIKT, encoding='utf-8') as f:
        for ln in f:
            p = ln.rstrip('\n').split('\t')
            if len(p) < 5 or not p[0]:
                continue
            # 英語の見出しは英和辞典（EJDict）にあるので入れない
            if p[1] == 'en':
                continue
            p[4] = '\x1f'.join(cut(d, 80) for d in p[4].split('\x1f')[:3])
            if len(p) > 5:
                p[5] = '\x1f'.join(p[5].split('\x1f')[:12])
            wikt.append('\t'.join(p))
    write_parts('wikt', wikt, 'wikt', files, 'basic')

    # 3. 英和辞典
    ej = []
    for p in sorted(glob.glob(os.path.join(EJDIR, 'src', '*.txt'))):
        with open(p, encoding='utf-8') as f:
            ej.extend(ln.rstrip('\n') for ln in f if '\t' in ln)
    write_parts('ejdict', ej, 'dict', files, 'basic')

    # 4. 一次資料
    with open(DOCS, encoding='utf-8') as f:
        docs = [ln.rstrip('\n') for ln in f if ln.strip()]
    write_parts('docs', docs, 'docs', files, 'basic')

    # 5. すべての記事（のこり）：見出しの形で並べて 64 に分ける
    core_titles = {norm(r['t']) for r in core}
    buckets = [[] for _ in range(BUCKETS)]
    more = 0
    for r in recs[CORE:]:
        key = norm(r['t'])
        if not key or key in core_titles:
            continue
        more += 1
        rec = '\t'.join([
            clean(r['t']), clean(r.get('y') or ''), sentence(fix_start(r['t'], clean(r['l'])), 60),
            '\x1f'.join(r['_subj']), langs_of(links, r.get('id')),
        ])
        buckets[bucket_of(key)].append(key + '\t' + rec)
        alias_keys = {norm(a) for a in (r.get('r') or [])[:3]}
        if r.get('y'):
            alias_keys.add(norm(r['y']))
        for k in alias_keys:
            if k and k != key and k not in core_titles:
                buckets[bucket_of(k)].append(k + '\t@' + clean(r['t']))
    for b, lines in enumerate(buckets):
        # アプリ（Dart）の文字のくらべ方（UTF-16）と同じ順にする
        lines.sort(key=lambda ln: ln.split('\t', 1)[0].encode('utf-16-be'))
        name = f'more-{b:02d}.tsv.gz'
        data = gzip.compress('\n'.join(lines).encode('utf-8'), 9)
        with open(os.path.join(OUT, name), 'wb') as f:
            f.write(data)
        files['full'].append({'name': name, 'kind': 'more', 'bytes': len(data), 'bucket': b})
        assert len(data) < 20 * 1024 * 1024, name
    print('more', more, flush=True)

    manifest = {
        'version': 1,
        'built': datetime.date.today().isoformat(),
        'basic': files['basic'],
        'full': files['full'],
        'counts': {'wiki': len(core), 'wikt': len(wikt), 'dict': len(ej), 'docs': len(docs), 'more': more},
        'sources': [
            'ウィキペディア日本語版（2025年12月29日のデータ）CC BY-SA 4.0 https://ja.wikipedia.org/',
            'ウィクショナリー日本語版（2025年12月29日のデータ）CC BY-SA 4.0 https://ja.wiktionary.org/',
            'EJDict-hand（パブリックドメイン） https://github.com/kujirahand/EJDict',
            '日本国憲法：e-Gov 法令検索（デジタル庁） https://laws.e-gov.go.jp/',
            '元素のデータ：PubChem（米国国立衛生研究所・パブリックドメイン） https://pubchem.ncbi.nlm.nih.gov/',
            '物理定数：NIST CODATA 2022（パブリックドメイン） https://physics.nist.gov/cuu/Constants/',
        ],
    }
    with open(os.path.join(OUT, 'manifest.json'), 'w', encoding='utf-8') as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
    print('basic MB', sum(x['bytes'] for x in files['basic']) / 1e6,
          'full MB', sum(x['bytes'] for x in files['full']) / 1e6, flush=True)


main()
