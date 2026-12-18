"""英語版ウィキペディアの題名 → 日本語版の題名（元素の日本語名などに使う）

  python3 ja_names.py candidates.jsonl.gz langlinks.tsv ja_names.tsv
"""
import gzip
import json
import sys

cand, links, out = sys.argv[1:4]
en = {}
with open(links, encoding='utf-8') as f:
    for line in f:
        p = line.rstrip('\n').split('\t')
        if len(p) > 1 and p[1]:
            en[int(p[0])] = p[1]
with gzip.open(cand, 'rt', encoding='utf-8') as f, open(out, 'w', encoding='utf-8') as o:
    for line in f:
        r = json.loads(line)
        e = en.get(r.get('id'))
        if e:
            o.write(f"{e}\t{r['t']}\n")
