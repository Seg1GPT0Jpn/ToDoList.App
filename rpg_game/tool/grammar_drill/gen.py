#!/usr/bin/env python3
"""英文法ドリル（同じ文法を、いろいろな形でくり返す問題）を作る。

1つの文（英文と和訳）から、次の6つの形の問題を作る：
  基礎の2択 / 4択 / 穴埋め（書く）/ 並べかえ / 英訳（日本語→正しい英文）/ 和訳（英文→正しい日本語）
文はすべて、語のリストと文法ごとの型から作る（手で書いたのと同じように、英文と和訳が対応する）。

使い方：python3 tool/grammar_drill/gen.py
  → assets/questions/english/english_gd_<文法>.json を書き、tool/curriculum/map.txt に足す
"""
import json
import pathlib
import random

ROOT = pathlib.Path(__file__).resolve().parents[2]
QDIR = ROOT / 'assets' / 'questions' / 'english'
MAP = ROOT / 'tool' / 'curriculum' / 'map.txt'

# ── 主語：英語, 日本語, be(現在), be(過去), have, 3人称単数か
SUBJ = [
    ('I', '私は', 'am', 'was', 'have', False),
    ('You', 'あなたは', 'are', 'were', 'have', False),
    ('He', '彼は', 'is', 'was', 'has', True),
    ('She', '彼女は', 'is', 'was', 'has', True),
    ('We', '私たちは', 'are', 'were', 'have', False),
    ('They', '彼らは', 'are', 'were', 'have', False),
    ('Ken', 'ケンは', 'is', 'was', 'has', True),
    ('Yuki', 'ユキは', 'is', 'was', 'has', True),
    ('My brother', '私の兄は', 'is', 'was', 'has', True),
    ('Tom and Ken', 'トムとケンは', 'are', 'were', 'have', False),
]

# ── 動詞句：原形, 3単現, 過去, 過去分詞, -ing, 目的語など ／ 日本語：辞書形, た形, て形, ない形の前
VERB = [
    ('play', 'plays', 'played', 'played', 'playing', 'tennis', 'テニスをする', 'テニスをした', 'テニスをして', 'テニスをし'),
    ('study', 'studies', 'studied', 'studied', 'studying', 'English', '英語を勉強する', '英語を勉強した', '英語を勉強して', '英語を勉強し'),
    ('watch', 'watches', 'watched', 'watched', 'watching', 'TV', 'テレビを見る', 'テレビを見た', 'テレビを見て', 'テレビを見'),
    ('read', 'reads', 'read', 'read', 'reading', 'a book', '本を読む', '本を読んだ', '本を読んで', '本を読ま'),
    ('write', 'writes', 'wrote', 'written', 'writing', 'a letter', '手紙を書く', '手紙を書いた', '手紙を書いて', '手紙を書か'),
    ('eat', 'eats', 'ate', 'eaten', 'eating', 'lunch', '昼ごはんを食べる', '昼ごはんを食べた', '昼ごはんを食べて', '昼ごはんを食べ'),
    ('drink', 'drinks', 'drank', 'drunk', 'drinking', 'milk', '牛乳を飲む', '牛乳を飲んだ', '牛乳を飲んで', '牛乳を飲ま'),
    ('clean', 'cleans', 'cleaned', 'cleaned', 'cleaning', 'the room', '部屋をそうじする', '部屋をそうじした', '部屋をそうじして', '部屋をそうじし'),
    ('cook', 'cooks', 'cooked', 'cooked', 'cooking', 'dinner', '夕食を作る', '夕食を作った', '夕食を作って', '夕食を作ら'),
    ('visit', 'visits', 'visited', 'visited', 'visiting', 'Kyoto', '京都を訪れる', '京都を訪れた', '京都を訪れて', '京都を訪れ'),
    ('speak', 'speaks', 'spoke', 'spoken', 'speaking', 'English', '英語を話す', '英語を話した', '英語を話して', '英語を話さ'),
    ('sing', 'sings', 'sang', 'sung', 'singing', 'a song', '歌を歌う', '歌を歌った', '歌を歌って', '歌を歌わ'),
    ('swim', 'swims', 'swam', 'swum', 'swimming', 'in the river', '川で泳ぐ', '川で泳いだ', '川で泳いで', '川で泳が'),
    ('run', 'runs', 'ran', 'run', 'running', 'in the park', '公園で走る', '公園で走った', '公園で走って', '公園で走ら'),
    ('make', 'makes', 'made', 'made', 'making', 'a cake', 'ケーキを作る', 'ケーキを作った', 'ケーキを作って', 'ケーキを作ら'),
    ('buy', 'buys', 'bought', 'bought', 'buying', 'a bag', 'かばんを買う', 'かばんを買った', 'かばんを買って', 'かばんを買わ'),
    ('take', 'takes', 'took', 'taken', 'taking', 'pictures', '写真をとる', '写真をとった', '写真をとって', '写真をとら'),
    ('use', 'uses', 'used', 'used', 'using', 'a computer', 'コンピューターを使う', 'コンピューターを使った', 'コンピューターを使って', 'コンピューターを使わ'),
    ('help', 'helps', 'helped', 'helped', 'helping', 'the teacher', '先生を手伝う', '先生を手伝った', '先生を手伝って', '先生を手伝わ'),
    ('listen', 'listens', 'listened', 'listened', 'listening', 'to music', '音楽を聞く', '音楽を聞いた', '音楽を聞いて', '音楽を聞か'),
    ('wash', 'washes', 'washed', 'washed', 'washing', 'the dishes', '皿を洗う', '皿を洗った', '皿を洗って', '皿を洗わ'),
    ('draw', 'draws', 'drew', 'drawn', 'drawing', 'a picture', '絵をかく', '絵をかいた', '絵をかいて', '絵をかか'),
    ('practice', 'practices', 'practiced', 'practiced', 'practicing', 'the piano', 'ピアノを練習する', 'ピアノを練習した', 'ピアノを練習して', 'ピアノを練習し'),
    ('go', 'goes', 'went', 'gone', 'going', 'to the library', '図書館に行く', '図書館に行った', '図書館に行って', '図書館に行か'),
    ('see', 'sees', 'saw', 'seen', 'seeing', 'a movie', '映画を見る', '映画を見た', '映画を見て', '映画を見'),
]


