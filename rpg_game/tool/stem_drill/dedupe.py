#!/usr/bin/env python3
"""ドリル（*_gd_*）から、ほかの問題と問題文・本文が同じものを取りのぞく（アプリ全体で重複を作らない）。"""
import json, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[2] / 'assets' / 'questions'
files = sorted(ROOT.glob('*/*.json'))
key = lambda q: (q.get('prompt', '').strip(), (q.get('sentence') or '').strip())
seen = set()
for f in files:
    if '_gd_' not in f.name:
        for q in json.loads(f.read_text(encoding='utf-8')).get('questions', []):
            seen.add(key(q))
drop = 0
for f in files:
    if '_gd_' not in f.name:
        continue
    d = json.loads(f.read_text(encoding='utf-8'))
    keep = []
    for q in d['questions']:
        k = key(q)
        if k in seen:
            drop += 1
            continue
        seen.add(k)
        keep.append(q)
    if len(keep) != len(d['questions']):
        d['questions'] = keep
        f.write_text(json.dumps(d, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
print('dropped', drop)
