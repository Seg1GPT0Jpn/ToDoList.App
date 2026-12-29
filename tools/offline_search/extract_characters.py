#!/usr/bin/env python3
"""「◯◯の登場人物」「◯◯のキャラクター一覧」などの項目から、人物・ポケモンなどの名前を取り出す。

ウィキペディアの API で、その項目の本文（ウィキテキスト）だけを読む（まとめて50項目ずつ）。
  ;名前（よみ）
  :説明…
や、見出し（=== 名前 ===）の形で書かれた人物を「名前 \\t 読み \\t 『作品』の登場人物。説明の1文」にする。

使い方：python3 extract_characters.py <page.sql.gz> <out.tsv>
データは CC BY-SA 4.0（ウィキペディア日本語版）。
"""
import gzip
import json
import re
import sys
import time
import urllib.parse
import urllib.request

PAGE_RE = re.compile(rb"\((\d+),(-?\d+),'((?:[^'\\]|\\.)*)',(\d),")
LIST_RE = re.compile(r'(の登場人物一覧|の登場キャラクター一覧|のキャラクター一覧|の登場人物|の登場キャラクター|のキャラクター|ポケモン一覧|ポケモンの一覧)')
# リダイレクトの行き先の節がこれなら、その節の人物を読む（作品の記事の「登場人物」の節など）
SECTION_RE = re.compile(r'(登場人物|キャラクター|主要人物|主な人物|人物)')
RED_RE = re.compile(rb"\((\d+),(-?\d+),'((?:[^'\\]|\\.)*)','((?:[^'\\]|\\.)*)','((?:[^'\\]|\\.)*)'\)")
UA = 'TsuzuriOfflineSearchBuilder/1.0 (educational offline dictionary; https://github.com/)'


def unesc(b):
    return b.decode('utf-8', 'replace').replace("\\'", "'").replace('\\\\', '\\').replace('_', ' ')


def list_pages(page_sql):
    out = []
    with gzip.open(page_sql, 'rb') as f:
        for line in f:
            if not line.startswith((b'INSERT INTO', b'(')):
                continue
            for pid, ns, title, isred in PAGE_RE.findall(line):
                if ns == b'0' and isred == b'0':
                    t = unesc(title)
                    if LIST_RE.search(t):
                        out.append(t)
    return out


def fetch(titles):
    q = urllib.parse.urlencode({
        'action': 'query', 'prop': 'revisions', 'rvprop': 'content', 'rvslots': 'main',
        'format': 'json', 'formatversion': '2', 'titles': '|'.join(titles),
    })
    req = urllib.request.Request('https://ja.wikipedia.org/w/api.php?' + q, headers={'User-Agent': UA})
    for i in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                j = json.loads(r.read().decode('utf-8'))
            return [(p['title'], p['revisions'][0]['slots']['main']['content'])
                    for p in j['query']['pages'] if p.get('revisions')]
        except Exception as e:  # noqa: BLE001
            time.sleep(3 * (i + 1))
            err = e
    print('fail', err, file=sys.stderr)
    return []


def strip(s):
    s = re.sub(r'<ref[^>]*/>', '', s)
    s = re.sub(r'<ref[^>]*>.*?</ref>', '', s)
    s = re.sub(r'<!--.*?-->', '', s)
    s = re.sub(r'<[^>]+>', '', s)
    s = re.sub(r'\{\{(?:Visible anchor|vanc|anchors?)\|([^|}]*)[^}]*\}\}', r'\1', s, flags=re.I)
    s = re.sub(r'\{\{(?:声|CV|cv)\|[^}]*\}\}', '', s)
    s = re.sub(r'\{\{lang\|[^|]*\|([^}]*)\}\}', r'\1', s)
    s = re.sub(r'\{\{ruby\|([^|]*)\|[^}]*\}\}', r'\1', s, flags=re.I)
    for _ in range(3):
        s = re.sub(r'\{\{[^{}]*\}\}', '', s)
    s = re.sub(r'\[\[(?:[^|\]]*\|)?([^\]]*)\]\]', r'\1', s)
    s = re.sub(r"'{2,}", '', s)
    return s.strip()


NAME_BAD = re.compile(r'(声|演|一覧|その他|概要|脚注|出典|関連|外部リンク|参考|注釈|用語|登場人物|主要人物|作品|設定|あらすじ|^第|話$|編$|作目|シリーズ|シーズン|登場|期$|、|。|年|家族|一族|関係者|メンバー$|キャスト|スタッフ|[0-9０-９]{2,})')