def mid(name):
    """文の途中の主語（He → he、My brother → my brother。名前はそのまま）"""
    return name[0].lower() + name[1:] if name in ('He', 'She', 'They', 'We', 'You', 'My brother') else name


class Item:
    """1つの文：before + (target) + after。wrongs は（　）に入れるとまちがいになる語句"""

    def __init__(self, before, target, after, ja, wrongs, expl, *, cue=False, hint='', ja_alts=None):
        self.before, self.target, self.after = before, target, after
        self.ja, self.wrongs, self.expl = ja, [w for w in wrongs if w != target], expl
        # 日本語を見ないと決められない（助動詞・接続詞・疑問詞など）
        self.cue = cue
        # 穴埋めで（　）の後ろに示すヒント（原形など）
        self.hint = hint
        self.ja_alts = ja_alts or []

    def sentence(self, word=None):
        w = self.target if word is None else word
        s = ' '.join(x for x in [self.before, w, self.after] if x).replace(' ,', ',').replace(' .', '.').replace(' ?', '?')
        return s[0].upper() + s[1:]

    def blank(self):
        s = ' '.join(x for x in [self.before, '(   )', self.after] if x).replace(' .', '.').replace(' ?', '?')
        return s[0].upper() + s[1:] if s[0] != '(' else s


def ja_s(s, text):
    return s[1] + text


def gen_present():
    out = []
    for s in SUBJ:
        for v in VERB:
            t = v[1] if s[5] else v[0]
            w = [v[0] if s[5] else v[1], v[4], v[2] if v[2] != t else v[3]]
            expl = (f'主語の {s[0]} は3人称単数なので、現在形の動詞に -s（-es）をつける。' if s[5]
                    else f'主語の {s[0]} は3人称単数ではないので、現在形は原形と同じ形。')
            out.append(Item(s[0], t, f'{v[5]} every day.', f'{s[1]}毎日{v[6]}。', w, expl, hint=v[0],
                            ja_alts=[f'{s[1]}昨日{v[7]}。', f'{s[1]}今{v[8]}いる。', f'{s[1]}明日{v[6]}だろう。']))
    return out


def gen_negq():
    out = []
    for s in SUBJ:
        if s[0] == 'I':
            continue
        for v in VERB:
            d = 'does' if s[5] else 'do'
            out.append(Item(f'{s[0]}', f"{d}n't", f'{v[0]} {v[5]} on Sundays.', f'{s[1]}日曜日には{v[9]}ない。',
                            ["isn't" if s[5] else "aren't", "don't" if s[5] else "doesn't", 'not'],
                            f'一般動詞の現在の否定は do / does + not + 原形。主語が{"3人称単数" if s[5] else "3人称単数ではない"}ので {d}n\'t。'))
            subj = mid(s[0])
            out.append(Item('', d.capitalize(), f'{subj} {v[0]} {v[5]}?',
                            f'{s[1][:-1]}は{v[6]}のですか。'.replace('はは', 'は'),
                            ['Is' if s[5] else 'Are', 'Do' if s[5] else 'Does', 'Be'],
                            f'一般動詞の現在の疑問文は Do / Does を文の初めに置く。主語が{"3人称単数なので Does" if s[5] else "3人称単数ではないので Do"}。'))
    return out


def gen_past():
    out = []
    for s in SUBJ:
        for v in VERB:
            w = [v[0], v[1] if v[1] != v[0] else v[4], v[4] if v[3] == v[2] else v[3]]
            out.append(Item(s[0], v[2], f'{v[5]} yesterday.', f'{s[1]}昨日{v[7]}。', w,
                            f'yesterday（昨日）があるので過去形。{v[0]} の過去形は {v[2]}。', hint=v[0],
                            ja_alts=[f'{s[1]}毎日{v[6]}。', f'{s[1]}昨日{v[8]}いた。', f'{s[1]}明日{v[6]}だろう。']))
            out.append(Item(f"{s[0]} didn't", v[0], f'{v[5]} last Sunday.', f'{s[1]}この前の日曜日に{v[9]}なかった。',
                            [v[2] if v[2] != v[0] else v[4], v[1], v[4]],
                            f"did not（didn't）のあとの動詞は原形。", hint=v[0]))
    return out


