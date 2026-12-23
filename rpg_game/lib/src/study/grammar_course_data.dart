// tool/grammar_course/build.py が作るファイル。手で直さない。

import 'grammar_course.dart';

/// 入試文法の単元（授業の順）
const grammarCourseUnits = <GrammarUnit>[
  GrammarUnit(
    key: 'tense',
    title: '時制',
    setId: 'english_gx_tense',
    questionCount: 50,
    summary: '時制は「いつのことか」と「どう見ているか（完了・継続・進行）」の2つで決まる。入試では、副詞節と名詞節の区別、現在完了と過去形の区別、大過去が最もよく問われる。',
    sections: [
      GrammarNoteSection(
        heading: '現在形・過去形・未来の表し方',
        points: ['現在形は「今の習慣・性質・真理」。今この瞬間の動作は進行形。', '確定した予定（時刻表など）は現在形・現在進行形でも未来を表せる。', 'その場で決めた意志は will、前から決めていた予定や目の前の兆候は be going to。'],
        examples: [('The train leaves at 7:30.', '電車は7時30分に出る（時刻表の予定）'), ('Look at the clouds. It is going to rain.', 'あの雲を見て。雨が降りそうだ')],
      ),
      GrammarNoteSection(
        heading: '時・条件の副詞節では未来でも現在形',
        points: ['when / if / until / as soon as / by the time などが「副詞節」を作るとき、未来のことも現在形（未来完了は現在完了）で書く。', '同じ when / if でも、know / wonder などの目的語になる「名詞節」なら will を使う。', '見分け方：その節をとっても文が成り立つ→副詞節。動詞の目的語になっている→名詞節。'],
        examples: [('Call me when you get home.', '家に着いたら電話して（副詞節）'), ('I don\'t know when he will come.', '彼がいつ来るのか知らない（名詞節）')],
      ),
      GrammarNoteSection(
        heading: '現在完了と過去形',
        points: ['現在完了は「過去のことが今とつながっている」：完了・結果、経験、継続。', 'yesterday / ago / last ～ / When ～? / just now など「過去の一点」を表す語とは使えない。', 'have gone to（行ってしまった）と have been to（行ったことがある・行ってきた）の区別。', '状態動詞（know, have, belong, like など）の継続は現在完了、動作の継続は現在完了進行形。'],
        examples: [('I have lost my key.', '鍵をなくした（今もない）'), ('I lost my key yesterday.', '昨日鍵をなくした')],
      ),
      GrammarNoteSection(
        heading: '過去完了・未来完了',
        points: ['過去完了：過去のある時点までの完了・経験・継続、または過去の時点より前の出来事（大過去）。', '未来完了：未来のある時点までに完了・継続していること（by the end of ～, by the time ～）。', 'Hardly / Scarcely had S 過去分詞 when ～、No sooner had S 過去分詞 than ～「～するとすぐに」。'],
        examples: [('When I arrived, the train had left.', '着いたとき電車は出てしまっていた'), ('By next year I will have lived here for ten years.', '来年でここに10年住んだことになる')],
      ),
    ],
    mistakes: ['「If it will rain tomorrow」×→ If it rains tomorrow。', '「I have visited Kyoto last year」×→ I visited Kyoto last year。', '「I am knowing him」×→ I know him（状態動詞は進行形にしない）。', '「My grandfather has died for ten years」×→ has been dead for ten years。'],
    examTips: ['共通テスト・私大：副詞節の中の時制、現在完了と過去の判別が空所補充で頻出。', '国公立二次（東大・京大など）：英作文で「～して以来」「～したときにはすでに」を正しい完了形で書けるかが問われる。', '長文：過去完了は「話の時点より前」の合図。出来事の順序を問う設問のヒントになる。'],
  ),
  GrammarUnit(
    key: 'aux',
    title: '助動詞',
    setId: 'english_gx_aux',
    questionCount: 50,
    summary: '助動詞は「話し手の判断」を表す。義務・許可などの意味と、推量の確信度の強さを区別するのが本質。過去への推量（助動詞 + have + 過去分詞）は入試の最頻出。',
    sections: [
      GrammarNoteSection(
        heading: '推量の強さ',
        points: ['must（～にちがいない）＞ should / ought to（～のはず）＞ may / might / could（～かもしれない）。', '強い否定の推量は can\'t（～のはずがない）。must not は「禁止」で推量の否定には使わない。'],
        examples: [('He must be tired.', '彼は疲れているにちがいない'), ('It can\'t be true.', 'それが本当のはずがない')],
      ),
      GrammarNoteSection(
        heading: '義務・不必要・禁止',
        points: ['must / have to「～しなければならない」。過去は had to、未来は will have to。', 'don\'t have to / need not「～しなくてよい」。must not「～してはいけない」。', 'Must I ～? に No で答えるなら No, you don\'t have to.'],
        examples: [('You mustn\'t park here.', 'ここに駐車してはいけない'), ('You don\'t have to come.', '来なくてもよい')],
      ),
      GrammarNoteSection(
        heading: '助動詞 + have + 過去分詞（過去への判断）',
        points: ['must have done：～したにちがいない ／ can\'t have done：～したはずがない ／ may (might) have done：～したかもしれない。', 'should (ought to) have done：～すべきだったのに（後悔・非難）、または ～しているはず（当然）。', 'needn\'t have done：～する必要はなかったのに（実際はした）。didn\'t need to は「必要がなかった（しなかった）」。'],
        examples: [('You should have told me.', '言ってくれればよかったのに'), ('You needn\'t have hurried.', '急ぐ必要はなかったのに')],
      ),
      GrammarNoteSection(
        heading: '助動詞の慣用表現',
        points: ['had better + 原形（否定は had better not）／ would rather A than B ／ may well ～ ／ may (might) as well ～。', 'used to ～（以前は～だった・よく～した）と be used to ～ing（～に慣れている）は別物。', 'cannot help ～ing ＝ cannot but + 原形 ＝「～せずにはいられない」。cannot ～ too ...「いくら…しても～しすぎない」。', '感情・判断の that 節の should（It is natural that he should ～）、提案・要求の that 節の原形。'],
        examples: [('You had better not go.', '行かないほうがいい'), ('I am used to getting up early.', '早起きに慣れている')],
      ),
    ],
    mistakes: ['「He mustn\'t be at home」で「家にいないにちがいない」は×→ He can\'t be at home（はずがない）。', '「You had better to go」×→ had better go。', '「I am used to get up early」×→ am used to getting up early。', '過去に1回できたことに could は不自然→ was able to / managed to。'],
    examTips: ['共通テスト：会話文の中で「～したはずがない」「～すべきだったのに」の意味を選ばせる問題が多い。', '二次（京大・一橋など）の和訳：should have done、may well、might as well のニュアンスを正確に訳せるかで差がつく。', '英作文：「～しておけばよかった」は should have + 過去分詞で書く。'],
  ),
  GrammarUnit(
    key: 'subj',
    title: '仮定法',
    setId: 'english_gx_subj',
    questionCount: 68,
    summary: '仮定法は「事実とちがうこと」を、時制を1つ過去にずらして表す。ずらすことで「現実から離れている」ことを示すのが本質。入試では if の省略（倒置）、if 節の代用、混合仮定法、that 節の原形が頻出。',
    sections: [
      GrammarNoteSection(
        heading: '基本の2つの形',
        points: ['仮定法過去（今の事実に反する）：If S 過去形（be は were）, S would / could / might + 原形。', '仮定法過去完了（過去の事実に反する）：If S had 過去分詞, S would / could / might have 過去分詞。', '混合型：If S had 過去分詞（過去）, S would + 原形 ... now（現在）。時を表す語（now / then / yesterday）が手がかり。'],
        examples: [('If I were you, I would accept it.', '私があなたなら受けるだろう'), ('If I had studied, I would have passed.', '勉強していたら合格しただろう')],
      ),
      GrammarNoteSection(
        heading: '未来についての仮定',
        points: ['If S should ～「万一～なら」：主節は命令文や will も可。', 'If S were to ～「仮に～するとしたら」：実現の可能性がほとんどない想定。', '実際にありうる未来の条件は直説法（If it rains tomorrow, ... will ～）。'],
        examples: [('If you should need help, call me.', '万一助けが必要なら電話して')],
      ),
      GrammarNoteSection(
        heading: 'if を使わない仮定法',
        points: ['if の省略による倒置：Were I ～ / Had S 過去分詞 / Should S ～。', 'Without ～ ＝ But for ～ ＝ If it were not for ～ ＝ If it had not been for ～（時制は主節で判断）。', 'With ～ / otherwise / 不定詞 / 主語（A true friend would ～）が条件を表すこともある。'],
        examples: [('Had I known, I would have told you.', '知っていたら言っただろうに'), ('But for your help, I would have failed.', 'あなたの助けがなかったら失敗しただろう')],
      ),
      GrammarNoteSection(
        heading: '願望・様態・時期を表す仮定法',
        points: ['I wish / If only + 仮定法過去（今）・過去完了（過去）。未来への願望・いらだちは I wish ～ would。', 'as if / as though + 仮定法過去（主節と同時）・過去完了（主節より前）。', 'It is (high / about) time + 過去形「もう～すべき時だ」。', 'I would rather + S + 過去形「S に～してほしい」。'],
        examples: [('I wish I had more time.', 'もっと時間があればいいのに'), ('He talks as if he knew everything.', '何でも知っているかのように話す')],
      ),
      GrammarNoteSection(
        heading: 'that 節の原形（仮定法現在）',
        points: ['suggest / demand / insist / recommend / request / propose + that S（should）原形。', 'It is necessary / essential / important + that S（should）原形。', 'insist / suggest が「事実を主張する・ほのめかす」意味なら直説法になる点に注意。'],
        examples: [('He suggested that we leave early.', '早く出発しようと彼は提案した')],
      ),
    ],
    mistakes: ['「If I would have time」×→ If I had time（if 節に would は使わない）。', '「I wish I can swim」×→ I wish I could swim。', '「Had it not for ～」（現在の仮定）×→ Were it not for ～。', '「It\'s time we go」×→ It\'s time we went。'],
    examTips: ['共通テスト・私大：倒置（Had / Were / Should で始まる文）、Without ＝ But for の書きかえ、混合仮定法の空所補充。', '東大・京大の英作文：「もし～していたら、今ごろ…だろう」（混合仮定法）を書かせる問題がよく出る。', '和訳：as if、otherwise、主語にふくまれる仮定（A wise man would not ～）を見抜いて訳す。'],
  ),
];
