# オフライン検索のデータ

つづりクエストの「オフライン検索」（辞書・百科事典・翻訳）が使うデータです。
アプリは、ネットにつながる場所で一度だけここからダウンロードして端末に置き、そのあとはネットなしで探します。
配るときは jsDelivr（`cdn.jsdelivr.net/gh/…`）を使い、つながらなければ GitHub の raw から取ります。

- `v1/manifest.json`：ファイルの一覧・件数・出どころ
- 基本（`wiki-*` `wikt-*` `ejdict-*` `docs-*`）：はじめにダウンロードするもの
- すべての記事（`more-00` 〜 `more-63`）：あとから入れられる、のこりの記事の見出しと1文。
  リダイレクト（別名・「作品#登場人物」などの節へのリンク）と、登場人物の一覧・ポケモンの一覧から取り出した
  キャラクター（1人ずつ・1匹ずつの説明）もここに入っています（`tools/offline_search/extract_characters.py` → `add_aliases.py`）

ファイルは gzip した UTF-8 のテキスト（1行1項目）です。形は `rpg_game/lib/src/search/offline_search.dart` の説明を見てください。

## 出どころとライセンス

| データ | 出どころ | ライセンス |
| --- | --- | --- |
| 百科事典（`wiki-*` `more-*`） | ウィキペディア日本語版（2025年12月29日のダンプ）。記事の冒頭・別名・読み・分類・出典のリンク、言語間リンク（外国語の題名）、リダイレクト、登場人物の節の説明 | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/deed.ja)。著作者はウィキペディアの各記事の執筆者 |
| 辞書（`wikt-*`） | ウィクショナリー日本語版（2025年12月29日のダンプ） | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/deed.ja) |
| 英和辞典（`ejdict-*`） | [EJDict-hand](https://github.com/kujirahand/EJDict) | パブリックドメイン（CC0） |
| 一次資料（`docs-*`）日本国憲法 | [e-Gov 法令検索](https://laws.e-gov.go.jp/)（デジタル庁） | 法令は著作権の対象外（著作権法第13条） |
| 一次資料（`docs-*`）元素のデータ | [PubChem](https://pubchem.ncbi.nlm.nih.gov/)（米国国立衛生研究所） | パブリックドメイン |
| 一次資料（`docs-*`）物理定数 | [NIST CODATA 2022](https://physics.nist.gov/cuu/Constants/) | パブリックドメイン |

ウィキペディア・ウィクショナリーから作ったファイル（`wiki-*` `more-*` `wikt-*`）は、元の文章を短く切り、
数式を読める形にし、教科の印をつけたものです。これらのファイルも CC BY-SA 4.0 です。

## 作りなおし方

`tools/offline_search/` のスクリプトを順に使います（ダンプは約 12GB。作業はスクラッチの場所で）。

1. `extract_wiki.py`：ウィキペディアの CirrusSearch ダンプ → 記事の候補
2. `extract_langlinks.py`：言語間リンクの SQL ダンプ → 外国語の題名
3. `extract_wikt.py`：ウィクショナリーの CirrusSearch ダンプ → 辞書
4. `ja_names.py` と `make_docs.py`：一次資料（憲法・元素・物理定数）
5. `make_pack.py`：上のものから `v1/` を作る

データを作りなおしたら、`manifest.json` の `built` が変わり、アプリは「データを新しくする」で入れなおします。