def gen_progressive():
    out = []
    for s in SUBJ:
        for v in VERB:
            out.append(Item(s[0], s[2], f'{v[4]} {v[5]} now.', f'{s[1]}今{v[8]}いる。',
                            [x for x in ['am', 'is', 'are', 'do', 'does'] if x != s[2]][:3],
                            f'現在進行形は be動詞（am / is / are）+ -ing。主語が {s[0]} なので {s[2]}。',
                            ja_alts=[f'{s[1]}毎日{v[6]}。', f'{s[1]}昨日{v[7]}。', f'{s[1]}その時{v[8]}いた。']))
            out.append(Item(f'{s[0]} {s[3]}', v[4], f'{v[5]} at that time.', f'{s[1]}その時{v[8]}いた。',
                            [v[0], v[1] if v[1] != v[0] else v[2], v[2] if v[2] != v[0] else v[3]],
                            '過去進行形は was / were + -ing。「〜していた」。', hint=v[0],
                            ja_alts=[f'{s[1]}その時{v[7]}。', f'{s[1]}今{v[8]}いる。', f'{s[1]}その時{v[6]}だろう。']))
    return out


def gen_future():
    out = []
    for s in SUBJ:
        for v in VERB:
            out.append(Item(f'{s[0]} will', v[0], f'{v[5]} tomorrow.', f'{s[1]}明日{v[6]}だろう。',
                            [v[1] if v[1] != v[0] else v[2], v[4], v[2] if v[2] != v[0] else v[3]],
                            'will のあとの動詞は原形。主語が何でも形は変わらない。', hint=v[0],
                            ja_alts=[f'{s[1]}昨日{v[7]}。', f'{s[1]}今{v[8]}いる。', f'{s[1]}明日{v[6]}ことができる。']))
            out.append(Item(s[0], s[2], f'going to {v[0]} {v[5]} next week.', f'{s[1]}来週{v[6]}つもりだ。',
                            [x for x in ['am', 'is', 'are', 'will'] if x != s[2]][:3],
                            f'be going to + 原形で「〜するつもりだ」。主語が {s[0]} なので {s[2]}。'))
    return out


def gen_perfect():
    out = []
    for s in SUBJ:
        for v in VERB:
            if v[0] == 'go':
                continue
            w = [v[0], v[2] if v[2] != v[3] else v[4], v[1]]
            out.append(Item(f'{s[0]} {s[4]} never', v[3], f'{v[5]}.', f'{s[1]}一度も{v[7]}ことがない。', w,
                            f'経験の現在完了は have / has + 過去分詞。{v[0]} の過去分詞は {v[3]}。', hint=v[0],
                            ja_alts=[f'{s[1]}一度も{v[6]}つもりはない。', f'{s[1]}まだ{v[8]}いない。', f'{s[1]}昨日{v[7]}。']))
            out.append(Item(s[0], s[4], f'already {v[3]} {v[5]}.', f'{s[1]}もう{v[7]}。',
                            [x for x in ['have', 'has', 'is', 'did', 'was'] if x != s[4]][:3],
                            f'完了の現在完了は have / has + 過去分詞。主語が {s[0]} なので {s[4]}。'))
    return out


def gen_modal():
    out = []
    mods = [('can', 'ことができる'), ('must', 'なければならない'), ('should', 'べきだ'), ('may', 'てもよい')]
    for s in SUBJ:
        for v in VERB:
            for m, ja in mods:
                if m == 'must':
                    j = f'{s[1]}{v[9]}なければならない。'
                elif m == 'may':
                    j = f'{s[1]}{v[8]}もよい。'
                elif m == 'should':
                    j = f'{s[1]}{v[6]}べきだ。'
                else:
                    j = f'{s[1]}{v[6]}ことができる。'
                out.append(Item(s[0], m, f'{v[0]} {v[5]}.', j, [x for x, _ in mods if x != m],
                                f'「{ja}」は {m}。助動詞のあとの動詞は原形。', cue=True))
            out.append(Item(f'{s[0]} can', v[0], f'{v[5]}.', f'{s[1]}{v[6]}ことができる。',
                            [v[1] if v[1] != v[0] else v[2], v[4], v[2] if v[2] != v[0] else 'to ' + v[0]],
                            '助動詞（can / must / will など）のあとの動詞は、いつも原形。', hint=v[0]))
    return out


PASSIVE = [
    ('This letter', 'was', 'written', 'write', 'by Ken', 'この手紙はケンによって書かれた'),
    ('This cake', 'was', 'made', 'make', 'by my mother', 'このケーキは母によって作られた'),
    ('English', 'is', 'spoken', 'speak', 'in many countries', '英語は多くの国で話されている'),
    ('This song', 'is', 'sung', 'sing', 'by many children', 'この歌は多くの子どもたちに歌われている'),
    ('The window', 'was', 'broken', 'break', 'by Tom', 'その窓はトムによって割られた'),
    ('This room', 'is', 'cleaned', 'clean', 'every day', 'この部屋は毎日そうじされる'),
    ('These pictures', 'were', 'taken', 'take', 'in Kyoto', 'これらの写真は京都でとられた'),
    ('The book', 'was', 'read', 'read', 'by many people', 'その本は多くの人に読まれた'),
    ('This computer', 'is', 'used', 'use', 'by my father', 'このコンピューターは父に使われている'),
    ('The dishes', 'were', 'washed', 'wash', 'by my sister', '皿は姉によって洗われた'),
    ('This picture', 'was', 'drawn', 'draw', 'by a famous artist', 'この絵は有名な画家によってかかれた'),
    ('Dinner', 'was', 'cooked', 'cook', 'by my grandmother', '夕食は祖母によって作られた'),
    ('This temple', 'was', 'built', 'build', 'about 500 years ago', 'この寺は約500年前に建てられた'),
    ('The door', 'was', 'opened', 'open', 'by the teacher', 'そのドアは先生によって開けられた'),
    ('Rice', 'is', 'grown', 'grow', 'in this area', '米はこの地域で育てられている'),
    ('The party', 'was', 'held', 'hold', 'last night', 'そのパーティーは昨夜開かれた'),
    ('The car', 'was', 'washed', 'wash', 'by my brother', 'その車は兄によって洗われた'),
    ('Many stars', 'are', 'seen', 'see', 'from this hill', 'この丘から多くの星が見られる'),
    ('This bridge', 'was', 'built', 'build', 'in 1990', 'この橋は1990年に建てられた'),
    ('The movie', 'was', 'seen', 'see', 'by millions of people', 'その映画は何百万人もの人に見られた'),
    ('The letters', 'were', 'sent', 'send', 'yesterday', 'その手紙は昨日送られた'),
    ('This game', 'is', 'loved', 'love', 'by young people', 'このゲームは若い人たちに愛されている'),
    ('The cat', 'was', 'found', 'find', 'in the park', 'そのネコは公園で見つけられた'),
    ('Japanese', 'is', 'taught', 'teach', 'at this school', '日本語はこの学校で教えられている'),
]


