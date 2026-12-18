"""日本語版ウィキペディアの CirrusSearch ダンプから、オフライン検索の候補を取り出す。

  python3 extract_wiki.py jawiki-YYYYMMDD-cirrussearch-content.json.gz candidates.jsonl.gz

記事ごとに、題名・別名（転送元）・読み・冒頭の文章・本文のはじめ・分野の予測・
出典のリンク・人気・被リンク数だけを残す（テンプレートなどは使わない）。どの記事を入れるかは make_pack.py で決める。
"""
import gzip
import json
import re
import sys

SRC, OUT = sys.argv[1], sys.argv[2]

# 読み（defaultsort）は、ひらがな・カタカナ・長音などだけのときに使う
KANA = re.compile(r'^[\u3041-\u309f\u30a0-\u30ff\u30fc\s・ー〜]+$')
# 管理用のカテゴリは使わない
NOISE = re.compile(r'記事|ページ|Wikipedia|ウィキデータ|スタブ|出典|テンプレート|曖昧さ回避|ISBN|ファイル|/\d{4}年|座標')


def lead(text, limit=420):
    """冒頭の文章（文の終わりで切る）"""
    text = re.sub(r'\s+', ' ', text or '').strip()
    if len(text) <= limit:
        return text
    cut = text.rfind('。', 0, limit)
    if cut < limit * 0.35:
        return text[:limit] + '…'
    return text[:cut + 1]


def convert(line):
    """1記事の行 → 残す形（JSON の文字。使わない記事は None）"""
    try:
        d = json.loads(line)
    except ValueError:
        return None
    if d.get('namespace') != 0:
        return None
    title = d.get('title') or ''
    text = d.get('opening_text') or ''
    if not title or not text:
        return None
    reds = [r['title'] for r in d.get('redirect') or [] if r.get('namespace') == 0]
    sort = d.get('defaultsort') or ''
    cats = [c for c in d.get('category') or [] if not NOISE.search(c)]
    topics = []
    for w in d.get('weighted_tags') or []:
        if w.startswith('classification.prediction.articletopic/'):
            name, _, score = w.split('/', 1)[1].partition('|')
            topics.append([name, int(score or 0)])
    rec = {
        'id': d.get('page_id'),
        'q': d.get('wikibase_item') or '',
        'k': topics,
        'x': re.sub(r'\s+', ' ', d.get('text') or '')[:1600],
        'e': [u for u in d.get('external_link') or [] if u.startswith('http')][:8],
        't': title,
        'r': reds[:12],
        'y': sort if sort and KANA.match(sort) else '',
        'l': lead(text),
        'p': d.get('popularity_score') or 0,
        'i': d.get('incoming_links') or 0,
        'c': cats[:5],
        'b': d.get('text_bytes') or 0,
        'h': (d.get('heading') or [])[:16],
    }
    return json.dumps(rec, ensure_ascii=False)


def batch(lines):
    return [r for r in map(convert, lines) if r]


def main():
    """記事の行を 2000 ずつまとめ、ほかの CPU で同時に読む"""
    from multiprocessing import Pool

    def chunks(f):
        buf = []
        for line in f:
            if line.startswith('{"index"'):
                continue
            buf.append(line)
            if len(buf) >= 2000:
                yield buf
                buf = []
        if buf:
            yield buf

    n = kept = 0
    with gzip.open(SRC, 'rt', encoding='utf-8') as f, gzip.open(OUT, 'wt', encoding='utf-8', compresslevel=4) as out, Pool(3) as pool:
        for recs in pool.imap(batch, chunks(f), chunksize=1):
            n += 2000
            for r in recs:
                out.write(r + '\n')
                kept += 1
            if n % 100000 == 0:
                print(n, kept, flush=True)
    print('done', kept, flush=True)


if __name__ == '__main__':
    main()
