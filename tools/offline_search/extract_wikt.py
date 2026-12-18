"""日本語版ウィクショナリーの CirrusSearch ダンプから、辞書の項目を取り出す。

  python3 extract_wikt.py jawiktionary-YYYYMMDD-cirrussearch-content.json.gz wikt.tsv

日本語・英語・フランス語・イタリア語・中国語・朝鮮語の見出しと、漢字の項目だけを使う。
出力（1行1項目）：見出し \t 言語 \t 読み \t 品詞 \t 意味(\x1f区切り) \t 訳語(言語:語 を \x1f区切り)
\t 漢字の書き方(\x1f区切り。かなの見出しのとき)
"""
import gzip
import json
import re
import sys

LANG_OF = {
    'ja': 'ja', 'jpn': 'ja', '日本語': 'ja',
    'en': 'en', '英語': 'en',
    'fr': 'fr', 'フランス語': 'fr',
    'it': 'it', 'イタリア語': 'it',
    'zh': 'zh', 'cmn': 'zh', '中国語': 'zh',
    'ko': 'ko', '朝鮮語': 'ko', '韓国語': 'ko',
    '漢字': 'kanji', 'Han': 'kanji',
}
TRANS_LANGS = {'en', 'fr', 'it', 'zh', 'cmn', 'ko'}

POS = {
    'noun': '名詞', 'verb': '動詞', 'adj': '形容詞', 'adjective': '形容詞', 'adv': '副詞',
    'adverb': '副詞', 'pron': '発音', 'pronoun': '代名詞', 'prep': '前置詞',
    'conj': '接続詞', 'interj': '間投詞', 'particle': '助詞', 'suffix': '接尾辞',
    'prefix': '接頭辞', 'propn': '固有名詞', 'proper noun': '固有名詞', 'num': '数詞',
    'adnominal': '連体詞', 'auxverb': '助動詞', 'phrase': '成句', 'idiom': '成句',
    'abbr': '略語', 'det': '限定詞', 'article': '冠詞', 'kanji': '漢字',
    'proverb': 'ことわざ', 'counter': '助数詞',
    'trans': '翻訳', 'etym': '語源', 'rel': '関連語', 'syn': '類義語', 'ant': '対義語',
    'drv': '派生語', 'alter': '異表記・別形', 'conjug': '活用', 'see': '参照',
}
NAME_LANG = {'英語': 'en', 'フランス語': 'fr', 'イタリア語': 'it', '中国語': 'zh', '朝鮮語': 'ko', '韓国語': 'ko'}
POS_JA = set(POS.values()) | {'形容動詞', '成句', '慣用句', '四字熟語', '意義', '略語', '感動詞'}
SKIP = {'発音', '語源', '翻訳', '関連語', '類義語', '対義語', '派生語', '参照', '脚注',
        '活用', '熟語', '異表記・別形', 'アナグラム', '同音異義語', '上位語', '下位語', '複合語',
        '同系語', '用法', '諸言語における用法', '字源', '表記', '出典',
        'コード等', '画数', '異体字', '漢字'}


def heading(h):
    """見出しの文字（{{noun}} → 名詞 など）"""
    h = h.strip()
    m = re.fullmatch(r'\{\{(?:L\|)?([^}|]+)(?:\|[^}]*)?\}\}', h)
    if m:
        k = m.group(1).strip()
        return POS.get(k, LANG_OF.get(k, k))
    return re.sub(r'\[\[|\]\]', '', h)


def clean(s):
    """ウィキの書き方を、ふつうの文にする"""
    s = re.sub(r"'''?", '', s)
    s = re.sub(r'<ref[^>]*/>|<ref.*?</ref>', '', s)
    s = re.sub(r'<[^>]+>', '', s)
    # ふりがな・おくりがな
    s = re.sub(r'\{\{ふりがな\|([^|}]+)\|([^|}]+)[^}]*\}\}', r'\1（\2）', s)
    s = re.sub(r'\{\{おくりがな2?\|([^|}]+)\|[^|}]*\|([^|}]*)[^}]*\}\}', r'\1\2', s)
    s = re.sub(r'\{\{おくりがな\|([^|}]+)\|([^|}]*)[^}]*\}\}', r'\1\2', s)
    # 分野の注記
    s = re.sub(r'\{\{(?:context|lb|label)\|([^}]*)\}\}', lambda m: '（' + '・'.join(
        p for p in m.group(1).split('|') if p and '=' not in p) + '）', s)
    # そのほかのテンプレートは、いちばん最後の値（なければ消す）
    for _ in range(3):
        s = re.sub(r'\{\{[^{}]*\}\}', lambda m: _tmpl(m.group(0)), s)
    s = re.sub(r'\[\[(?:[^\]|]*\|)?([^\]]*)\]\]', r'\1', s)
    s = re.sub(r'\[https?://\S+ ([^\]]*)\]', r'\1', s)
    s = re.sub(r'\s+', ' ', s).strip(' ・、')
    return s