def gen_passive():
    out = []
    ing = {'write': 'writing', 'make': 'making', 'speak': 'speaking', 'sing': 'singing', 'break': 'breaking',
           'clean': 'cleaning', 'take': 'taking', 'read': 'reading', 'use': 'using', 'wash': 'washing',
           'draw': 'drawing', 'cook': 'cooking', 'build': 'building', 'open': 'opening', 'grow': 'growing',
           'hold': 'holding', 'see': 'seeing', 'send': 'sending', 'love': 'loving', 'find': 'finding', 'teach': 'teaching'}
    past = {'write': 'wrote', 'speak': 'spoke', 'sing': 'sang', 'break': 'broke', 'take': 'took', 'draw': 'drew',
            'grow': 'grew', 'see': 'saw'}
    for subj, be, pp, base, rest, ja in PASSIVE:
        w = [base, ing[base], past.get(base, base + 's')]
        out.append(Item(f'{subj} {be}', pp, f'{rest}.', ja + '。', w,
                        f'受動態は be動詞 + 過去分詞「〜される」。{base} の過去分詞は {pp}。', hint=base))
        bes = ['is', 'are', 'was', 'were']
        out.append(Item(subj, be, f'{pp} {rest}.', ja + '。', [x for x in bes if x != be][:3],
                        f'主語（{subj}）の数と時（{"現在" if be in ("is", "are") else "過去"}）に合わせた be動詞を使う。'))
    return out


ADJ = [
    ('tall', 'taller', 'tallest', '背が高い', [('Ken', 'Tom', 'ケン', 'トム'), ('My father', 'my brother', '父', '兄')]),
    ('old', 'older', 'oldest', '年上だ', [('Yuki', 'Emi', 'ユキ', 'エミ'), ('My sister', 'me', '姉', '私')]),
    ('young', 'younger', 'youngest', '若い', [('Tom', 'Ken', 'トム', 'ケン'), ('My mother', 'my father', '母', '父')]),
    ('long', 'longer', 'longest', '長い', [('This river', 'that river', 'この川', 'あの川'), ('This pencil', 'that one', 'この鉛筆', 'あの鉛筆')]),
    ('big', 'bigger', 'biggest', '大きい', [('This dog', 'that dog', 'この犬', 'あの犬'), ('Tokyo', 'Osaka', '東京', '大阪')]),
    ('small', 'smaller', 'smallest', '小さい', [('This box', 'that box', 'この箱', 'あの箱'), ('My room', 'your room', '私の部屋', 'あなたの部屋')]),
    ('fast', 'faster', 'fastest', '速い', [('Ken', 'Tom', 'ケン', 'トム'), ('This train', 'that bus', 'この電車', 'あのバス')]),
    ('hot', 'hotter', 'hottest', '暑い', [('Today', 'yesterday', '今日', '昨日'), ('August', 'July', '8月', '7月')]),
    ('easy', 'easier', 'easiest', 'やさしい', [('This question', 'that one', 'この問題', 'あの問題'), ('English', 'math', '英語', '数学')]),
    ('popular', 'more popular', 'most popular', '人気がある', [('Soccer', 'baseball', 'サッカー', '野球'), ('This song', 'that one', 'この歌', 'あの歌')]),
    ('interesting', 'more interesting', 'most interesting', 'おもしろい', [('This book', 'that one', 'この本', 'あの本'), ('History', 'science', '歴史', '理科')]),
    ('beautiful', 'more beautiful', 'most beautiful', '美しい', [('This flower', 'that one', 'この花', 'あの花'), ('Kyoto', 'Nara', '京都', '奈良')]),
    ('important', 'more important', 'most important', '大切だ', [('Health', 'money', '健康', 'お金'), ('Time', 'money', '時間', 'お金')]),
    ('difficult', 'more difficult', 'most difficult', '難しい', [('This test', 'the last one', 'このテスト', '前のテスト'), ('Math', 'English', '数学', '英語')]),
    ('famous', 'more famous', 'most famous', '有名だ', [('This singer', 'that one', 'この歌手', 'あの歌手'), ('Mt. Fuji', 'Mt. Takao', '富士山', '高尾山')]),
]


