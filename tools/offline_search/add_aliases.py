#!/usr/bin/env python3
"""すべての記事のデータ（more-*.tsv.gz）に、ウィキペディアのリダイレクト（別名）と、
登場人物一覧などの項目の中の人物（extract_characters.py の結果）を足す。

使い方：
  python3 add_aliases.py <page.sql.gz> <redirect.sql.gz> <characters.tsv> <offline_search/v1>

- リダイレクト：別名 → 記事（「記事#節」も）。記事がデータにあれば `見出し \\t @記事#節` の行、
  なければ、別名そのものを1項目にする（「◯◯の項目で説明されている言葉」）
- 人物：`見出し \\t 名前 \\t 読み \\t 1文 \\t \\t` の行（1文は「『作品』の登場人物。…」）
データは CC BY-SA 4.0（ウィキペディア日本語版）。
"""
import gzip
import json
import os
import re
import sys

# make_pack.py は読みこむと作りはじめるので、くらべる形の部分だけを使う
_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'make_pack.py'), encoding='utf-8').read()
exec(_src[_src.index('BUCKETS = '):_src.index('# ── 教科')])  # noqa: S102

PAGE_RE = re.compile(rb"\((\d+),(-?\d+),'((?:[^'\\]|\\.)*)',(\d),")
RED_RE = re.compile(rb"\((\d+),(-?\d+),'((?:[^'\\]|\\.)*)','((?:[^'\\]|\\.)*)','((?:[^'\\]|\\.)*)'\)")


def unesc(b):
    return b.decode('utf-8', 'replace').replace("\\'", "'").replace('\\"', '"').replace('\\\\', '\\').replace('_', ' ')


def rows(path, rx):
    with gzip.open(path, 'rb') as f:
        for line in f:
            if line.startswith((b'INSERT INTO', b'(')):
                yield from rx.findall(line)


def clean(s):
    return s.replace('\t', ' ').replace('\n', ' ').strip()


def main():
    page_sql, red_sql, chars_tsv, outdir = sys.argv[1:5]
    redirect_titles = {}
    for pid, ns, title, isred in rows(page_sql, PAGE_RE):
        if ns == b'0' and isred == b'1':
            redirect_titles[int(pid)] = unesc(title)
    print('redirect pages', len(redirect_titles), flush=True)

    manifest = json.load(open(os.path.join(outdir, 'manifest.json'), encoding='utf-8'))
    buckets = []
    have_keys = set()
    have_titles = set()
    for b in range(BUCKETS):
        with gzip.open(os.path.join(outdir, f'more-{b:02d}.tsv.gz'), 'rt', encoding='utf-8') as f:
            lines = f.read().split('\n')
        buckets.append(lines)
        for ln in lines:
            f = ln.split('\t')
            have_keys.add(f[0])
            if len(f) > 1 and not f[1].startswith('@'):
                have_titles.add(f[1])
    # 基本のデータ（よく使う記事）の題名
    for part in manifest['basic']:
        if part['kind'] != 'wiki':
            continue
        with gzip.open(os.path.join(outdir, part['name']), 'rt', encoding='utf-8') as f:
            for ln in f:
                t = ln.split('\t', 1)[0]
                have_titles.add(t)
                have_keys.add(norm(t))
    print('titles', len(have_titles), flush=True)

    chars = 0
    if os.path.exists(chars_tsv):
        with open(chars_tsv, encoding='utf-8') as f:
            for ln in f:
                p = ln.rstrip('\n').split('\t')
                if len(p) < 3:
                    continue
                name, reading, lead = p[0], p[1], p[2]
                key = norm(name)
                if not key or key in have_keys or len(key) < 2:
                    continue
                buckets[bucket_of(key)].append('\t'.join([key, clean(name), clean(reading), clean(lead), '', '']))
                have_keys.add(key)
                chars += 1
                rk = norm(reading)
                if rk and rk not in have_keys:
                    buckets[bucket_of(rk)].append(rk + '\t@' + clean(name))
                    have_keys.add(rk)
    print('characters added', chars, flush=True)

    added = 0
    for frm, ns, target, iw, frag in rows(red_sql, RED_RE):
        if ns != b'0' or iw:
            continue
        alias = redirect_titles.get(int(frm))
        if not alias:
            continue
        key = norm(alias)
        if not key or key in have_keys:
            continue
        t = unesc(target)
        fr = unesc(frag).strip()
        if t in have_titles:
            line = key + '\t@' + clean(t) + ('#' + clean(fr) if fr else '')
        else:
            where = f'「{t}」の「{fr}」' if fr else f'「{t}」'
            line = '\t'.join([key, clean(alias), '', f'ウィキペディアの{where}で説明されている言葉。', '', ''])
        buckets[bucket_of(key)].append(line)
        have_keys.add(key)
        added += 1
    print('redirects added', added, flush=True)

    total = 0
    files = []
    for b, lines in enumerate(buckets):
        lines = [ln for ln in lines if ln]
        lines.sort(key=lambda ln: ln.split('\t', 1)[0].encode('utf-16-be'))
        total += sum(1 for ln in lines if '\t@' not in ln)
        name = f'more-{b:02d}.tsv.gz'
        data = gzip.compress('\n'.join(lines).encode('utf-8'), 9)
        with open(os.path.join(outdir, name), 'wb') as f:
            f.write(data)
        files.append({'name': name, 'kind': 'more', 'bytes': len(data), 'bucket': b})
    manifest['full'] = files
    manifest['counts']['more'] = total
    manifest['counts']['aliases'] = added + chars
    manifest['built'] = sys.argv[5] if len(sys.argv) > 5 else manifest['built']
    with open(os.path.join(outdir, 'manifest.json'), 'w', encoding='utf-8') as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
    print('more entries', total, flush=True)


if __name__ == '__main__':
    main()
