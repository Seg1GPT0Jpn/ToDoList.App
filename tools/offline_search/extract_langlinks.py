"""ウィキペディアの言語間リンク（langlinks の SQL ダンプ）から、記事ごとの外国語の題名を取り出す。

  python3 extract_langlinks.py jawiki-latest-langlinks.sql.gz langlinks.tsv

出力：ページ番号 \t en \t fr \t it \t zh \t ko（ない言語は空）
"""
import gzip
import re
import sys

LANGS = ['en', 'fr', 'it', 'zh', 'ko']
ROW = re.compile(r"\((\d+),'([a-z\-]+)','((?:[^'\\]|\\.)*)'\)")


def unescape(s):
    return re.sub(r'\\(.)', r'\1', s)


def main():
    src, out = sys.argv[1], sys.argv[2]
    links = {}
    with gzip.open(src, 'rt', encoding='utf-8', errors='replace') as f:
        for line in f:
            if not line.startswith('('):
                continue
            for pid, lang, title in ROW.findall(line):
                if lang in LANGS and title:
                    links.setdefault(int(pid), {})[lang] = unescape(title)
    with open(out, 'w', encoding='utf-8') as o:
        for pid in sorted(links):
            d = links[pid]
            o.write('\t'.join([str(pid)] + [d.get(l, '').replace('\t', ' ') for l in LANGS]) + '\n')
    print('pages', len(links))


main()