def gen_comparison():
    out = []
    for a, c, s, ja, pairs in ADJ:
        more = c.startswith('more')
        bad_c = 'more ' + a if not more else a + 'er'
        bad_s = 'most ' + a if not more else a + 'est'
        for x, y, xj, yj in pairs:
            be = 'are' if x in ('Tom and Ken',) else 'is'
            out.append(Item(f'{x} {be}', c, f'than {y}.', f'{xj}は{yj}より{ja}。', [a, s, bad_c],
                            f'than があるので比較級。{a} の比較級は {c}。', hint=a))
            out.append(Item(f'{x} {be} as', a, f'as {y}.', f'{xj}は{yj}と同じくらい{ja}。', [c, s, bad_c],
                            'as 〜 as の間は、形を変えない（原級）。', hint=a))
            ctx, cj = (('of the three', '3つ（3人）の中で') if x[0].islower() or x.startswith(('This', 'That')) else ('in our class', 'クラスの中で'))
            if x in ('Today', 'August', 'Health', 'Time', 'History', 'English', 'Math', 'Soccer', 'Tokyo', 'Kyoto', 'Mt. Fuji'):
                ctx, cj = ('of all', 'すべての中で')
            out.append(Item(f'{x} {be} the', s, f'{ctx}.', f'{xj}は{cj}いちばん{ja}。', [a, c, bad_s],
                            f'「いちばん〜」は the + 最上級。{a} の最上級は {s}。', hint=a))
    return out


def gen_infinitive():
    out = []
    mains = [('like', 'likes', 'のが好きだ'), ('need', 'needs', '必要がある'), ('decided', 'decided', 'ことに決めた'),
             ('plan', 'plans', '予定だ'), ('hope', 'hopes', 'ことを望んでいる')]
    for s in SUBJ:
        for v in VERB:
            m, m3, mj = random.Random(s[0] + v[0]).choice(mains)
            mv = m3 if s[5] else m
            out.append(Item(f'{s[0]} {mv}', f'to {v[0]}', f'{v[5]}.', f'{s[1]}{v[6]}{mj}。',
                            [v[0], v[4], f'to {v[2]}' if v[2] != v[0] else f'to {v[4]}'],
                            f'{m} のあとに動詞を続けるときは to + 原形（不定詞）。', hint=v[0]))
    return out


def gen_gerund():
    out = []
    mains = [('enjoy', 'enjoys', 'enjoyed', '楽しむ'), ('finish', 'finishes', 'finished', '終える'),
             ('stop', 'stops', 'stopped', 'やめる')]
    for s in SUBJ:
        for v in VERB:
            if v[0] == 'go':
                continue
            m = random.Random(v[0] + s[0]).choice(mains)
            out.append(Item(f'{s[0]} {m[2]}', v[4], f'{v[5]}.', f'{s[1]}{v[6]}のを{"楽しんだ" if m[0] == "enjoy" else "終えた" if m[0] == "finish" else "やめた"}。',
                            [f'to {v[0]}', v[0], v[2] if v[2] != v[0] else v[1]],
                            f'{m[0]} は目的語に動名詞（-ing）をとる。to 不定詞は使わない。', hint=v[0]))
            be = s[2]
            out.append(Item(f'{s[0]} {be} good at', v[4], f'{v[5]}.', f'{s[1]}{v[6]}のが得意だ。',
                            [f'to {v[0]}', v[0], v[2] if v[2] != v[0] else v[1]],
                            '前置詞（at / of / in など）のあとに動詞を置くときは動名詞（-ing）。', hint=v[0]))
    return out


PEOPLE = [('a friend', '友達'), ('an uncle', 'おじ'), ('a teacher', '先生'), ('a cousin', 'いとこ'), ('a classmate', 'クラスメート')]
THINGS = [('the book', 'a book', '本', 'read', 'read', '読んだ'), ('the bag', 'a bag', 'かばん', 'buy', 'bought', '買った'),
          ('the cake', 'a cake', 'ケーキ', 'make', 'made', '作った'), ('the picture', 'a picture', '絵', 'draw', 'drew', 'かいた'),
          ('the letter', 'a letter', '手紙', 'write', 'wrote', '書いた'), ('the song', 'a song', '歌', 'sing', 'sang', '歌った'),
          ('the movie', 'a movie', '映画', 'see', 'saw', '見た'), ('the computer', 'a computer', 'コンピューター', 'use', 'used', '使った')]


def gen_relative():
    out = []
    for p, pj in PEOPLE:
        for v in [x for x in VERB if x[0] in ('play', 'speak', 'sing', 'swim', 'cook', 'draw', 'make', 'run', 'write', 'practice')]:
            out.append(Item(f'I have {p}', 'who', f'{v[1]} {v[5]} well.', f'私には上手に{v[6]}{pj}がいる。',
                            ['which', 'what', 'whose'], '先行詞が人（' + p + '）で、あとに動詞が続く（主格）ので who。'))
    for th, a, tj, base, past, pj in THINGS:
        for s in SUBJ:
            if s[0] in ('I',):
                continue
            subj = mid(s[0])
            out.append(Item(f'This is {th}', 'which', f'{subj} {past} yesterday.', f'これは{s[1][:-1]}が昨日{pj}{tj}だ。',
                            ['who', 'what', 'where'], f'先行詞が物（{th}）なので which（that も使える）。{s[0]} {past} の目的語にあたる（目的格）。', cue=False))
    return out


