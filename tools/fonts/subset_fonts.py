"""つづりクエストのフォントを軽くする（fonttools の pyftsubset を使う）。

- 本文（Noto Sans JP Regular）：字はそのまま。縦書きなど使わない組版の情報をはぶく
- 見出し（Noto Serif JP Bold）：アプリの中の文字（Dart のソースに書いてある字）と、
  かな・英数字・記号だけにしぼる。ない字は本文のフォントで描く（theme.dart の fontFamilyFallback）

使い方（リポジトリの一番上で）：
  python3 tools/fonts/subset_fonts.py <元の NotoSansJP-Regular.ttf> <元の NotoSerifJP-Bold.ttf>
元のフォントは git の履歴（このスクリプトを入れる前のコミット）にある。
"""
import glob
import subprocess
import sys

sans_src, serif_src = sys.argv[1], sys.argv[2]
out = 'rpg_game_app/assets/fonts/'

chars = set()
for f in glob.glob('rpg_game_app/lib/**/*.dart', recursive=True) + glob.glob(
    'rpg_game/lib/**/*.dart', recursive=True
):
    chars.update(c for c in open(f, encoding='utf-8').read() if ord(c) > 0x7F)
# 英数字・かな・全角の記号はすべて入れる
for lo, hi in [(0x20, 0x7F), (0xA0, 0x100), (0x2000, 0x2070), (0x3000, 0x3100), (0xFF00, 0xFFF0)]:
    chars.update(chr(c) for c in range(lo, hi))
text = out + 'serif_chars.tmp'
open(text, 'w', encoding='utf-8').write(''.join(sorted(chars)))

features = 'kern,liga,ccmp,locl,palt'
subprocess.run(['pyftsubset', sans_src, '--unicodes=*', f'--layout-features={features}',
                f'--output-file={out}NotoSansJP-Regular.ttf'], check=True)
subprocess.run(['pyftsubset', serif_src, f'--text-file={text}', f'--layout-features={features}',
                '--no-hinting', f'--output-file={out}NotoSerifJP-Bold.ttf'], check=True)
subprocess.run(['rm', '-f', text], check=True)