def name_and_reading(head):
    """「藤原 千花（ふじわら ちか）」→（藤原千花, ふじわらちか）"""
    h = strip(head)
    m = re.match(r'^([^（(]+)[（(]([^）)]*)[）)]', h)
    reading = ''
    if m:
        name = m.group(1)
        r = m.group(2).split('、')[0].split(',')[0]
        if re.fullmatch(r'[ぁ-んァ-ヶー・\s]+', r.strip()):
            reading = r.replace(' ', '').replace('　', '').replace('・', '')
    else:
        name = h
    name = re.split(r'[:：/／]', name)[0].strip().replace('　', ' ')
    name = re.sub(r'\s+', ' ', name)
    return name, reading


def first_sentence(s):
    s = strip(s)
    s = re.sub(r'^[：:\s]+', '', s)
    if not s:
        return ''
    m = re.match(r'(.+?。)', s)
    s = m.group(1) if m else s
    return s[:70] + ('…' if len(s) > 70 else '')


def section(text, frag):
    """[frag] の見出しの節（その下の小見出しもふくむ）だけ"""
    lines = text.split('\n')
    start = level = None
    for i, ln in enumerate(lines):
        m = re.match(r'^(={2,5})\s*(.+?)\s*\1\s*$', ln)
        if not m:
            continue
        if start is None and frag in m.group(2):
            start, level = i + 1, len(m.group(1))
        elif start is not None and len(m.group(1)) <= level:
            return '\n'.join(lines[start:i])
    return '' if start is None else '\n'.join(lines[start:])


def parse(title, text, frag=None):
    work = re.sub(LIST_RE, '', title).strip() or title
    if frag:
        text = section(text, frag)
    out = []
    lines = text.split('\n')
    # 「;名前」の書き方があれば、見出しは「学校」「チーム」などのまとまりなので使わない
    poke = 'ポケモン' in title and '一覧' in title
    # ポケモンの一覧は1匹ずつ見出し（「;」は分類・タイプなどの項目）
    use_heads = poke or not any(ln.startswith(';') for ln in lines)
    for i, ln in enumerate(lines):
        head = None
        if ln.startswith(';') and not poke:
            head = ln[1:]
            if ':' in head and not head.startswith('{{'):
                head, _, rest = head.partition(':')
            else:
                rest = ''
            desc = rest
            j = i + 1
            # 「声 - …」「演 - …」の行は飛ばして、説明の行を使う
            while j < len(lines) and lines[j].startswith(':') and (
                    not desc.strip() or re.match(r'^\s*(声|演|CV|ＣＶ|モーションキャプチャー)', strip(desc))):
                cand = lines[j].lstrip(':')
                if not desc.strip() or not re.match(r'^\s*(声|演|CV)', strip(cand)):
                    desc = cand
                j += 1
        else:
            m = re.match(r'^(={2,5})\s*(.+?)\s*\1\s*$' if poke else r'^(={3,5})\s*(.+?)\s*\1\s*$', ln)
            if not m or not use_heads:
                continue
            head = m.group(2)
            desc = ''
            j = i + 1
            while j < len(lines) and not desc.strip():
                if lines[j].startswith('='):
                    break
                if not lines[j].startswith(('{', '}', '[[ファイル', '[[File', '[[画像', '*', '|')):
                    desc = lines[j].lstrip(':')
                j += 1
        if head is None:
            continue
        name, reading = name_and_reading(head)
        if not name or len(name) > 24 or len(name) < 2 or NAME_BAD.search(name):
            continue
        lead = first_sentence(desc)
        if poke:
            info = {}
            for k in range(i + 1, min(i + 40, len(lines))):
                if lines[k].startswith('='):
                    break
                fm = re.match(r'^\|\s*(No|分類|タイプ2?)\s*=\s*(.*?)\s*$', lines[k])
                if fm and fm.group(2):
                    info[fm.group(1)] = strip(fm.group(2)).replace('本文参照', '').strip('・ ')
            if not info:
                continue
            kind = '・'.join(x for x in (info.get('タイプ'), info.get('タイプ2')) if x)
            pre = 'ポケモンの1種'
            if info.get('No'):
                pre += f'（全国図鑑No.{info["No"]}）'
            pre += '。'
            if info.get('分類'):
                pre += f'{info["分類"]}。'
            if kind:
                pre += f'タイプは{kind}。'
            out.append((name, reading, f'{pre}{lead}'.rstrip()))
        else:
            out.append((name, reading, f'『{work}』の登場人物。{lead}'.rstrip()))
    return out