def gen_conj():
    out = []
    pairs = [('when', '〜とき'), ('if', 'もし〜なら'), ('because', '〜なので'), ('but', 'しかし')]
    for s in SUBJ:
        for v in VERB:
            r = random.Random(s[0] + v[0])
            c, cj = r.choice(pairs)
            if c == 'when':
                out.append(Item(f'{s[0]} often {v[2]} {v[5]}', 'when', f'{mid(s[0])} {s[3]} young.',
                                f'{s[1]}若いとき、よく{v[7]}。', ['if', 'because', 'but'], '「〜とき」は when。', cue=True))
            elif c == 'if':
                sj = mid(s[0])
                out.append(Item(f'{s[0]} will {v[0]} {v[5]}', 'if', f'{sj} {s[4]} time tomorrow.',
                                f'{s[1][:-1]}は明日時間があれば、{v[6]}だろう。', ['when', 'because', 'but'],
                                '「もし〜なら」は if。if の中は未来のことでも現在形。', cue=True))
            elif c == 'because':
                sj = mid(s[0])
                out.append(Item(f"{s[0]} didn't {v[0]} {v[5]}", 'because', f'{sj} {s[3]} busy.',
                                f'{s[1][:-1]}はいそがしかったので、{v[9]}なかった。', ['when', 'if', 'but'],
                                '「〜なので（理由）」は because。', cue=True))
            else:
                sj = mid(s[0])
                out.append(Item(f'{s[0]} wanted to {v[0]} {v[5]},', 'but', f"{sj} couldn't.",
                                f'{s[1]}{v[6]}たかったが、できなかった。'.replace('るたかった', 'りたかった'), ['when', 'if', 'because'],
                                '「〜だが、しかし」は but。前と反対の内容をつなぐ。', cue=True))
    return out


TIMEP = [('on', 'Sunday', '日曜日に'), ('on', 'Monday', '月曜日に'), ('on', 'May 5', '5月5日に'), ('on', 'my birthday', '私の誕生日に'),
         ('in', 'April', '4月に'), ('in', 'summer', '夏に'), ('in', '2020', '2020年に'), ('in', 'the morning', '朝に'),
         ('at', 'seven', '7時に'), ('at', 'noon', '正午に'), ('at', 'night', '夜に'), ('at', '6:30', '6時30分に'),
         ('in', 'winter', '冬に'), ('on', 'Friday', '金曜日に'), ('in', 'December', '12月に'), ('at', 'ten', '10時に')]


def gen_prep():
    out = []
    for p, t, tj in TIMEP:
        for v in VERB[:20]:
            s = random.Random(t + v[0]).choice(SUBJ)
            out.append(Item(f'{s[0]} {v[2]} {v[5]}', p, f'{t}.', f'{s[1]}{tj}{v[7]}。', [x for x in ['in', 'on', 'at', 'for'] if x != p],
                            {'on': '曜日・日付・特定の日には on。', 'in': '月・季節・年・朝/午後には in。', 'at': '時刻・正午・夜（night）には at。'}[p]))
    return out


PLACES = [('a book', 'books', '本', 'on the desk', '机の上に'), ('a cat', 'cats', 'ネコ', 'under the table', 'テーブルの下に'),
          ('a park', 'parks', '公園', 'near my house', '私の家の近くに'), ('a picture', 'pictures', '絵', 'on the wall', '壁に'),
          ('an apple', 'apples', 'りんご', 'in the box', '箱の中に'), ('a bird', 'birds', '鳥', 'in the tree', '木に'),
          ('a student', 'students', '生徒', 'in the classroom', '教室に'), ('a car', 'cars', '車', 'in front of the station', '駅の前に'),
          ('a library', 'libraries', '図書館', 'in our town', '私たちの町に'), ('a pen', 'pens', 'ペン', 'in my bag', 'かばんの中に')]
NUMS = [('two', '2'), ('three', '3'), ('five', '5'), ('many', 'たくさんの'), ('some', 'いくつかの')]


def gen_there():
    out = []
    for one, many, j, place, pj in PLACES:
        out.append(Item('There', 'is', f'{one} {place}.', f'{pj}{j}が1つ（1人・1匹）ある（いる）。', ['are', 'be', 'am'],
                        'There is / are の後ろの名詞が単数なら is、複数なら are。'))
        out.append(Item('There', 'was', f'{one} {place} yesterday.', f'昨日、{pj}{j}があった（いた）。', ['were', 'is', 'are'],
                        '過去で単数なら There was。'))
        for n, nj in NUMS:
            out.append(Item('There', 'are', f'{n} {many} {place}.', f'{pj}{nj}{"つ" if nj.isdigit() else ""}の{j}がある（いる）。'.replace('たくさんのの', 'たくさんの').replace('いくつかのの', 'いくつかの'),
                            ['is', 'be', 'was'], 'There is / are の後ろの名詞が複数なら are。'))
    return out


WH = [('Where', 'どこで', 'where'), ('When', 'いつ', 'when'), ('What', '何を', 'what'), ('Why', 'なぜ', 'why')]


