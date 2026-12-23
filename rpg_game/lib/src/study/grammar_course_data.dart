// tool/grammar_course/build.py が作るファイル。手で直さない。

import 'grammar_course.dart';

/// 入試文法の単元（授業の順）
const grammarCourseUnits = <GrammarUnit>[
  GrammarUnit(
    key: 'tense',
    title: '時制',
    setId: 'english_gx_tense',
    questionCount: 50,
    summary:
        '時制は「いつのことか」と「どう見ているか（完了・継続・進行）」の2つで決まる。入試では、副詞節と名詞節の区別、現在完了と過去形の区別、大過去が最もよく問われる。',
    sections: [
      GrammarNoteSection(
        heading: '現在形・過去形・未来の表し方',
        points: [
          '現在形は「今の習慣・性質・真理」。今この瞬間の動作は進行形。',
          '確定した予定（時刻表など）は現在形・現在進行形でも未来を表せる。',
          'その場で決めた意志は will、前から決めていた予定や目の前の兆候は be going to。'
        ],
        examples: [
          ('The train leaves at 7:30.', '電車は7時30分に出る（時刻表の予定）'),
          ('Look at the clouds. It is going to rain.', 'あの雲を見て。雨が降りそうだ')
        ],
      ),
      GrammarNoteSection(
        heading: '時・条件の副詞節では未来でも現在形',
        points: [
          'when / if / until / as soon as / by the time などが「副詞節」を作るとき、未来のことも現在形（未来完了は現在完了）で書く。',
          '同じ when / if でも、know / wonder などの目的語になる「名詞節」なら will を使う。',
          '見分け方：その節をとっても文が成り立つ→副詞節。動詞の目的語になっている→名詞節。'
        ],
        examples: [
          ('Call me when you get home.', '家に着いたら電話して（副詞節）'),
          ('I don\'t know when he will come.', '彼がいつ来るのか知らない（名詞節）')
        ],
      ),
      GrammarNoteSection(
        heading: '現在完了と過去形',
        points: [
          '現在完了は「過去のことが今とつながっている」：完了・結果、経験、継続。',
          'yesterday / ago / last ～ / When ～? / just now など「過去の一点」を表す語とは使えない。',
          'have gone to（行ってしまった）と have been to（行ったことがある・行ってきた）の区別。',
          '状態動詞（know, have, belong, like など）の継続は現在完了、動作の継続は現在完了進行形。'
        ],
        examples: [
          ('I have lost my key.', '鍵をなくした（今もない）'),
          ('I lost my key yesterday.', '昨日鍵をなくした')
        ],
      ),
      GrammarNoteSection(
        heading: '過去完了・未来完了',
        points: [
          '過去完了：過去のある時点までの完了・経験・継続、または過去の時点より前の出来事（大過去）。',
          '未来完了：未来のある時点までに完了・継続していること（by the end of ～, by the time ～）。',
          'Hardly / Scarcely had S 過去分詞 when ～、No sooner had S 過去分詞 than ～「～するとすぐに」。'
        ],
        examples: [
          ('When I arrived, the train had left.', '着いたとき電車は出てしまっていた'),
          (
            'By next year I will have lived here for ten years.',
            '来年でここに10年住んだことになる'
          )
        ],
      ),
    ],
    mistakes: [
      '「If it will rain tomorrow」×→ If it rains tomorrow。',
      '「I have visited Kyoto last year」×→ I visited Kyoto last year。',
      '「I am knowing him」×→ I know him（状態動詞は進行形にしない）。',
      '「My grandfather has died for ten years」×→ has been dead for ten years。'
    ],
    examTips: [
      '共通テスト・私大：副詞節の中の時制、現在完了と過去の判別が空所補充で頻出。',
      '国公立二次（東大・京大など）：英作文で「～して以来」「～したときにはすでに」を正しい完了形で書けるかが問われる。',
      '長文：過去完了は「話の時点より前」の合図。出来事の順序を問う設問のヒントになる。'
    ],
  ),
  GrammarUnit(
    key: 'aux',
    title: '助動詞',
    setId: 'english_gx_aux',
    questionCount: 50,
    summary:
        '助動詞は「話し手の判断」を表す。義務・許可などの意味と、推量の確信度の強さを区別するのが本質。過去への推量（助動詞 + have + 過去分詞）は入試の最頻出。',
    sections: [
      GrammarNoteSection(
        heading: '推量の強さ',
        points: [
          'must（～にちがいない）＞ should / ought to（～のはず）＞ may / might / could（～かもしれない）。',
          '強い否定の推量は can\'t（～のはずがない）。must not は「禁止」で推量の否定には使わない。'
        ],
        examples: [
          ('He must be tired.', '彼は疲れているにちがいない'),
          ('It can\'t be true.', 'それが本当のはずがない')
        ],
      ),
      GrammarNoteSection(
        heading: '義務・不必要・禁止',
        points: [
          'must / have to「～しなければならない」。過去は had to、未来は will have to。',
          'don\'t have to / need not「～しなくてよい」。must not「～してはいけない」。',
          'Must I ～? に No で答えるなら No, you don\'t have to.'
        ],
        examples: [
          ('You mustn\'t park here.', 'ここに駐車してはいけない'),
          ('You don\'t have to come.', '来なくてもよい')
        ],
      ),
      GrammarNoteSection(
        heading: '助動詞 + have + 過去分詞（過去への判断）',
        points: [
          'must have done：～したにちがいない ／ can\'t have done：～したはずがない ／ may (might) have done：～したかもしれない。',
          'should (ought to) have done：～すべきだったのに（後悔・非難）、または ～しているはず（当然）。',
          'needn\'t have done：～する必要はなかったのに（実際はした）。didn\'t need to は「必要がなかった（しなかった）」。'
        ],
        examples: [
          ('You should have told me.', '言ってくれればよかったのに'),
          ('You needn\'t have hurried.', '急ぐ必要はなかったのに')
        ],
      ),
      GrammarNoteSection(
        heading: '助動詞の慣用表現',
        points: [
          'had better + 原形（否定は had better not）／ would rather A than B ／ may well ～ ／ may (might) as well ～。',
          'used to ～（以前は～だった・よく～した）と be used to ～ing（～に慣れている）は別物。',
          'cannot help ～ing ＝ cannot but + 原形 ＝「～せずにはいられない」。cannot ～ too ...「いくら…しても～しすぎない」。',
          '感情・判断の that 節の should（It is natural that he should ～）、提案・要求の that 節の原形。'
        ],
        examples: [
          ('You had better not go.', '行かないほうがいい'),
          ('I am used to getting up early.', '早起きに慣れている')
        ],
      ),
    ],
    mistakes: [
      '「He mustn\'t be at home」で「家にいないにちがいない」は×→ He can\'t be at home（はずがない）。',
      '「You had better to go」×→ had better go。',
      '「I am used to get up early」×→ am used to getting up early。',
      '過去に1回できたことに could は不自然→ was able to / managed to。'
    ],
    examTips: [
      '共通テスト：会話文の中で「～したはずがない」「～すべきだったのに」の意味を選ばせる問題が多い。',
      '二次（京大・一橋など）の和訳：should have done、may well、might as well のニュアンスを正確に訳せるかで差がつく。',
      '英作文：「～しておけばよかった」は should have + 過去分詞で書く。'
    ],
  ),
  GrammarUnit(
    key: 'subj',
    title: '仮定法',
    setId: 'english_gx_subj',
    questionCount: 68,
    summary:
        '仮定法は「事実とちがうこと」を、時制を1つ過去にずらして表す。ずらすことで「現実から離れている」ことを示すのが本質。入試では if の省略（倒置）、if 節の代用、混合仮定法、that 節の原形が頻出。',
    sections: [
      GrammarNoteSection(
        heading: '基本の2つの形',
        points: [
          '仮定法過去（今の事実に反する）：If S 過去形（be は were）, S would / could / might + 原形。',
          '仮定法過去完了（過去の事実に反する）：If S had 過去分詞, S would / could / might have 過去分詞。',
          '混合型：If S had 過去分詞（過去）, S would + 原形 ... now（現在）。時を表す語（now / then / yesterday）が手がかり。'
        ],
        examples: [
          ('If I were you, I would accept it.', '私があなたなら受けるだろう'),
          ('If I had studied, I would have passed.', '勉強していたら合格しただろう')
        ],
      ),
      GrammarNoteSection(
        heading: '未来についての仮定',
        points: [
          'If S should ～「万一～なら」：主節は命令文や will も可。',
          'If S were to ～「仮に～するとしたら」：実現の可能性がほとんどない想定。',
          '実際にありうる未来の条件は直説法（If it rains tomorrow, ... will ～）。'
        ],
        examples: [('If you should need help, call me.', '万一助けが必要なら電話して')],
      ),
      GrammarNoteSection(
        heading: 'if を使わない仮定法',
        points: [
          'if の省略による倒置：Were I ～ / Had S 過去分詞 / Should S ～。',
          'Without ～ ＝ But for ～ ＝ If it were not for ～ ＝ If it had not been for ～（時制は主節で判断）。',
          'With ～ / otherwise / 不定詞 / 主語（A true friend would ～）が条件を表すこともある。'
        ],
        examples: [
          ('Had I known, I would have told you.', '知っていたら言っただろうに'),
          ('But for your help, I would have failed.', 'あなたの助けがなかったら失敗しただろう')
        ],
      ),
      GrammarNoteSection(
        heading: '願望・様態・時期を表す仮定法',
        points: [
          'I wish / If only + 仮定法過去（今）・過去完了（過去）。未来への願望・いらだちは I wish ～ would。',
          'as if / as though + 仮定法過去（主節と同時）・過去完了（主節より前）。',
          'It is (high / about) time + 過去形「もう～すべき時だ」。',
          'I would rather + S + 過去形「S に～してほしい」。'
        ],
        examples: [
          ('I wish I had more time.', 'もっと時間があればいいのに'),
          ('He talks as if he knew everything.', '何でも知っているかのように話す')
        ],
      ),
      GrammarNoteSection(
        heading: 'that 節の原形（仮定法現在）',
        points: [
          'suggest / demand / insist / recommend / request / propose + that S（should）原形。',
          'It is necessary / essential / important + that S（should）原形。',
          'insist / suggest が「事実を主張する・ほのめかす」意味なら直説法になる点に注意。'
        ],
        examples: [('He suggested that we leave early.', '早く出発しようと彼は提案した')],
      ),
    ],
    mistakes: [
      '「If I would have time」×→ If I had time（if 節に would は使わない）。',
      '「I wish I can swim」×→ I wish I could swim。',
      '「Had it not for ～」（現在の仮定）×→ Were it not for ～。',
      '「It\'s time we go」×→ It\'s time we went。'
    ],
    examTips: [
      '共通テスト・私大：倒置（Had / Were / Should で始まる文）、Without ＝ But for の書きかえ、混合仮定法の空所補充。',
      '東大・京大の英作文：「もし～していたら、今ごろ…だろう」（混合仮定法）を書かせる問題がよく出る。',
      '和訳：as if、otherwise、主語にふくまれる仮定（A wise man would not ～）を見抜いて訳す。'
    ],
  ),
  GrammarUnit(
    key: 'voice',
    title: '受動態',
    setId: 'english_gx_voice',
    questionCount: 64,
    summary:
        '受動態は「何が主語になっているか」を見抜く文法。能動態の目的語が主語になり、動詞は be + 過去分詞。時制・助動詞・進行形・完了形と組み合わせたときの形、群動詞の前置詞の残し方、by 以外の前置詞が入試の中心。',
    sections: [
      GrammarNoteSection(
        heading: '受動態の基本形と時制',
        points: [
          '基本は be + 過去分詞。時制は be 動詞が表す（is / was / will be）。',
          '進行形の受動は be being + 過去分詞、完了形の受動は have been + 過去分詞。',
          '助動詞の受動は 助動詞 + be + 過去分詞（must be done / should have been done）。',
          '自動詞（happen / occur / appear / belong / consist）は受動態にならない。'
        ],
        examples: [
          ('The bridge is being repaired now.', '橋は今修理中だ'),
          ('The work must be finished by noon.', 'その仕事は正午までに終えなければならない')
        ],
      ),
      GrammarNoteSection(
        heading: '第4文型・第5文型の受動態',
        points: [
          'SVOO は2通り：I was given a book. ／ A book was given (to) me.',
          'buy / make / cook などは物を主語にするのが普通（A cake was made for me）。',
          'SVOC は O を主語にし、C をそのまま残す：He was elected captain.',
          '知覚・使役の原形不定詞は受動で to 不定詞になる：He was seen to enter. ／ I was made to wait.',
          'let の受動は be allowed to で言い換える。'
        ],
        examples: [('He was made to wait for an hour.', '彼は1時間待たされた')],
      ),
      GrammarNoteSection(
        heading: '群動詞の受動態',
        points: [
          '動詞 + 前置詞・副詞はひとかたまりで受動にし、前置詞・副詞を残す。',
          'laugh at → be laughed at、look after → be looked after、put off → be put off。',
          'speak to → be spoken to、take care of → be taken care of、run over → be run over。'
        ],
        examples: [
          ('The child was taken care of by his aunt.', 'その子はおばに世話をされた')
        ],
      ),
      GrammarNoteSection(
        heading: 'by 以外の前置詞をとる受動態',
        points: [
          'be known to（～に知られている）／ be known for（～で有名）／ be known as（～として知られる）／ be known by（～で判断される）。',
          'be covered with、be filled with、be satisfied with、be pleased with、be surprised at、be interested in。',
          'be made of（材料・形が残る）／ be made from（原料・形が変わる）／ be made into（～に作り変えられる）。',
          'be caught in（にわか雨などにあう）、be involved in、be killed in（事故・戦争で死ぬ）。'
        ],
        examples: [('Wine is made from grapes.', 'ワインはぶどうから作られる')],
      ),
      GrammarNoteSection(
        heading: 'It is said that / be said to',
        points: [
          'They say that S V → It is said that S V → S is said to V。',
          '主節より前のことは完了不定詞：He is said to have been rich.（金持ちだったと言われている）',
          '同型：be believed / thought / reported / supposed / expected to。'
        ],
        examples: [
          ('She is said to have lived in Paris.', '彼女はパリに住んでいたと言われている')
        ],
      ),
      GrammarNoteSection(
        heading: '受動の意味を持つ能動態・感情の受動',
        points: [
          'This book sells well.／ This pen writes smoothly.／ The door won\'t open. は能動形で受動の意味（能動受動態）。',
          '感情動詞は「人が～させられる」ので人主語では受動：I was surprised / excited / disappointed。',
          'need / want + -ing は受動の意味：The car needs washing.（＝ needs to be washed）'
        ],
        examples: [('Your shirt needs ironing.', 'シャツにアイロンをかける必要がある')],
      ),
    ],
    mistakes: [
      '「The accident was happened」×→ The accident happened（自動詞）。',
      '「He was laughed by everyone」×→ was laughed at by everyone。',
      '「I was made clean the room」×→ was made to clean the room。',
      '「The singer is known by young people」×→ is known to young people。',
      '「He is said to be rich ten years ago」×→ is said to have been rich ten years ago。'
    ],
    examTips: [
      '共通テスト・私大：群動詞の前置詞の残し忘れ、by 以外の前置詞、知覚・使役の受動で to が出てくるか。',
      '国公立の英作文：「～と言われている」を It is said that と be said to の両方で書けるか。時制のずれは完了不定詞。',
      '長文読解：主語が「される側」か「する側」かを見抜き、過去分詞の後置修飾と受動態の動詞を見分ける。'
    ],
  ),
  GrammarUnit(
    key: 'inf',
    title: '不定詞',
    setId: 'english_gx_inf',
    questionCount: 68,
    summary:
        '不定詞（to + 原形）は「これから向かう・まだ実現していない」方向を表すのが基本。名詞・形容詞・副詞の3用法と、意味上の主語、完了不定詞、使役・知覚動詞の原形不定詞が入試の中心。',
    sections: [
      GrammarNoteSection(
        heading: '3つの用法',
        points: [
          '名詞的用法：主語・目的語・補語「～すること」。主語が長いときは形式主語 it を使う。',
          '形容詞的用法：名詞を後ろから修飾。「名詞 + to ～ + 前置詞」の前置詞を落とさない（a house to live in）。',
          '副詞的用法：目的・感情の原因・判断の根拠・結果（grew up to be / only to ～ / to find）。'
        ],
        examples: [
          ('I have no friends to play with.', 'いっしょに遊ぶ友だちがいない'),
          ('He grew up to be a doctor.', '成長して医者になった')
        ],
      ),
      GrammarNoteSection(
        heading: '意味上の主語・形式主語',
        points: [
          'It is ～ for 人 to ...：一般の形容詞（easy, necessary, important など）。',
          'It is ～ of 人 to ...：人の性質を表す形容詞（kind, careless, wise, foolish など）。',
          'tough 構文：This book is easy to read.（it を残さない）。主語が不定詞の目的語になる。'
        ],
        examples: [
          (
            'It was careless of you to leave the door open.',
            'ドアを開けっぱなしにするとは不注意だった'
          )
        ],
      ),
      GrammarNoteSection(
        heading: '完了不定詞・受動の不定詞',
        points: [
          'to have + 過去分詞：述語動詞より前の時を表す（seem / be said / be believed など）。',
          'to be + 過去分詞：受動の意味。be to + 受動「～されることになっている」。',
          'would like to have 過去分詞：実現しなかった願望。'
        ],
        examples: [
          ('He seems to have been ill.', '彼は病気だったようだ'),
          ('He is said to have been rich.', '彼は金持ちだったと言われている')
        ],
      ),
      GrammarNoteSection(
        heading: '原形不定詞・慣用表現',
        points: [
          '使役 make / have / let + O + 原形。get は to 不定詞。help は原形でも to でもよい。',
          '知覚動詞 see / hear / feel + O + 原形（全体）／ ～ing（途中）／ 過去分詞（受動）。',
          '受動態では to が復活：be made to ～ / be seen to ～。',
          'too ～ to ... / ～ enough to ... / so as (not) to ～ / in order to ～ / 疑問詞 + to ～。',
          'be to ～：予定・義務・可能・運命・意図。独立不定詞：to tell the truth, so to speak, to say nothing of ～。'
        ],
        examples: [
          ('I had him fix my bike.', '彼に自転車を直してもらった'),
          ('He was made to wait.', '彼は待たされた')
        ],
      ),
    ],
    mistakes: [
      '「This book is easy to read it」×→ it を取る。',
      '「He made me to study」×→ made me study。受動態なら I was made to study。',
      '「not to」の位置：「to not ～」は避け、not to ～ / so as not to ～ が入試の標準。',
      '「He seems to be ill last week」×→ seems to have been ill。'
    ],
    examTips: [
      '共通テスト・私大：使役・知覚動詞の形（原形／to／過去分詞）、tough 構文、for / of の区別。',
      '東大・京大：和訳で結果の不定詞（only to ～ / never to ～）や be to ～を文脈に合わせて訳せるか。',
      '英作文：「～するために」「～しないように」を so as (not) to / so that で正確に書く。'
    ],
  ),
  GrammarUnit(
    key: 'ger',
    title: '動名詞',
    setId: 'english_gx_ger',
    questionCount: 63,
    summary:
        '動名詞（～ing）は「すでにしている・したこと」「一般的な行為」を名詞としてあつかう。不定詞（これから）との意味のちがい、前置詞の to の後ろ、意味上の主語と完了形が入試の中心。',
    sections: [
      GrammarNoteSection(
        heading: '動名詞をとる動詞・不定詞をとる動詞',
        points: [
          '動名詞だけ：enjoy, finish, mind, avoid, give up, put off, postpone, suggest, consider, admit, deny, practice, imagine, escape, miss。',
          '不定詞だけ：want, hope, decide, promise, plan, refuse, pretend, afford, manage, fail, hesitate。',
          '覚え方：動名詞は「現実のこと・やめる・避ける」、不定詞は「これからのこと・望む・決める」。'
        ],
        examples: [
          ('I enjoyed talking with you.', 'あなたと話せて楽しかった'),
          ('I decided to go.', '行くことに決めた')
        ],
      ),
      GrammarNoteSection(
        heading: 'どちらもとるが意味が変わる動詞',
        points: [
          'remember / forget ～ing（過去にしたこと）／ to ～（これからすること）。',
          'stop ～ing（～するのをやめる）／ stop to ～（～するために立ち止まる）。',
          'try ～ing（試しにやってみる）／ try to ～（やろうと努める）。regret ～ing（後悔）／ regret to ～（残念ながら～する）。',
          'need / want ～ing は受け身の意味（= need to be 過去分詞）。'
        ],
        examples: [
          ('I remember meeting her.', '彼女に会ったことを覚えている'),
          ('Remember to call her.', '忘れずに電話してね')
        ],
      ),
      GrammarNoteSection(
        heading: '前置詞の to + 動名詞',
        points: [
          'look forward to / be used (accustomed) to / object to / when it comes to / What do you say to / devote A to / with a view to + ～ing。',
          '見分け方：to の後ろに名詞を置けるなら前置詞（I\'m used to it.）。'
        ],
        examples: [('I\'m used to getting up early.', '早起きに慣れている')],
      ),
      GrammarNoteSection(
        heading: '意味上の主語・完了・受動・慣用表現',
        points: [
          '意味上の主語は所有格（口語では目的格）：I\'m sure of his passing.',
          '完了動名詞 having + 過去分詞＝述語より前。受動 being + 過去分詞。否定は not を前に。',
          'There is no ～ing / It is no use ～ing / cannot help ～ing / feel like ～ing / be worth ～ing / on ～ing / never ～ without ...ing / far from ～ing。'
        ],
        examples: [('There is no telling what will happen.', '何が起こるかわからない')],
      ),
    ],
    mistakes: [
      '「I\'m looking forward to see you」×→ to seeing。',
      '「He suggested me to go」×→ suggested that I (should) go / suggested going。',
      '「I stopped to smoke」は「たばこを吸うために立ち止まった」で、禁煙の意味にはならない。',
      '「This shirt needs washing it」×→ needs washing（it は不要）。'
    ],
    examTips: [
      '共通テスト・私大：remember / forget / stop / try の使い分け、前置詞の to、動名詞だけをとる動詞の選択。',
      '一橋・東京外大などの正誤問題：suggest / be used to の誤用が定番。',
      '英作文：「～するのを楽しみにしている」「～に慣れている」を正しい形で書く。'
    ],
  ),
  GrammarUnit(
    key: 'part',
    title: '分詞・分詞構文',
    setId: 'english_gx_part',
    questionCount: 68,
    summary:
        '分詞は「名詞を説明する形容詞」、分詞構文は「文に情報を足す副詞」。どちらも、意味上の主語から見て「する側（能動）＝ ～ing」か「される側（受動）＝ 過去分詞」かで決まる。これが分詞の本質。',
    sections: [
      GrammarNoteSection(
        heading: '名詞を修飾する分詞',
        points: [
          '1語なら名詞の前（a crying baby）、語句をともなうなら名詞の後ろ（the man wearing a hat）。',
          '現在分詞＝能動・進行「～している」、過去分詞＝受動「～された」・完了「～してしまった（fallen leaves）」。',
          '感情の分詞：物事が人に感情を与える → -ing（boring）、人が感情をいだく → -ed（bored）。'
        ],
        examples: [
          ('the language spoken in Brazil', 'ブラジルで話されている言語'),
          ('The game was exciting. / I was excited.', '試合はわくわくさせた／私はわくわくした')
        ],
      ),
      GrammarNoteSection(
        heading: '補語になる分詞（SVC・SVOC）',
        points: [
          'S + V + 分詞：sit reading（読みながら座る）、remain locked（鍵がかかったままだ）。',
          '知覚・使役・放置：see / hear / keep / leave / have / get / find + O + 分詞。O から見て能動か受動か。',
          'have + O + 過去分詞は「～してもらう」または「～される（被害）」。'
        ],
        examples: [
          ('I had my bag stolen.', 'かばんを盗まれた'),
          ('Don\'t keep me waiting.', '待たせないで')
        ],
      ),
      GrammarNoteSection(
        heading: '分詞構文の基本',
        points: [
          '分詞構文の意味上の主語は、原則として主節の主語と同じ（ちがうと懸垂分詞で誤り）。',
          '意味は文脈で：時・理由・条件・譲歩・付帯状況・連続動作。',
          '否定は Not + ～ing。主節より前のことは Having + 過去分詞。受動の Being は省略されやすい（(Being) written in ～）。'
        ],
        examples: [
          (
            'Seen from the sky, the island looks like a heart.',
            '空から見ると、その島はハートのように見える'
          ),
          ('Having finished my work, I went home.', '仕事を終えてから帰宅した')
        ],
      ),
      GrammarNoteSection(
        heading: '独立分詞構文・慣用表現・付帯状況',
        points: [
          '主節と主語がちがうときは分詞の前に主語を残す：It being Sunday, ～ / There being no bus, ～。',
          '慣用：generally / frankly / strictly speaking、judging from ～、considering ～、depending on ～、granted that ～。',
          'with + O + 分詞（形容詞・副詞）：with his eyes closed / with the TV on。'
        ],
        examples: [
          ('Weather permitting, we will go hiking.', '天気がよければハイキングに行く'),
          ('She listened with her eyes closed.', '目を閉じて聞いていた')
        ],
      ),
    ],
    mistakes: [
      '「Walking along the street, a noise was heard」×（主語が合わない懸垂分詞）→ Walking along the street, I heard a noise.',
      '「I was boring」は「私は退屈な人間だ」の意味になる。退屈したなら I was bored。',
      '「with his eyes closing」×→ with his eyes closed（目は閉じられる側）。',
      '「Writing in English, this book ～」×→ Written in English。'
    ],
    examTips: [
      '共通テスト・私大：感情の分詞、知覚・使役 + O + 分詞、付帯状況の with の空所補充。',
      '東大・京大・一橋の和訳：分詞構文の意味（理由か譲歩か付帯か）を文脈から判断して自然に訳す力。',
      '東大・東京外大の英作文：分詞構文を使いすぎず、主語のずれ（懸垂分詞）を起こさないことが大切。'
    ],
  ),
  GrammarUnit(
    key: 'rel',
    title: '関係詞',
    setId: 'english_gx_rel',
    questionCount: 68,
    summary:
        '関係詞を選ぶ本質は「後ろの節に何が欠けているか」を見ること。主語が欠ければ主格、目的語が欠ければ目的格、何も欠けていない（完全な文）なら関係副詞か接続詞の that。先行詞の種類だけで決めないこと。',
    sections: [
      GrammarNoteSection(
        heading: '関係代名詞の基本',
        points: [
          '主格 who / which / that、目的格 whom / which / that（省略可）、所有格 whose。',
          '後ろの節で「主語が欠けている」→主格、「動詞や前置詞の目的語が欠けている」→目的格。',
          'that が好まれる：先行詞に the only / the first / 最上級 / all / no がつくとき、人＋物のとき。',
          'that が使えない：前置詞の直後、非制限用法（カンマの後）。'
        ],
        examples: [
          ('He is the only person that I can trust.', '彼は私が信頼できる唯一の人だ')
        ],
      ),
      GrammarNoteSection(
        heading: '関係副詞と前置詞 + 関係代名詞',
        points: [
          'where（場所）、when（時）、why（理由）、how（方法：the way と同時に使わない）。',
          '後ろが完全な文なら関係副詞、名詞が欠けていれば関係代名詞。「場所の先行詞なら where」ではない。',
          'where ＝ in / at which。case / situation / point も where をとる。'
        ],
        examples: [
          ('This is the town where I was born.', 'ここは私が生まれた町だ'),
          ('This is the town which I visited.', 'ここは私が訪れた町だ')
        ],
      ),
      GrammarNoteSection(
        heading: '非制限用法・連鎖関係詞',
        points: [
          'カンマ + which は直前の名詞だけでなく、前の文全体を受けられる。',
          '数量 + of + whom / which：all of whom, some of which。',
          '連鎖関係詞：I think / I believe などをはさんでも、格は関係詞節の中の役割で決める（who I think is ～）。'
        ],
        examples: [
          ('He said he was sick, which was a lie.', '病気だと言ったが、それはうそだった')
        ],
      ),
      GrammarNoteSection(
        heading: 'what と複合関係詞',
        points: [
          'what ＝ the thing(s) which「～すること・もの」。先行詞をふくむので前に名詞を置かない。',
          'what S is「今の S」、what S was / used to be「昔の S」、what we call「いわゆる」、A is to B what C is to D。',
          'whoever / whatever / whichever ＝ 名詞節（～する人・物は何でも）または副詞節（だれが・何を～しても）。',
          'however + 形容詞・副詞 + S + V「どんなに～でも」＝ no matter how。'
        ],
        examples: [
          ('What matters is your effort.', '大切なのは努力だ'),
          ('However busy he is, he calls his mother.', 'どんなに忙しくても母に電話する')
        ],
      ),
      GrammarNoteSection(
        heading: '関係代名詞の as / but / than と、同格の that',
        points: [
          'such ～ as / the same ～ as、文全体を受ける as（as is often the case）。',
          '同格の that：the fact / news / idea that + 完全な文。関係代名詞の that とは、後ろが完全かどうかで区別。'
        ],
        examples: [('The news that he won surprised us.', '彼が勝ったという知らせに驚いた')],
      ),
    ],
    mistakes: [
      '「This is the park where I visited」×→ which I visited（visit は他動詞）。',
      '「I have two sons, both of them are doctors」×→ both of whom。',
      '「the way how」×→ the way か how のどちらか一方。',
      '「Give it to whomever needs it」×→ whoever（節の中で主語）。',
      '「That he said was true」×→ What he said was true。'
    ],
    examTips: [
      '共通テスト・私大：関係副詞と関係代名詞の判別、前置詞 + which、what の空所補充が最頻出。',
      '東大・京大の和訳：非制限用法の which が前の文全体を受けるか、連鎖関係詞の構造を正確に取れるかが問われる。',
      '一橋・東京外大：正誤問題で that（非制限用法）や the way how の誤りが定番。'
    ],
  ),
  GrammarUnit(
    key: 'conj',
    title: '接続詞',
    setId: 'english_gx_conj',
    questionCount: 73,
    summary:
        '接続詞は「後ろに S V が来るか、名詞が来るか」でまず前置詞と見分ける。そのうえで、時・条件・譲歩・理由・目的・結果のどの論理をつなぐのかを決める。長文読解でも英作文でも、論理の向きを示すいちばん大事な目印になる。',
    sections: [
      GrammarNoteSection(
        heading: '等位接続詞と相関接続詞',
        points: [
          'and / but / or / so / for は対等なものをつなぐ。for（というのは）は理由を後から添え、文頭には置かない。',
          '命令文, and ～「そうすれば」／ 命令文, or ～「さもないと」。',
          '動詞の一致：both A and B は複数。either A or B / neither A nor B / not only A but also B / not A but B は B に一致。A as well as B は A に一致。'
        ],
        examples: [('Neither you nor he is to blame.', 'あなたも彼も悪くない')],
      ),
      GrammarNoteSection(
        heading: '名詞節を作る that / whether / if',
        points: [
          'that「～ということ」は主語・目的語・補語・同格（the fact / news / idea that）になる。',
          'whether「～かどうか」はどの位置でも使える。if は動詞の目的語のときだけ。',
          '主語の位置・前置詞の後・or not の直前では whether を使う。'
        ],
        examples: [
          ('Whether he comes or not makes no difference.', '彼が来るかどうかはどうでもいい')
        ],
      ),
      GrammarNoteSection(
        heading: '時を表す接続詞',
        points: [
          'until「～までずっと」（継続）と by the time「～までには」（期限）を区別する。',
          'as soon as / the moment / the instant / once / every time / now that。',
          'no sooner A than B ／ hardly (scarcely) A when (before) B「A するとすぐ B」。否定語が文頭に出ると倒置。',
          'It was not long before ～「まもなく～」／ It will be a long time before ～。',
          '時・条件の副詞節では未来のことも現在形（when he comes）。'
        ],
        examples: [
          ('Hardly had I sat down when the phone rang.', '座るやいなや電話が鳴った')
        ],
      ),
      GrammarNoteSection(
        heading: '条件を表す接続詞',
        points: [
          'unless ＝ if ... not（それ自体に否定を含む）。',
          'as long as（条件「～しさえすれば」）と as far as（範囲「～の限りでは」）を区別する。',
          'in case「～するといけないから」、provided / providing (that) ＝ if、suppose / supposing、given that「～を考えると」。'
        ],
        examples: [('As far as I know, he is honest.', '私の知る限り彼は正直だ')],
      ),
      GrammarNoteSection(
        heading: '譲歩・対比',
        points: [
          'although / though / even though（事実）、even if（仮定）。',
          'despite / in spite of は前置詞なので名詞が続く。',
          'while / whereas「一方で」。however + 形容詞 + S V、no matter what / how、whatever、whether A or B。',
          '形容詞 / 無冠詞名詞 + as + S V「～だけれども」（Young as he is）。'
        ],
        examples: [
          ('Tired as she was, she kept on working.', '疲れていたが彼女は働き続けた')
        ],
      ),
      GrammarNoteSection(
        heading: '理由・目的・結果',
        points: [
          'because / since / as（理由）。because of / due to / owing to は前置詞。',
          'so that S can（目的）、lest S (should)、for fear that（～しないように）。',
          'so + 形容詞 + that、such (a) + 形容詞 + 名詞 + that（結果）。',
          'in that「～という点で」、except that「～ということを除けば」。'
        ],
        examples: [
          (
            'He left early so that he could catch the first train.',
            '始発に乗れるよう早く出た'
          )
        ],
      ),
    ],
    mistakes: [
      '「Despite it was raining」×→ Although it was raining / Despite the rain。',
      '「During I was in Kyoto」×→ While I was in Kyoto。',
      '「Unless you don\'t hurry」×→ Unless you hurry。',
      '「If he comes or not is …」×→ Whether he comes or not is …。',
      '「such tired that」×→ so tired that。',
      '「when he will come back」×→ when he comes back（副詞節）。'
    ],
    examTips: [
      '共通テスト・私大：接続詞と前置詞の区別（although / despite、while / during、because / because of）。',
      '東大・京大・一橋：長文の和訳で while（対比）・as（理由・様態・譲歩）など多義の接続詞を文脈から訳し分ける。',
      '英作文：「～しない限り」「～するといけないので」「～するとすぐ」を unless / in case / as soon as で正しく書けるか。'
    ],
  ),
  GrammarUnit(
    key: 'comp',
    title: '比較',
    setId: 'english_gx_comp',
    questionCount: 64,
    summary:
        '比較の本質は「何と何を、どの性質で比べているか」をそろえること。比べる対象（the climate と that of ～）と品詞の形（原級・比較級・最上級）をそろえれば、ほとんどの問題は解ける。no more than などの慣用表現は意味で覚える。',
    sections: [
      GrammarNoteSection(
        heading: '原級（as ～ as）',
        points: [
          'as + 原級 + as ／ not as (so) ～ as ／ 倍数 + as ～ as（twice / three times / half）。',
          'as many + 複数名詞 + as ／ as much + 不可算名詞 + as。',
          'as ～ as possible ＝ as ～ as S can、as ～ as any + 単数（どれにも劣らず）、not so much A as B（A というより B）。'
        ],
        examples: [('She has twice as many books as I do.', '彼女は私の2倍の本を持っている')],
      ),
      GrammarNoteSection(
        heading: '比較級',
        points: [
          '強調は much / far / even / still / a lot（very は不可）。',
          'the + 比較級 ..., the + 比較級 ～「…すればするほど～」。比較級 and 比較級「ますます」。',
          'all the + 比較級 + for / because「～だからいっそう」、none the + 比較級 + for「～だからといって少しも…ない」。',
          'ラテン比較級 superior / inferior / senior / junior / prior + to。prefer A to B。',
          '同一人物の2つの性質は more A than B（He is more clever than wise）。'
        ],
        examples: [
          ('The more you practice, the better you get.', '練習するほど上手になる')
        ],
      ),
      GrammarNoteSection(
        heading: '最上級と、最上級の意味を表す表現',
        points: [
          'the + 最上級 + of（複数）/ in（範囲・場所）。強調は by far / much / the very。',
          '同一のものの中での比較には the をつけない（The lake is deepest here）。',
          'No other ～ is as + 原級 + as ... ／ No other ～ is + 比較級 + than ... ／ 比較級 + than any other + 単数 ／ Nothing is 比較級 than ～。'
        ],
        examples: [('Time is more precious than anything else.', '時間は何よりも大切だ')],
      ),
      GrammarNoteSection(
        heading: 'no / not を使う慣用表現',
        points: [
          'no more than ＝ only（たった）、no less than ＝ as much as（～も）。',
          'not more than ＝ at most（せいぜい）、not less than ＝ at least（少なくとも）。',
          'A is no more B than C is D（くじらの構文）「A が B でないのは C が D でないのと同じ」。',
          'no better than ～（～も同然）、know better than to ～（～するほどばかではない）、much / still less（まして～ない）。'
        ],
        examples: [
          (
            'A whale is no more a fish than a horse is.',
            'くじらが魚でないのは馬が魚でないのと同じだ'
          )
        ],
      ),
    ],
    mistakes: [
      '「very taller」×→ much taller。「more taller」×→ taller。',
      '「the climate of Japan is milder than England」×→ than that of England。',
      '「I prefer tea than coffee」×→ prefer tea to coffee。',
      '「less friends」×→ fewer friends（可算名詞）。'
    ],
    examTips: [
      '共通テスト・私大：no more than / no less than の意味、比較対象の that / those、倍数表現の語順。',
      '東大・京大の和訳：くじらの構文や not so much A as B を論理を保って訳す。',
      '英作文：「～すればするほど」の the 比較級構文、「～の2倍」の倍数表現が書けるか。'
    ],
  ),
  GrammarUnit(
    key: 'neg',
    title: '否定',
    setId: 'english_gx_neg',
    questionCount: 62,
    summary:
        '否定は「どこまでを否定しているか」が命。not と all / every / always が組むと部分否定、no / none / neither / never は全体否定。hardly や few のような準否定語、anything but のような否定を含む慣用表現は、和訳と正誤問題で頻出する。',
    sections: [
      GrammarNoteSection(
        heading: '全体否定と部分否定',
        points: [
          '全体否定：no / none / neither / never / not ～ any / not ～ either。',
          '部分否定：not + all / every / both / always / necessarily / entirely / completely。',
          '2つのもの：neither（どちらも～ない）、not ～ both（両方とは限らない）。3つ以上：none（どれも～ない）。'
        ],
        examples: [
          ('Not all the students agreed.', '全員が賛成したわけではない'),
          ('None of the students agreed.', '誰も賛成しなかった')
        ],
      ),
      GrammarNoteSection(
        heading: '準否定語',
        points: [
          'hardly / scarcely「ほとんど～ない」（程度）、seldom / rarely「めったに～ない」（頻度）。',
          'few + 可算名詞、little + 不可算名詞「ほとんどない」。a few / a little は「少しある」。',
          'hardly any ＝ almost no、hardly ever ＝ almost never。準否定語に not / never を重ねない。'
        ],
        examples: [('He hardly ever eats breakfast.', '彼はめったに朝食をとらない')],
      ),
      GrammarNoteSection(
        heading: '否定を強める表現・否定を含む慣用表現',
        points: [
          'not ～ at all / in the least / a bit、by no means、not a single ～。',
          'far from ～（決して～でない）、anything but ～（決して～でない）、free from ～（～がない）。',
          'nothing but ～ ＝ only（～にすぎない）、all but ～ ＝ almost（ほとんど）。',
          'not a little ＝ very much（少なからず）は not a bit（少しも～ない）と正反対。'
        ],
        examples: [('The plan is anything but perfect.', 'その計画は決して完璧ではない')],
      ),
      GrammarNoteSection(
        heading: '否定の構文',
        points: [
          'cannot help -ing ＝ cannot but 原形「～せずにはいられない」。cannot ～ too ...「いくら～してもしすぎない」。',
          'never A without B-ing「A すると必ず B」、It is not until A that B「A して初めて B」。',
          'the last ～ to ...「最も…しそうにない」、have nothing to do with「何の関係もない」。',
          'It is no use -ing ／ There is no -ing ／ no + 比較級（no better / no longer）。'
        ],
        examples: [
          (
            'It was not until I lost my health that I knew its value.',
            '健康を失って初めてその価値がわかった'
          )
        ],
      ),
      GrammarNoteSection(
        heading: '否定語の位置と応答',
        points: [
          'I don\'t think ～ のように主節で否定するのが自然（否定の繰り上げ）。',
          'I\'m afraid not ／ I hope not ／ I guess not ＝ that 節の否定を not 1語で表す。',
          '否定への同意は Neither / Nor + 助動詞 + S、または S + 否定, either。',
          '否定語（never / not until / hardly / little）が文頭に出ると疑問文の語順になる。'
        ],
        examples: [('Little did I dream that I would win.', '勝つとは夢にも思わなかった')],
      ),
    ],
    mistakes: [
      '「I don\'t hardly know him」×→ I hardly know him。',
      '「Neither of the three」×→ None of the three。',
      '「I don\'t like it, too」×→ I don\'t like it, either。',
      '「not a little」を「少しも～ない」と訳す ×→「少なからず、大いに」。',
      '「anything but」と「nothing but」を逆に覚える。anything but は否定、nothing but は only。'
    ],
    examTips: [
      '共通テスト・私大：部分否定と全体否定の見分け、準否定語の重ね使い、慣用表現（anything but / far from / all but）。',
      '東大・京大の和訳：not all ／ not necessarily を「全部～ない」と誤訳しないこと。部分否定の訳出が採点ポイントになる。',
      '英作文：「～して初めて」を It was not until ～ that で、「～せずにはいられない」を cannot help -ing で書けるか。'
    ],
  ),
  GrammarUnit(
    key: 'special',
    title: '倒置・強調・省略',
    setId: 'english_gx_special',
    questionCount: 65,
    summary:
        '倒置・強調・省略は「ふつうの語順からどうずれているか」を見抜く単元。否定語や only が文頭に出たら疑問文の語順、場所の句や補語が文頭に出たら V + S、It is ～ that は強調構文、くり返しの部分は省かれる。元の文に戻せれば意味は取れる。',
    sections: [
      GrammarNoteSection(
        heading: '否定語・only の前置による倒置',
        points: [
          'never / little / rarely / seldom / hardly / no sooner / not until / not only / under no circumstances / at no time / in no way が文頭 → 疑問文の語順。',
          'Only + 副詞（句・節）が文頭のときも倒置：Only then did I understand.',
          '倒置するのは主節だけ。Not until he came home の came home は普通の語順。'
        ],
        examples: [
          (
            'Little did he know what was waiting for him.',
            '何が待ち受けているか、彼は知るよしもなかった'
          )
        ],
      ),
      GrammarNoteSection(
        heading: 'So / Neither / Nor による倒置',
        points: [
          '肯定への同意：So + 助動詞 / be + S「S もそうだ」。',
          '否定への同意：Neither / Nor + 助動詞 / be + S「S もそうではない」。',
          'So + S + 助動詞 は「本当にそうだ」で、意味が違う（So I am / So it is）。'
        ],
        examples: [('"I love jazz." "So do I."', '「ジャズが好きだ」「私も」')],
      ),
      GrammarNoteSection(
        heading: '場所・方向の句、補語の前置',
        points: [
          '場所・方向の副詞句が文頭 → V + S（On the hill stands a castle / Down came the rain）。',
          '主語が代名詞なら倒置しない：Here it comes. ／ Here comes the bus.',
          '補語の前置：Happy are those who ～、So + 形容詞 + be + S + that、Such was ～ that。'
        ],
        examples: [
          (
            'Such was his joy that he burst into tears.',
            '彼の喜びはたいへんなもので、泣き出してしまった'
          )
        ],
      ),
      GrammarNoteSection(
        heading: '仮定法の if の省略',
        points: [
          'If I were → Were I、If I had p.p. → Had I p.p.、If S should → Should S。',
          'Were it not for ～ ／ Had it not been for ～「～がなければ／なかったら」。'
        ],
        examples: [
          ('Should you have any questions, please ask me.', '万一質問があれば聞いてください')
        ],
      ),
      GrammarNoteSection(
        heading: '強調',
        points: [
          '強調構文 It is A that ～：A に名詞・副詞句・副詞節を置く。人なら who も可。',
          '見分け方：It is と that を取り去って完全な文が残れば強調構文。',
          '疑問詞の強調 What is it that ～?、動詞の強調 do / does / did + 原形。',
          'the very + 名詞、疑問詞 + on earth / in the world、否定 + whatever / at all。'
        ],
        examples: [
          ('It was in Kyoto that I first met her.', '私が初めて彼女に会ったのは京都だった')
        ],
      ),
      GrammarNoteSection(
        heading: '省略・同格・挿入',
        points: [
          '副詞節で主節と同じ主語 + be は省略：When young / While staying / Though tired。',
          'if necessary / if possible / if any / if ever / if anything。',
          '代不定詞 to（want to / used to）、I think so / I hope not。',
          '同格：名詞 + that 節（the fact that）、名詞 + 名詞（Mr. Smith, our teacher）。'
        ],
        examples: [
          (
            'There are few, if any, errors in this report.',
            'この報告書には誤りがあるとしてもほとんどない'
          )
        ],
      ),
    ],
    mistakes: [
      '「Never I have seen」×→ Never have I seen。',
      '「Only yesterday I found out」×→ Only yesterday did I find out。',
      '「Here comes it」×→ Here it comes。',
      '「It was yesterday which I met her」×→ It was yesterday that I met her。',
      '「So can\'t I」×→ Neither can I。'
    ],
    examTips: [
      '共通テスト・私大：否定語の倒置の語順、Were / Had / Should による if の省略、強調構文と関係詞の見分け。',
      '東大・京大・一橋：長文中の倒置文を元の語順に戻して和訳する。主語を取り違えない。',
      '英作文：Not until ～、It is ～ that で強調を自然に表せると表現の幅が広がる。'
    ],
  ),
  GrammarUnit(
    key: 'noun',
    title: '名詞・冠詞',
    setId: 'english_gx_noun',
    questionCount: 71,
    summary:
        '名詞は「数えられるか」と「単数扱いか複数扱いか」、冠詞は「聞き手がどれのことかわかるか」が基本。日本語にない区別なので、入試では不可算名詞・集合名詞の一致、冠詞の有無と語順、意味の近い名詞の使い分けが繰り返し問われる。',
    sections: [
      GrammarNoteSection(
        heading: '不可算名詞',
        points: [
          '物質（water / money）、抽象（advice / information / progress / news）、総称（furniture / baggage / luggage / equipment）は不可算。',
          'a をつけず、複数形にせず、many ではなく much / a lot of / little を使う。',
          '数えるときは a piece of advice、a sheet of paper、a glass of water、a loaf of bread。'
        ],
        examples: [
          ('She gave me a useful piece of advice.', '彼女は役に立つ助言を1つくれた')
        ],
      ),
      GrammarNoteSection(
        heading: '集合名詞と単数・複数の一致',
        points: [
          'family / class / team / audience：全体なら単数、一人ひとりなら複数扱い。',
          'police / cattle / people は常に複数扱い。',
          '学問名 -ics（mathematics / economics）、news は単数扱い。scissors / glasses / trousers は複数。'
        ],
        examples: [('The police are investigating the case.', '警察がその事件を調べている')],
      ),
      GrammarNoteSection(
        heading: '複数形を使う慣用表現・名詞の形',
        points: [
          'shake hands / change trains / make friends with / be on good terms with（相互複数）。',
          'ハイフン形容詞の名詞は単数：a ten-minute walk。所有格なら ten minutes\' walk。',
          '所有格：the baker\'s（店）、a friend of my sister\'s（二重所有格）、women\'s。'
        ],
        examples: [('I changed trains at Shinjuku.', '新宿で電車を乗りかえた')],
      ),
      GrammarNoteSection(
        heading: '意味の近い名詞の使い分け',
        points: [
          '料金：fare（運賃）、fee（専門職への謝礼・入場料）、rate（単位あたりの料金）、toll（通行料）、rent（家賃）。',
          '客：guest（招待客・宿泊客）、customer（店の客）、client（弁護士など専門職の依頼人）、audience（聴衆）、passenger（乗客）。',
          '約束・予約：appointment（人と会う約束、医者の予約）、reservation（席・部屋の予約）、promise（約束事）。',
          'room（不可算）「空間・余地」。'
        ],
        examples: [('I have an appointment with the dentist.', '歯医者の予約がある')],
      ),
      GrammarNoteSection(
        heading: '冠詞の基本',
        points: [
          'a / an は音で決める：an hour、an honest man、a university、a European。',
          'the：1つに決まるもの（the sun / the east）、楽器（play the piano）、by the + 単位、the + 形容詞 ＝ 人々。',
          'catch + 人 + by the arm ／ look + 人 + in the eye：体の部分は所有格ではなく the。',
          '無冠詞：スポーツ、食事名、by bus、役職が補語（elected president）、go to school（本来の目的）。',
          'a ＝ per：twice a week、100 yen a kilo。'
        ],
        examples: [('He was elected captain of the team.', '彼はチームの主将に選ばれた')],
      ),
      GrammarNoteSection(
        heading: '冠詞の語順',
        points: [
          'such a + 形容詞 + 名詞 ／ quite a + 形容詞 + 名詞 ／ what a + 形容詞 + 名詞。',
          'so / too / as / how + 形容詞 + a + 名詞：so kind a man、too difficult a problem。',
          'all / both / half + the + 名詞：all the students、half the price。'
        ],
        examples: [('It was too good a chance to miss.', '逃すにはあまりにもよい機会だった')],
      ),
    ],
    mistakes: [
      '「many informations」×→ much information。',
      '「an advice」×→ a piece of advice。',
      '「The police is」×→ The police are。',
      '「a ten-minutes walk」×→ a ten-minute walk。',
      '「make a friend with」×→ make friends with。',
      '「a quite interesting book」×→ quite an interesting book。'
    ],
    examTips: [
      '共通テスト・私大：不可算名詞の数え方、集合名詞の一致、fare / fee / rate、guest / customer / client の使い分け。',
      '国公立の英作文：可算・不可算の取り違え、冠詞の付け忘れは減点の常連。名詞を書くたびに a / the / 複数形を確かめる。',
      '和訳・読解：the + 形容詞（the poor ＝ 貧しい人々）、the + 固有名詞（the Edison of Japan）を正しく訳す。'
    ],
  ),
  GrammarUnit(
    key: 'pron',
    title: '代名詞',
    setId: 'english_gx_pron',
    questionCount: 66,
    summary:
        '代名詞は「何を指しているか」を正確につかむ単元。同じそのものなら it、同じ種類の別のものなら one、名詞のくり返しを避けるなら that / those。other 系は「残りが決まっているか（the）」「1つか複数か」で選ぶ。読解の指示語問題にも直結する。',
    sections: [
      GrammarNoteSection(
        heading: 'it の用法',
        points: [
          '形式主語 It is ～ to / that、形式目的語 find / make / think it 形容詞 to ～。',
          '天候・時間・距離・明暗・状況の it（It is getting dark / How far is it）。',
          '慣用：make it a rule to、take it for granted that、I would appreciate it if、owe it to A that、leave it to A to。'
        ],
        examples: [
          (
            'I make it a rule to walk for thirty minutes a day.',
            '1日30分歩くことにしている'
          )
        ],
      ),
      GrammarNoteSection(
        heading: 'one / it / that / those',
        points: [
          'it ＝ the + 名詞（同じそのもの）、one ＝ a + 名詞（同じ種類の別のもの）、ones は複数。',
          'that of ～ ／ those of ～：前の名詞（the + 名詞）のくり返し。比較の文で頻出。',
          'those who ～「～する人々」。'
        ],
        examples: [
          (
            'The climate here is milder than that of my hometown.',
            'ここの気候は故郷の気候より穏やかだ'
          )
        ],
      ),
      GrammarNoteSection(
        heading: 'another / other / the other / others',
        points: [
          '2つのうち：one ～ the other。3つ以上で最後の1つ：the other、残り全部：the others。',
          '不特定の別の1つ：another、不特定の別のもの（複数）：others（some ～ others ...）。',
          'another + 数詞 + 複数名詞（another three days）、A is one thing, B is another。',
          'each other / one another「互いに」は代名詞。'
        ],
        examples: [
          ('Some like summer; others like winter.', '夏が好きな人もいれば冬が好きな人もいる')
        ],
      ),
      GrammarNoteSection(
        heading: 'each / every / either / neither / both / all / none',
        points: [
          'each（代名詞・形容詞）、every（形容詞のみ）＋ 単数名詞・単数扱い。every + 数詞 + 複数名詞「～ごとに」。',
          '2つ：both（両方）、either（どちらか・どちらでも／両側の side）、neither（どちらも～ない）。',
          '3つ以上：all（すべて）、any、none（どれも～ない）。all of / none of + 不可算名詞は単数扱い。'
        ],
        examples: [('Either of the two answers is correct.', '2つの答えのどちらも正しい')],
      ),
      GrammarNoteSection(
        heading: '再帰代名詞',
        points: [
          '主語と目的語が同じなら -self：introduce oneself、enjoy oneself。',
          '慣用：help oneself to、make oneself at home、by oneself（ひとりで）、for oneself（自分のために・独力で）。',
          'beside oneself（我を忘れて）、of itself（ひとりでに）、in itself（それ自体）、between ourselves（ここだけの話）。'
        ],
        examples: [('Please help yourself to the cookies.', 'クッキーをご自由にどうぞ')],
      ),
      GrammarNoteSection(
        heading: '所有代名詞・不定代名詞',
        points: [
          'mine / yours / hers / ours / theirs。a friend of mine（a my friend は不可）。',
          'something / anything / nothing + 形容詞の語順（something cold）。',
          '肯定文 some-、疑問・否定文 any-。not everyone / not all は部分否定。'
        ],
        examples: [('He is a classmate of mine.', '彼は私のクラスメートの1人だ')],
      ),
    ],
    mistakes: [
      '「I lost my pen, so I\'ll buy it」×→ buy one（別の1本）。',
      '「larger than it of Japan」×→ than that of Japan。',
      '「Every of the students」×→ Each of the students。',
      '「one is ～ and another is」（2つのとき）×→ the other。',
      '「I enjoyed at the party」×→ I enjoyed myself。',
      '「cold something」×→ something cold。'
    ],
    examTips: [
      '共通テスト・私大：one / it / that、another / the other / the others、each / every の区別。',
      '東大・京大・一橋の読解：it / this / that / they が何を指すかを日本語で説明させる設問が頻出。直前の名詞だけでなく文全体を指す場合もある。',
      '英作文：比較の that of / those of を落とさない。make it a rule to などの形式目的語を使えると表現が締まる。'
    ],
  ),
  GrammarUnit(
    key: 'adj',
    title: '形容詞・副詞',
    setId: 'english_gx_adj',
    questionCount: 71,
    summary:
        '形容詞は名詞を、副詞は動詞・形容詞・文全体を説明する。入試では「数えられる名詞か」で選ぶ数量形容詞、補語にしか使えない形容詞、つづりの似た形容詞の意味の違い、-ly がつくと意味が変わる副詞が狙われる。',
    sections: [
      GrammarNoteSection(
        heading: '数量を表す形容詞',
        points: [
          '可算：many / few / a few / a (large) number of / fewer。不可算：much / little / a little / a great deal of / a large amount of / less。',
          'few / little「ほとんどない」（否定的）、a few / a little「少しある」（肯定的）、quite a few「かなり多くの」。',
          'the number of ～ は単数扱い、a number of ～ は複数扱い。',
          'population / audience は large / small、price / salary は high / low、traffic は heavy / light。'
        ],
        examples: [
          ('Quite a few students passed the test.', 'かなり多くの生徒が試験に受かった')
        ],
      ),
      GrammarNoteSection(
        heading: '限定用法と叙述用法',
        points: [
          '補語でしか使わない：asleep / awake / alive / alone / afraid / aware / alike。',
          '名詞の前では live（ライヴ）/ living / sleeping。',
          'look / sound / taste / smell / feel / seem + 形容詞（副詞ではない）。',
          '-thing の語は後ろから：something strange。'
        ],
        examples: [('The fish was still alive.', '魚はまだ生きていた')],
      ),
      GrammarNoteSection(
        heading: '人を主語にしない形容詞',
        points: [
          'possible / impossible / convenient / necessary は人を主語にしない。',
          'It is possible for him to ～。人主語なら He is able to ～。',
          'Is Monday convenient for you? ／ Are you free on Monday?'
        ],
        examples: [
          (
            'Please come whenever it is convenient for you.',
            'ご都合のよいときにいつでも来てください'
          )
        ],
      ),
      GrammarNoteSection(
        heading: 'つづりの似た形容詞',
        points: [
          'considerate（思いやりのある）／ considerable（かなりの）。',
          'sensible（分別のある）／ sensitive（敏感な）。',
          'industrial（産業の）／ industrious（勤勉な）。economic（経済の）／ economical（節約になる）。',
          'respectful（礼儀正しい）／ respectable（立派な）／ respective（それぞれの）。',
          'imaginary（架空の）／ imaginative（想像力豊かな）／ imaginable（想像できる）。',
          '感情：-ing（与える側）／ -ed（感じる人）。'
        ],
        examples: [('He is considerate of others.', '彼は他人に思いやりがある')],
      ),
      GrammarNoteSection(
        heading: '副詞の注意',
        points: [
          'hard（熱心に）／ hardly（ほとんど～ない）、late（遅れて）／ lately（最近）、high（高く）／ highly（大いに）、near（近く）／ nearly（ほとんど）。',
          'already（肯定文）、yet（疑問・否定文）、still（まだ続いている）。',
          'ago（今から～前、過去形）／ before（過去のある時点から～前、過去完了）。',
          'enough は形容詞・副詞の後ろ（old enough）。頻度の副詞は一般動詞の前、be 動詞・助動詞の後。',
          'home / abroad / downtown / upstairs は副詞なので to をつけない。'
        ],
        examples: [('I haven\'t seen him lately.', '最近彼に会っていない')],
      ),
    ],
    mistakes: [
      '「a little people」×→ a few people。「less cars」×→ fewer cars。',
      '「The price is expensive」×→ The price is high。',
      '「I am convenient on Monday」×→ Monday is convenient for me。',
      '「She looked sadly」×→ She looked sad。',
      '「go to abroad」×→ go abroad。',
      '「enough old」×→ old enough。'
    ],
    examTips: [
      '共通テスト・私大：few / little / a few、number / amount、considerable / considerate などの語彙・語法問題。',
      '国公立の英作文：possible・convenient の主語、many / much と可算・不可算の取り違えは典型的な減点ポイント。',
      '読解：hardly / scarcely を「難しく」と読み違えると文意が逆になる。準否定の副詞に注意。'
    ],
  ),
  GrammarUnit(
    key: 'prep',
    title: '前置詞',
    setId: 'english_gx_prep',
    questionCount: 70,
    summary:
        '前置詞は「イメージ」で覚えると迷わない。at は点、on は接触、in は範囲の中、by は期限・手段・差、for は期間・目的・交換。そのうえで、群前置詞（because of / in spite of）と形容詞 + 前置詞の決まった組み合わせを押さえる。',
    sections: [
      GrammarNoteSection(
        heading: '時の前置詞',
        points: [
          'at（時刻・時点）、on（日付・曜日・特定の日の朝）、in（年・月・季節・午前午後）。',
          'by（期限：～までに）／ until（継続：～までずっと）。',
          'for（期間の長さ）／ since（起点）／ during（特定の期間の間に、後ろは名詞）。',
          'in + 時間「（今から）～後に」、within「～以内に」。'
        ],
        examples: [('Hand in the report by Friday.', '金曜日までにレポートを出しなさい')],
      ),
      GrammarNoteSection(
        heading: '場所の前置詞',
        points: [
          'at（地点）、in（広がりの中）、on（接触：壁・天井でも on）。',
          'above（離れて上）⇔ below、over（覆うように上・越えて）⇔ under。',
          'across（横切って）、along（沿って）、through（通り抜けて）、into（中へ）。',
          'between（2つの間）、among（3つ以上・集団の中）。'
        ],
        examples: [('The plane flew above the clouds.', '飛行機は雲の上を飛んだ')],
      ),
      GrammarNoteSection(
        heading: '手段・材料・その他',
        points: [
          'with（道具）、in（材料・言語：in ink / in English）、by（交通手段・無冠詞：by bus）、on foot。',
          'be made of（材質が見える）／ from（原料が変化）／ into（作り変える）。',
          'by（差：by 10 percent／単位：by the hour）、for（代金・交換・賛成）、at（値段・速度の程度）。'
        ],
        examples: [('Wine is made from grapes.', 'ワインはぶどうから作られる')],
      ),
      GrammarNoteSection(
        heading: '群前置詞',
        points: [
          'because of / owing to / due to（理由）、in spite of / despite（譲歩：despite of は不可）。',
          'according to（～によれば）、on behalf of（～を代表して）、instead of（～の代わりに）。',
          'without（～なしで／～がなければ）、except（～を除いて）、besides（～に加えて）、beside（～のそばに）。'
        ],
        examples: [
          ('According to the news, the road is closed.', 'ニュースによると道路は通行止めだ')
        ],
      ),
      GrammarNoteSection(
        heading: '前置詞を使った慣用表現',
        points: [
          'be good at、be interested in、be famous for（理由）/ as（資格）、be fond of、be different from。',
          'beyond description（言葉にできないほど）、beyond one\'s reach（手の届かない）。',
          'at a loss（途方に暮れて）、under construction（建設中）、out of order（故障して）。'
        ],
        examples: [
          ('The view was beautiful beyond description.', '景色は言葉にできないほど美しかった')
        ],
      ),
    ],
    mistakes: [
      '「since five years」×→ for five years。',
      '「finish it until tomorrow」×→ by tomorrow。',
      '「despite of the rain」×→ despite the rain / in spite of the rain。',
      '「between five children」×→ among five children。',
      '「by his car」×→ in his car / by car。',
      '「in the morning of May 1」×→ on the morning of May 1。'
    ],
    examTips: [
      '共通テスト・私大：by / until、for / since / during、between / among、made of / from の区別は定番。',
      '国公立の英作文：日付・時刻の前置詞、交通手段の by と冠詞を正確に。',
      '読解：besides（加えて）と beside（そばに）、but for（～がなければ）など、見た目の似た前置詞の意味の取り違えに注意。'
    ],
  ),
  GrammarUnit(
    key: 'verb',
    title: '動詞の語法',
    setId: 'english_gx_verb',
    questionCount: 79,
    summary:
        '動詞の語法は「その動詞がどんな形を後ろにとるか」の暗記ではなく整理の問題。自動詞か他動詞か、目的語を2つとるか、to 不定詞か -ing か that 節か、人が目的語か物が目的語かを動詞ごとに区別する。英作文でいちばん差がつく単元。',
    sections: [
      GrammarNoteSection(
        heading: '前置詞を間違えやすい自動詞・他動詞',
        points: [
          '他動詞（前置詞不要）：discuss / approach / marry / enter / reach / resemble / attend / mention / answer。',
          '自動詞（前置詞が必要）：arrive at・in / reply to / apologize to 人 for / complain about / object to。',
          'rise（昇る）- rose - risen ／ raise（上げる）- raised - raised。',
          'lie（横になる）- lay - lain ／ lay（横たえる）- laid - laid ／ lie（うそをつく）- lied - lied。'
        ],
        examples: [
          ('We discussed the plan for an hour.', '私たちはその計画について1時間話し合った')
        ],
      ),
      GrammarNoteSection(
        heading: '意味の近い動詞の使い分け',
        points: [
          '言う：say（発言内容）、tell 人 物 / 人 to ～、speak（言語・話す行為）、talk（話し合う、talk 人 into -ing）。',
          '貸し借り：borrow（無料で借りる）、lend（貸す）、rent（有料で借りる・貸す）、use（その場で使う）、owe（借りがある）。',
          '合う：fit（サイズ）、suit（似合う）、match / go with（物と物が調和）。',
          'steal 物 (from 人) ／ rob 人 of 物。'
        ],
        examples: [('Can I borrow your umbrella?', '傘を借りてもいい？')],
      ),
      GrammarNoteSection(
        heading: '目的語の型をとる動詞',
        points: [
          'cost 人 金、take 人 時間 to ～、spend 金・時間 on / -ing、do 人 good / harm / a favor。',
          'thank 人 for ～ ／ appreciate 物事。',
          'A from -ing 型：prevent / keep / stop / prohibit A from -ing。',
          'A of B 型：rob / deprive / cure / clear A of B、remind / inform / warn A of B。',
          'A with B 型：provide / supply / present A with B。',
          'explain / suggest / say / propose は「人 + 物」の第4文型をとらない（explain 物 to 人）。'
        ],
        examples: [('The heavy rain kept us from going out.', '大雨のため外出できなかった')],
      ),
      GrammarNoteSection(
        heading: '人 + to 不定詞と原形不定詞',
        points: [
          'tell / ask / advise / allow / want / encourage / force / get 人 to ～。',
          'make / let / have 人 原形（使役）。let の受動は be allowed to。',
          'suggest は 人 to ～ をとらない：suggest that S (should) 原形 ／ suggest -ing。'
        ],
        examples: [
          ('My parents allowed me to go abroad.', '両親は私が留学するのを許してくれた')
        ],
      ),
      GrammarNoteSection(
        heading: '重要な句動詞',
        points: [
          'put off（延期）、put up with（我慢）、put out（消す）、give up（やめる）、give in（屈する）。',
          'look up（調べる）、look into（調査）、look after（世話）、look forward to -ing。',
          'turn down（断る）、turn out（～とわかる）、run out of（使い果たす）、run into（偶然会う）、take after（似る）、make out（理解する）。',
          'consist of / belong to / happen / occur は受動態・進行形にしない。'
        ],
        examples: [('The plan turned out to be a failure.', 'その計画は失敗だとわかった')],
      ),
    ],
    mistakes: [
      '「discuss about the plan」×→ discuss the plan。',
      '「explain me the rules」×→ explain the rules to me。',
      '「He robbed my bag」×→ He stole my bag / He robbed me of my bag。',
      '「suggest him to go」×→ suggest that he (should) go。',
      '「let me to go」×→ let me go。',
      '「Water is consisted of」×→ Water consists of。'
    ],
    examTips: [
      '共通テスト・私大：rise / raise、lie / lay、borrow / lend / rent、fit / suit / match、rob / steal の区別。',
      '東大・京大・一橋の英作文：discuss / explain / suggest の語法ミスは減点の常連。動詞を書いたら後ろの形を確かめる。',
      '読解：句動詞（turn out / put off / take after）を1語の動詞（prove / postpone / resemble）に置きかえて読む。'
    ],
  ),
  GrammarUnit(
    key: 'pattern',
    title: '文型・無生物主語',
    setId: 'english_gx_pattern',
    questionCount: 61,
    summary:
        '文型は英文の骨組み。動詞の後ろに「補語（C）」「目的語（O）」がいくつ、どんな形で来るかを見れば、訳し方が決まる。特に SVOC と、物が主語になる無生物主語の文は、日本語に直すと「～すれば…」「～のために…」と副詞的に訳すのがコツ。',
    sections: [
      GrammarNoteSection(
        heading: '5つの文型',
        points: [
          'SV／SVC（S ＝ C）／SVO／SVOO（人に物を）／SVOC（O ＝ C）。',
          '補語になるのは名詞・形容詞。副詞は補語にならない（look sad ○ / look sadly ×）。',
          'make her a doctor（SVOC：O ＝ C）と make her a cake（SVOO：her ≠ a cake）を区別する。'
        ],
        examples: [('The news made her happy.', 'その知らせで彼女はうれしくなった')],
      ),
      GrammarNoteSection(
        heading: 'SVC をとる動詞',
        points: [
          '変化：become / get / grow / turn / go（悪い方へ：go bad / go mad）/ come（よい方へ：come true）/ fall（fall asleep / fall ill）。',
          '状態の継続：remain / keep / stay。',
          '感覚：look / sound / feel / taste / smell。判断：seem / appear / prove / turn out。'
        ],
        examples: [('Her dream finally came true.', '彼女の夢はついにかなった')],
      ),
      GrammarNoteSection(
        heading: 'SVOO と前置詞',
        points: [
          'to 型（相手が必要）：give / show / send / lend / tell / teach / pass。',
          'for 型（相手のためにする）：buy / make / cook / find / choose / get。',
          'of 型：ask a favor of 人 / ask a question of 人。',
          'to に言いかえない SVOO：cost / save / spare / envy / take（It takes 人 時間）。'
        ],
        examples: [('Could you spare me a few minutes?', '少しお時間をいただけますか')],
      ),
      GrammarNoteSection(
        heading: 'SVOC のいろいろな形',
        points: [
          'C が名詞・形容詞：name / call / elect / make / keep / leave / find / think。',
          'C が原形・-ing・過去分詞：知覚動詞（see / hear / feel）、使役動詞（make / let / have）。',
          'O と C の関係が「する」なら原形・-ing、「される」なら過去分詞（have my hair cut / heard my name called）。'
        ],
        examples: [('I had my bike repaired.', '自転車を修理してもらった')],
      ),
      GrammarNoteSection(
        heading: '無生物主語',
        points: [
          'take / bring + 人 + to ～：「～に行ける・来る」。What brought you here?「なぜここに？」',
          'prevent / keep / stop + 人 + from -ing：「～のために…できない」。',
          'make + 人 + 原形 / 形容詞、cause / force / enable / allow + 人 + to ～：理由・結果として訳す。',
          'remind 人 of、show 人 that、say（新聞・手紙・天気予報には～とある）。',
          '訳し方：主語を「～すれば／～で／～のために」と副詞的に、目的語の人を主語にして訳すと自然になる。'
        ],
        examples: [
          ('A short walk will take you to the beach.', '少し歩けば海辺に着きます'),
          ('His illness forced him to retire.', '病気のため彼は引退せざるを得なかった')
        ],
      ),
    ],
    mistakes: [
      '「The milk went badly」×→ went bad。',
      '「bought a bag to her」×→ bought a bag for her。',
      '「What made you to come here?」×→ What made you come here?',
      '「This road will reach you to the park」×→ take you to the park。',
      '「keep the door closing」×→ keep the door closed。'
    ],
    examTips: [
      '共通テスト・私大：SVOO の前置詞（to / for / of）、SVOC の C の形（原形・-ing・過去分詞）。',
      '東大・京大・一橋の和訳：無生物主語の文を「～で／～のために」と自然な日本語に直せるかが採点ポイント。直訳は減点されやすい。',
      '英作文：「～のおかげで…できた」を enable / allow で、「なぜ～？」を What made you ～? で書くと英語らしくなる。'
    ],
  ),
  GrammarUnit(
    key: 'agree',
    title: '時制の一致・話法・主語と動詞の一致',
    setId: 'english_gx_agree',
    questionCount: 59,
    summary:
        '「一致」は英語が形をそろえるしくみ。主節が過去なら従属節も過去へずらす（時制の一致）、人の発言を伝えるときは人称・時制・時の副詞を変える（話法）、主語の単数・複数に動詞をそろえる（主語と動詞の一致）。どれも英作文の減点ポイントになりやすい。',
    sections: [
      GrammarNoteSection(
        heading: '時制の一致',
        points: [
          '主節が過去：現在 → 過去、過去・現在完了 → 過去完了、will → would、can → could。',
          '例外：不変の真理（The earth goes around the sun）、現在も続く習慣・事実、歴史上の事実（過去形のまま）、仮定法。'
        ],
        examples: [('He said that he would come back soon.', '彼はすぐ戻ると言った')],
      ),
      GrammarNoteSection(
        heading: '話法の転換（平叙文）',
        points: [
          'say → say、say to 人 → tell 人。引用符を外し that でつなぐ。',
          '人称を話し手の立場に合わせ、時制を一致させる。',
          'now → then、today → that day、tomorrow → the next day、yesterday → the day before、here → there、this → that、ago → before。'
        ],
        examples: [
          ('She said that she had met him the day before.', '彼女は前日に彼に会ったと言った')
        ],
      ),
      GrammarNoteSection(
        heading: '話法の転換（疑問文・命令文など）',
        points: [
          'Yes / No 疑問文：ask (人) if / whether + S + V。疑問詞疑問文：ask (人) + 疑問詞 + S + V。',
          '命令文：tell 人 to ～、否定は tell 人 not to ～。依頼（Please）は ask 人 to ～。',
          'Let\'s ～：suggest that we (should) ～。Shall I ～?：offer to ～。感嘆文：exclaim。'
        ],
        examples: [('He asked me where I was going.', '彼は私にどこへ行くのか尋ねた')],
      ),
      GrammarNoteSection(
        heading: '主語と動詞の一致',
        points: [
          '単数扱い：each / every / one of、the number of、時間・距離・金額のまとまり、学問名、国名、名詞節・不定詞・動名詞の主語、many a + 単数名詞。',
          '複数扱い：a number of、police / cattle、the + 形容詞（人々）。',
          'part / most / half / all / the rest of + 名詞：名詞が不可算なら単数、複数名詞なら複数。',
          '相関：either A or B / neither A nor B / not only A but also B は B に、A as well as B は A に一致。',
          '主語が長いとき：関係詞節や前置詞句を外して中心の名詞を見つける。'
        ],
        examples: [
          ('The number of visitors is increasing.', '訪問者の数が増えている'),
          ('A number of visitors are waiting.', '多くの訪問者が待っている')
        ],
      ),
    ],
    mistakes: [
      '「He said he will come」×→ he would come。',
      '「She asked me where did I live」×→ where I lived。',
      '「He said me to wait」×→ He told me to wait。',
      '「The number of students are」×→ is。',
      '「Each of the players have」×→ has。'
    ],
    examTips: [
      '共通テスト・私大：the number of / a number of、each / every、相関接続詞の一致、間接疑問の語順。',
      '国公立の英作文：主語と動詞の一致、時制の一致は「書いたら必ず確かめる」項目。三単現の s の付け忘れも頻出の減点。',
      '読解：間接話法の文から「誰がいつ何を言ったか」を正確に読み取る。the day before などの時の表現に注意。'
    ],
  ),
  GrammarUnit(
    key: 'mixed',
    title: '総合演習（正誤・空所・同意文）',
    setId: 'english_gx_mixed',
    questionCount: 66,
    summary:
        '総合演習は、ここまでの単元をまたいで「どこが間違っているか」「なぜその形になるか」を判断する練習。入試の正誤問題は、1つの文の中に時制・語法・一致など複数のチェックポイントがある。下の順番で確かめると、見落としが減る。',
    sections: [
      GrammarNoteSection(
        heading: '正誤問題のチェック順',
        points: [
          '① 主語と動詞の一致（主語の中心の名詞は単数か複数か）。',
          '② 時制（過去を表す語句と現在完了、時・条件の副詞節、時制の一致、仮定法）。',
          '③ 動詞の語法（自動詞・他動詞、後ろに来る形：to / -ing / 原形 / that 節）。',
          '④ 準動詞（不定詞・動名詞・分詞の選択、分詞構文の意味上の主語）。',
          '⑤ 関係詞・接続詞（後ろが完全な文か不完全な文か、前置詞との区別）。',
          '⑥ 名詞・冠詞・代名詞・形容詞（可算・不可算、the other / another、few / little）。'
        ],
        examples: [('The number of students has increased.', '生徒の数が増えた')],
      ),
      GrammarNoteSection(
        heading: '空所補充の考え方',
        points: [
          'まず空所の前後を見て、入る品詞と働き（主語・目的語・修飾語）を決める。',
          '次に時制・態・意味の手がかり（then / now / by the time / before）を探す。',
          '選択肢どうしの違い（to か -ing か、who か which か）に注目し、違う部分だけを比べる。'
        ],
        examples: [
          (
            'If he had studied harder then, he would be a doctor now.',
            'あのときもっと勉強していたら、今ごろ医者だろうに'
          )
        ],
      ),
      GrammarNoteSection(
        heading: '同意文の考え方',
        points: [
          '構文の言いかえを覚える：so ～ that can\'t ＝ too ～ to、It seems that ＝ seem to、without ＝ if it were not for、as soon as ＝ on -ing。',
          '時制のずれに注意：完了不定詞・完了動名詞で「前のこと」を表す。',
          '意味が逆になる選択肢（enough と too、keep 人 from -ing と keep 人 -ing）に引っかからない。'
        ],
        examples: [('He seems to have been ill last week.', '彼は先週病気だったようだ')],
      ),
    ],
    mistakes: [
      '1つ誤りを見つけて安心し、ほかの箇所を確かめない。',
      '文の意味を考えずに形だけで判断する（must have p.p. と can\'t have p.p. のように、意味で決まる誤りもある）。',
      '主語と動詞の間に長い修飾語があると、一致を見落とす。'
    ],
    examTips: [
      '早稲田・慶應・上智などの私大：1文に4か所の下線から誤りを選ぶ正誤問題が頻出。チェック順を体にしみこませる。',
      '東大・京大・一橋：正誤そのものより、英作文で自分の文の誤りを見つける力として問われる。書いたら上のチェック順で見直す。',
      '共通テスト：文法単独の出題は少ないが、読解の中で構文を正しく取れるかが得点を左右する。'
    ],
  ),
];