DUMP = 'https://dumps.wikimedia.org/jawiki/latest/jawiki-latest-pages-articles-multistream.xml.bz2'


def streams_for(index_bz2, titles):
    """多重ストリームの索引（オフセット:ID:題名）から、[titles] が入っているストリームの（始め, 終わり）"""
    import bz2
    want = set(titles)
    offsets = []
    need = set()
    last = None
    with bz2.open(index_bz2, 'rt', encoding='utf-8') as f:
        for ln in f:
            off, _, title = ln.rstrip('\n').split(':', 2)
            off = int(off)
            if off != last:
                offsets.append(off)
                last = off
            if title in want:
                need.add(off)
    ends = {offsets[i]: offsets[i + 1] for i in range(len(offsets) - 1)}
    return [(o, ends.get(o)) for o in sorted(need)]


def read_stream(rng):
    import bz2
    a, b = rng
    h = {'User-Agent': UA, 'Range': f'bytes={a}-{(b - 1) if b else ""}'}
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(DUMP, headers=h), timeout=120) as r:
                return bz2.decompress(r.read()).decode('utf-8', 'replace')
        except Exception:  # noqa: BLE001
            time.sleep(2 * (i + 1))
    return ''


def pages_in(xml):
    for m in re.finditer(r'<page>(.*?)</page>', xml, re.S):
        body = m.group(1)
        t = re.search(r'<title>(.*?)</title>', body)
        ns = re.search(r'<ns>(\d+)</ns>', body)
        tx = re.search(r'<text[^>]*>(.*?)</text>', body, re.S)
        if t and ns and ns.group(1) == '0' and tx:
            import html
            yield html.unescape(t.group(1)), html.unescape(tx.group(1))


def section_pages(red_sql):
    """リダイレクトの行き先が「作品#登場人物」のような節のもの → {作品: 節}"""
    out = {}
    with gzip.open(red_sql, 'rb') as f:
        for line in f:
            if not line.startswith((b'INSERT INTO', b'(')):
                continue
            for _, ns, t, iw, fr in RED_RE.findall(line):
                if ns != b'0' or iw or not fr:
                    continue
                frag = unesc(fr).strip()
                if SECTION_RE.search(frag):
                    out.setdefault(unesc(t), frag)
    return out


CHAR_HEAD = re.compile(r'^(={2,3})\s*(?:主な|主要)?(?:登場人物|登場キャラクター|キャラクター|登場ポケモン|登場する人物)\s*\1\s*$', re.M)


def work_streams(args):
    """ローカルのダンプの（始め, 終わり）のストリームを読み、人物を取り出す"""
    import bz2
    path, rngs = args
    out = []
    with open(path, 'rb') as f:
        for a, b in rngs:
            f.seek(a)
            data = f.read((b - a) if b else -1)
            try:
                xml = bz2.decompress(data).decode('utf-8', 'replace')
            except Exception:  # noqa: BLE001
                continue
            for title, text in pages_in(xml):
                if text.startswith('#'):
                    continue
                if LIST_RE.search(title):
                    out.extend(parse(title, text))
                    continue
                m = CHAR_HEAD.search(text)
                if m:
                    head = re.sub(r'^=+\s*|\s*=+$', '', m.group(0))
                    out.extend(parse(title, text, head))
    return out


def main():
    """使い方：extract_characters.py <multistream.xml.bz2> <index.txt.bz2> <out.tsv>"""
    import bz2
    from concurrent.futures import ProcessPoolExecutor
    dump, index_bz2, out_path = sys.argv[1:4]
    offs = []
    last = None
    with bz2.open(index_bz2, 'rt', encoding='utf-8') as f:
        for ln in f:
            o = int(ln.split(':', 1)[0])
            if o != last:
                offs.append(o)
                last = o
    rngs = [(offs[i], offs[i + 1] if i + 1 < len(offs) else None) for i in range(len(offs))]
    chunks = [(dump, rngs[i:i + 200]) for i in range(0, len(rngs), 200)]
    print('streams', len(rngs), 'chunks', len(chunks), flush=True)
    seen = set()
    n = 0
    with open(out_path, 'w', encoding='utf-8') as out, ProcessPoolExecutor(4) as ex:
        for k, res in enumerate(ex.map(work_streams, chunks)):
            for name, reading, lead in res:
                if name in seen:
                    continue
                seen.add(name)
                out.write(f'{name}\t{reading}\t{lead}\n')
                n += 1
            if k % 50 == 0:
                print(k, n, flush=True)
    print('characters', n, flush=True)


if __name__ == '__main__':
    main()