def gen_wh():
    out = []
    for s in SUBJ:
        if s[0] == 'I':
            continue
        for v in VERB:
            d = 'does' if s[5] else 'do'
            subj = mid(s[0])
            out.append(Item('', 'Where', f'{d} {subj} {v[0]} {v[5]}?', f'{s[1]}どこで{v[6]}のですか。',
                            ['When', 'What', 'Who'], '「どこで」は Where。疑問詞を文の初めに置き、do / does の疑問文を続ける。', cue=True))
            out.append(Item('', 'When', f'did {subj} {v[0]} {v[5]}?', f'{s[1]}いつ{v[7]}のですか。',
                            ['Where', 'What', 'How'], '「いつ」は When。過去のことなので did。', cue=True))
    return out


def gen_subjunctive():
    out = []
    for v in VERB:
        out.append(Item('If I', 'were', f'rich, I would {v[0]} {v[5]} every day.', f'もし私がお金持ちなら、毎日{v[6]}だろうに。',
                        ['am', 'was being', 'be'], '仮定法過去：現在の事実と違うことは if + 過去形。be動詞は主語にかかわらず were がふつう。'))
        out.append(Item(f'If I had time, I', 'would', f'{v[0]} {v[5]}.', f'もし時間があれば、{v[6]}のに。',
                        ['will', 'can', 'am'], '仮定法過去の文の後半は would（could / might）+ 原形。'))
        out.append(Item('I wish I', 'could', f'{v[0]} {v[5]}.', f'{v[6]}ことができればいいのに。',
                        ['can', 'will', 'am'], 'I wish + 仮定法過去で「〜ならいいのに」。can は could にする。'))
    return out


def gen_participle():
    out = []
    for s in [('The boy', 'その男の子'), ('The girl', 'その女の子'), ('The man', 'その男の人'), ('The woman', 'その女の人')]:
        for v in VERB:
            out.append(Item(s[0], v[4], f'{v[5]} over there is my friend.', f'あそこで{v[8]}いる{s[1][2:]}は私の友達だ。',
                            [v[0], v[2] if v[2] != v[0] else v[1], f'to {v[0]}'],
                            '「〜している…」は名詞のあとに -ing（現在分詞）を置いて説明する。', hint=v[0]))
    for th, a, tj, base, past, pj in THINGS:
        pp = {'read': 'read', 'buy': 'bought', 'make': 'made', 'draw': 'drawn', 'write': 'written', 'sing': 'sung', 'see': 'seen', 'use': 'used'}[base]
        jpp = {'read': '読まれた', 'buy': '買われた', 'make': '作られた', 'draw': 'かかれた', 'write': '書かれた', 'sing': '歌われた', 'see': '見られた', 'use': '使われた'}[base]
        for who, wj in [('by my father', '父によって'), ('by a famous person', '有名な人によって'), ('in Japan', '日本で'), ('last year', '去年')]:
            out.append(Item(f'This is {a}', pp, f'{who}.', f'これは{wj}{jpp}{tj}だ。',
                            [{'read': 'reading', 'buy': 'buying', 'make': 'making', 'draw': 'drawing', 'write': 'writing',
                              'sing': 'singing', 'see': 'seeing', 'use': 'using'}[base], base, f'to {base}'],
                            '「〜された…」は名詞のあとに過去分詞を置いて説明する。', hint=base))
    return out


def gen_indirect():
    out = []
    for s in SUBJ:
        if s[0] in ('I', 'You'):
            continue
        sj = mid(s[0])
        for v in VERB:
            vv = v[1] if s[5] else v[0]
            out.append(Item(f'Do you know where {sj}', vv, f'{v[5]}?', f'{s[1][:-1]}がどこで{v[6]}か知っていますか。',
                            [f'{"does" if s[5] else "do"} {v[0]}', v[4], v[2] if v[2] != vv else v[0]],
                            '間接疑問（文の中の疑問詞）では、疑問詞のあとは「主語 + 動詞」のふつうの語順。'))
    return out


TOPICS = [
    ('present', '現在形（三単現）', 'english.eng.grammar.tense.simple', gen_present),
    ('negq', '現在形の否定文・疑問文', 'english.eng.grammar.tense.simple', gen_negq),
    ('past', '過去形', 'english.eng.grammar.tense.simple', gen_past),
    ('prog', '進行形', 'english.eng.grammar.tense.progressive', gen_progressive),
    ('future', '未来（will / be going to）', 'english.eng.grammar.tense.simple', gen_future),
    ('perfect', '現在完了', 'english.eng.grammar.tense.perfect', gen_perfect),
    ('modal', '助動詞', 'english.eng.grammar.auxiliary.basic', gen_modal),
    ('passive', '受動態', 'english.eng.grammar.passive.basic', gen_passive),
    ('comp', '比較', 'english.eng.grammar.comparison.basic', gen_comparison),
    ('inf', '不定詞', 'english.eng.grammar.infinitive.usage', gen_infinitive),
    ('ger', '動名詞', 'english.eng.grammar.gerund.usage', gen_gerund),
    ('rel', '関係代名詞', 'english.eng.grammar.relative.pronoun', gen_relative),
    ('conj', '接続詞', 'english.eng.grammar.conj.subordinate', gen_conj),
    ('prep', '時の前置詞', 'english.eng.grammar.adjadv.preposition', gen_prep),
    ('there', 'There is / are', 'english.eng.grammar.sentence.pattern', gen_there),
    ('wh', '疑問詞', 'english.eng.grammar.construction.basic', gen_wh),
    ('subj', '仮定法過去', 'english.eng.grammar.subjunctive.past', gen_subjunctive),
    ('part', '分詞の後置修飾', 'english.eng.grammar.participle.modifier', gen_participle),
    ('indirect', '間接疑問', 'english.eng.grammar.conj.noun', gen_indirect),
]