def _tmpl(t):
    parts = [p for p in t[2:-2].split('|') if p and '=' not in p]
    if len(parts) >= 2 and parts[0] in ('m', 'l', 'term', 'w', 'lang'):
        return parts[-1]
    return ''


def main():
    src, out = sys.argv[1], sys.argv[2]
    n = kept = 0
    with gzip.open(src, 'rt', encoding='utf-8') as f, open(out, 'w', encoding='utf-8') as o:
        for line in f:
            if line.startswith('{"index"'):
                continue
            d = json.loads(line)
            if d.get('namespace') != 0:
                continue
            title = d.get('title') or ''
            text = d.get('source_text') or ''
            if not title or not text:
                continue
            n += 1
            sort = ''
            m = re.search(r'\{\{(?:kana-)?DEFAULTSORT[:|]([^}|]+)', text)
            if m:
                sort = m.group(1).strip()
            lang = None
            pos = ''
            entries = {}

            def entry():
                return entries.setdefault(lang, {'pos': [], 'defs': [], 'trans': [], 'read': '', 'forms': []})

            section = ''
            for raw in text.split('\n'):
                ln = raw.strip()
                hm = re.match(r'^(=+)\s*(.*?)\s*\1$', ln)
                if hm:
                    level, name = len(hm.group(1)), heading(hm.group(2))
                    if level == 2:
                        lang = LANG_OF.get(name)
                        section = ''
                    else:
                        section = name
                        if lang and name in POS_JA and name not in SKIP:
                            pos = name
                    continue
                if not lang:
                    continue
                e = entry()
                if section == '翻訳' or '{{t|' in ln or '{{t+|' in ln:
                    found = [(tl, tw) for tl, tw in re.findall(r'\{\{t\+?\|([a-z]+)\|([^|}]+)', ln)]
                    # 「*[[{{en}}]]: [[beautiful]]」「* 英語: [[study]]」の形
                    lm = re.match(r'^\*+\s*(?:\[\[)?\{\{([a-z]+)\}\}(?:\]\])?\s*(?:<!--.*?-->)?\s*:(.*)$', ln)
                    if not lm:
                        nm = re.match(r'^\*+\s*(英語|フランス語|イタリア語|中国語|朝鮮語|韓国語)\s*[:：](.*)$', ln)
                        if nm:
                            lm = nm
                    if lm and not found:
                        code = NAME_LANG.get(lm.group(1), lm.group(1))
                        for w in re.findall(r'\[\[([^\]|]+)(?:\|[^\]]*)?\]\]', lm.group(2))[:3]:
                            found.append((code, w))
                    for tl, tw in found:
                        if tl in TRANS_LANGS:
                            tl = 'zh' if tl == 'cmn' else tl
                            v = f'{tl}:{tw.strip()}'
                            if v not in e['trans'] and len(e['trans']) < 20:
                                e['trans'].append(v)
                    continue
                # かなの見出しにある漢字の書き方「【[[美]]しい】」
                if lang == 'ja' and '【' in ln and not e['forms']:
                    fm = re.search(r'【(.+?)】', ln)
                    if fm:
                        e['forms'] = [x for x in re.split(r'[、,，]', clean(fm.group(1))) if x][:4]
                if ln.startswith('#') and not ln.startswith(('#*', '#:', '##*', '##:')):
                    if section in SKIP and section not in ('意義',):
                        continue
                    t = clean(ln.lstrip('#'))
                    if len(t) >= 1 and len(e['defs']) < 8:
                        e['defs'].append(t[:160])
                        if pos and pos not in e['pos']:
                            e['pos'].append(pos)
                if lang == 'ja' and not e['read']:
                    m = re.search(r'\{\{ja-(?:pron|noun|verb|adj|adjective)[^|}]*\|([ぁ-んー]+)', ln)
                    if m:
                        e['read'] = m.group(1)
            for lg, e in entries.items():
                if not e['defs']:
                    continue
                read = e['read'] or (sort if lg == 'ja' and re.fullmatch(r'[ぁ-んー]+', sort) else '')
                o.write('\t'.join([
                    title.replace('\t', ' '), lg, read, '・'.join(e['pos']),
                    '\x1f'.join(x.replace('\t', ' ') for x in e['defs']),
                    '\x1f'.join(x.replace('\t', ' ') for x in e['trans']),
                    '\x1f'.join(e['forms']),
                ]) + '\n')
                kept += 1
            if n % 50000 == 0:
                print(n, kept, flush=True)
    print('done', n, kept, flush=True)


main()