# 1つの文法から出す文の数（6つの形 → 1文法あたり約 6 × これ）
PER_TOPIC = 50


def chunks(sentence):
    """並べかえの語句（3〜8個、同じものがないように）。a / the などは次の語とひとまとまりにする"""
    raw = sentence.rstrip('.?').split(' ')
    words = []
    for w in raw:
        if words and words[-1].lower() in ('a', 'an', 'the', 'my', 'your', 'his', 'her', 'our', 'their', 'this', 'that', 'these', 'those', 'to'):
            words[-1] += ' ' + w
        else:
            words.append(w)
    while len(words) > 8:
        i = min(range(len(words) - 1), key=lambda k: len(words[k]) + len(words[k + 1]))
        words[i:i + 2] = [words[i] + ' ' + words[i + 1]]
    guard = 0
    while len(set(words)) != len(words) and guard < 10:
        guard += 1
        for i in range(len(words) - 1):
            if words.count(words[i]) > 1:
                words[i:i + 2] = [words[i] + ' ' + words[i + 1]]
                break
    return words if 3 <= len(words) <= 10 and len(set(words)) == len(words) else None


def questions(key, unit, items):
    rnd = random.Random(key)
    out = []
    seen = set()

    def add(q):
        k = (q['prompt'], q.get('sentence', ''), json.dumps(q.get('choices') or q.get('order') or q.get('cloze'), ensure_ascii=False))
        if k in seen:
            return
        seen.add(k)
        q['id'] = f'english_gd_{key}_{len(out) + 1:03d}'
        q['unit'] = unit
        q['unitLocked'] = True
        q['category'] = 'usage'
        out.append(q)

    for n, it in enumerate(items):
        if len(it.wrongs) < 3 or len(set(it.wrongs + [it.target])) < 4:
            continue
        cue = f'（{it.ja}）' if it.cue else ''
        # 基礎の2択
        two = [it.target, it.wrongs[0]]
        rnd.shuffle(two)
        add({'prompt': f'(   ) に入るほうを選びなさい。{cue}', 'sentence': it.blank(), 'choices': two,
             'answerIndex': two.index(it.target), 'tags': ['choice2'], 'explanation': it.expl})
        # 4択
        four = [it.target] + it.wrongs[:3]
        rnd.shuffle(four)
        add({'prompt': f'(   ) に入る最も適切なものは？{cue}', 'sentence': it.blank(), 'choices': four,
             'answerIndex': four.index(it.target), 'explanation': it.expl})
        # 穴埋め（書く）
        text = it.blank().replace('(   )', '[1]')
        if it.hint:
            p = f'(   ) の語を正しい形にして書きなさい：（{it.hint}）'
        else:
            p = f'日本語に合うように、空らんに入る語を書きなさい：{it.ja}'
        add({'format': 'cloze', 'prompt': p, 'cloze': {'text': text, 'blanks': [[it.target, it.target.capitalize()]]},
             'explanation': f'答え：{it.target}。{it.expl}'})
        # 並べかえ
        c = chunks(it.sentence())
        if c:
            add({'format': 'order', 'prompt': f'日本語に合うように、語句を並べかえなさい：{it.ja}', 'order': {'items': c},
                 'explanation': f'{it.sentence()}　{it.expl}'})
        # 英訳
        wrong_sent = [it.sentence(w) for w in it.wrongs[:3]]
        if len(set(wrong_sent + [it.sentence()])) == 4:
            ch = [it.sentence()] + wrong_sent
            rnd.shuffle(ch)
            add({'prompt': '次の日本語を英語にしたものとして、正しいものは？', 'sentence': it.ja, 'choices': ch,
                 'answerIndex': ch.index(it.sentence()), 'explanation': it.expl})
        # 和訳
        if len(it.ja_alts) >= 3 and len(set(it.ja_alts[:3] + [it.ja])) == 4:
            ch = [it.ja] + it.ja_alts[:3]
            rnd.shuffle(ch)
            add({'prompt': '次の英文の意味として正しいものは？', 'sentence': it.sentence(), 'choices': ch,
                 'answerIndex': ch.index(it.ja), 'explanation': it.expl})
    return out


def main():
    existing = MAP.read_text(encoding='utf-8')
    lines = []
    total = 0
    for key, title, unit, fn in TOPICS:
        items = fn()
        random.Random(key).shuffle(items)
        qs = questions(key, unit, items[:PER_TOPIC])
        set_id = f'english_gd_{key}'
        data = {'setId': set_id, 'worldId': 'english', 'origin': 'original', 'version': 1, 'questions': qs}
        (QDIR / f'{set_id}.json').write_text(json.dumps(data, ensure_ascii=False, indent=1) + '\n', encoding='utf-8')
        total += len(qs)
        print(f'{set_id}: {title} {len(qs)}問')
        if f'\n{set_id} ' not in '\n' + existing:
            lines.append(f'{set_id} english {unit}')
    if lines:
        with MAP.open('a', encoding='utf-8') as f:
            f.write('\n'.join(lines) + '\n')
    print('合計', total)
    (pathlib.Path(__file__).parent / 'topics.json').write_text(
        json.dumps([[f'english_gd_{k}', t] for k, t, _, _ in TOPICS], ensure_ascii=False) + '\n', encoding='utf-8')


if __name__ == '__main__':
    main()
