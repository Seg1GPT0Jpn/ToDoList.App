KEY = 'special'
TITLE = '倒置・強調・省略'
UNIT = 'english.eng.structure.special.inversion'
Q = [
# 否定語の前置による倒置
('f','Never (   ) him lose his temper before.','have I seen','I have seen','I saw','seen have I','否定語 never が文頭 → 疑問文の語順（have I seen）。'),
('f','Little (   ) that she would become a famous writer.','did I imagine','I imagined','I did imagine','imagined I','little（少しも～ない）が文頭 → do を使った倒置。'),
('f','Rarely (   ) absent from practice.','is he','he is','does he','he does','rarely が文頭。be 動詞の文は be 動詞を前に出す。'),
('f','Not until the next morning (   ) that the window was broken.','did we notice','we noticed','we did notice','noticed we','Not until ～ が文頭 → 主節が倒置。'),
('f','Only after the war (   ) the truth.','did they learn','they learned','they did learn','learned they','Only + 副詞句が文頭 → 倒置。'),
('f','Only then (   ) how serious the problem was.','did I realize','I realized','I did realize','realized I','Only then「そのとき初めて」→ 倒置。'),
('f','Under no circumstances (   ) this door be opened.','should','you should','it should','should you','Under no circumstances「どんな場合も～ない」→ 倒置（should this door）。'),
('f','No sooner (   ) home than it began to snow.','had I got','I had got','did I got','I got','No sooner が文頭 → had + S + 過去分詞。'),
('f','Hardly (   ) the house when the phone rang.','had she left','she had left','did she left','she left','Hardly が文頭 → 過去完了の倒置。'),
('f','Not only (   ) the piano, but she also sings well.','does she play','she plays','she does play','plays she','Not only が文頭 → 倒置。but also 以下は普通の語順。'),
('f','Seldom (   ) such a quiet student.','have I met','I have met','I met','met I have','seldom が文頭 → 倒置。'),
('f','In no way (   ) responsible for the accident.','was he','he was','did he','he did','In no way「決して～ない」→ 倒置。'),
('f','At no time (   ) the president tell a lie.','did','had been','was','has been','At no time「一度も～ない」→ did + S + 原形。'),
('s','I had never seen such a beautiful view.','Never had I seen such a beautiful view.','Never I had seen such a beautiful view.','Never did I had seen such a beautiful view.','Never seen had I such a beautiful view.','完了形の倒置は had + S + 過去分詞。'),
('s','We did not know the truth until last week.','Not until last week did we know the truth.','Not until last week we knew the truth.','Until last week did we not know the truth.','Not until last week knew we the truth.','not until ～ を前に出すと主節が倒置。'),
('s','She not only speaks English but also writes it well.','Not only does she speak English, but she also writes it well.','Not only she speaks English, but she also writes it well.','Not only speaks she English, but she also writes it well.','Not only does she speaks English, but she also writes it well.','Not only + does + S + 原形。'),
# so / neither / nor
('f','"I am hungry." "So (   )."','am I','I am','do I','I do','So + be / 助動詞 + S「S もそうだ」。'),
('f','"I have finished my homework." "So (   ) Tom."','has','is','does','did','完了形への同意は has。'),
('f','He can\'t swim, and (   ) can his sister.','neither','so','either','too','否定への同意 neither + 助動詞 + S。'),
('f','I didn\'t enjoy the movie, (   ) did my wife.','nor','so','or','either','nor + 助動詞 + S「～もまた…ない」。'),
('f','"You look tired." "So (   )! I worked all night."','I am','am I','do I','I do','So I am は「本当にそうだ」（同意・確認）。So am I は「私もだ」。'),
('f','He worked hard, and so (   ) his brother.','did','was','had','does','前の動詞 worked（過去）を受ける did。'),
# 場所・方向の副詞句の倒置、補語の倒置
('f','On the hill (   ) an old castle.','stands','does stand','standing','stand','場所の副詞句が文頭 → V + S の倒置（主語は an old castle）。'),
('f','Here (   ) the bus!','comes','come','is coming to','does come','Here / There + V + 名詞主語。主語が代名詞なら Here it comes。'),
('f','Here (   ).','it comes','comes it','come it','it come','主語が代名詞のときは倒置しない：Here it comes.'),
('f','Down (   ) the rain.','came','did come','coming','come','方向の副詞が文頭 → V + S。'),
('f','Happy (   ) those who have true friends.','are','is','do','have','補語が文頭 → V + S（主語は those）。'),
('f','So kind (   ) that everyone loved her.','was she','she was','did she','she did','So + 形容詞 + V + S + that ～。'),
('f','Such (   ) his anger that he couldn\'t speak.','was','were','did','had','Such was + 名詞 + that ～「～はたいへんなもので…」。'),
('f','Among the guests (   ) a famous actor.','was','were','did','had','場所の句が文頭 → V + S。主語 a famous actor に一致。'),
# 仮定法の if 省略
('f','(   ) I known about the party, I would have joined you.','Had','If','Should','Were','If I had known → Had I known（if の省略による倒置）。'),
('f','(   ) I in your place, I would accept the offer.','Were','Was','Had','If','If I were → Were I。'),
('f','(   ) you need any help, please call me.','Should','Would','Had','Were','If you should need → Should you need。'),
('s','If it were not for water, nothing could live.','Were it not for water, nothing could live.','Were not it for water, nothing could live.','Had it not for water, nothing could live.','It were not for water, nothing could live.','If it were not for → Were it not for。'),
('s','If she had studied harder, she would have passed.','Had she studied harder, she would have passed.','Did she study harder, she would have passed.','Has she studied harder, she would have passed.','She had studied harder, she would have passed.','If S had p.p. → Had S p.p.。'),
# 強調構文
('f','It was Mary (   ) broke the window.','that','what','which','whom','It is A that ～ の強調構文。人なら who も可。'),
('f','It was in this room (   ) the meeting was held.','that','which','what','where it','副詞句を強調するときも that。'),
('f','It was not until he got home (   ) he noticed his mistake.','that','when','until','which','It is not until A that B。'),
('f','What was it (   ) you wanted to tell me?','that','what','which','it','疑問詞の強調：What is it that ～?'),
('f','Who was it (   ) called you last night?','that','what','which','where','Who was it that ～?「～したのはいったい誰か」。'),
('f','I (   ) want to see you again.','do','am','have','did to','do / does / did + 原形で動詞を強調。'),
('f','She (   ) tell the truth, but nobody believed her.','did','was','had','does','過去の強調は did + 原形。'),
('f','This is the (   ) book I have been looking for.','very','much','so','too','the very + 名詞「まさにその」。'),
('f','I have no idea (   ).','whatever','what ever','however','whenever','否定文・疑問文の後の whatever ＝ at all（まったく）。'),
('f','What (   ) do you mean?','on earth','in earth','at earth','of earth','疑問詞 + on earth / in the world「いったい」。'),
('s','Ken found the key in the garden.','It was in the garden that Ken found the key.','It was in the garden which Ken found the key.','It was the garden that Ken found the key.','It was in the garden what Ken found the key.','場所の副詞句の強調は It was in the garden that ～。'),
# 省略
('f','When (   ) young, he lived in Kyoto.','he was','he was being','being he','was he','When he was young。主節と同じ主語 + be は省略して When young とも言える。'),
('f','Fill in the form if (   ).','necessary','necessarily','need','needing','if necessary ＝ if it is necessary。'),
('f','Correct the mistakes, if (   ).','any','some','ever','much','if any「もしあれば」。'),
('f','There are few, if (   ), mistakes in this essay.','any','none','some','ever','few, if any「たとえあってもごくわずか」。'),
('f','He seldom, if (   ), goes to the movies.','ever','any','never','not','seldom, if ever「たとえあってもめったに～ない」。'),
('f','"Will he come?" "I think (   )."','so','it','that','such','I think so ＝ I think he will come。'),
('f','You can come with us if you want (   ).','to','it','so','that','代不定詞 to：if you want to (come with us)。'),
('f','Though (   ) tired, she went on working.','very','she very','being very she','was very','Though (she was) very tired の省略。'),
('s','While he was staying in London, he met her.','While staying in London, he met her.','While stayed in London, he met her.','While being stayed in London, he met her.','While he staying in London, he met her.','副詞節の S + be は省略できる。'),
# 同格・挿入
('f','The news (   ) he had won the prize surprised us.','that','which','what','of which','同格の that「～という」。'),
('f','Mr. Smith, (   ) teacher, is very kind.','our English','who our English','is our English','that our English','名詞を並べて同格（Mr. Smith ＝ our English teacher）。'),
('f','He is, (   ) I know, an honest man.','as far as','as long as','so far as to','so long','挿入句 as far as I know。'),
# 正誤
('e','Never [*I have] [heard] [such] a [strange] story.','否定語が文頭なら倒置：I have → have I。'),
('e','Not until he came home [*he realized] [that] he [had lost] [his key].','Not until ～ が文頭なら主節は倒置：he realized → did he realize。'),
('e','It was [yesterday] [*which] I [met] [her] at the station.','強調構文は that：which → that。'),
('e','Only [yesterday] [*I found] [out] [the truth].','Only + 副詞が文頭 → 倒置：I found → did I find。'),
('e','"I can\'t drive." "[*So] [can] [I]. I have [never] learned."','否定への同意は Neither can I：So → Neither。'),
('e','On the top of the hill [*stand] [an old] [church] [with] a tall tower.','主語は an old church（単数）：stand → stands。'),
('e','[*Was] I in your position, I [would] [tell] [her] the truth.','If I were の倒置は Were I：Was → Were。'),
]

NOTE = {
'summary': '倒置・強調・省略は「ふつうの語順からどうずれているか」を見抜く単元。否定語や only が文頭に出たら疑問文の語順、場所の句や補語が文頭に出たら V + S、It is ～ that は強調構文、くり返しの部分は省かれる。元の文に戻せれば意味は取れる。',
'sections': [
 ('否定語・only の前置による倒置', [
   'never / little / rarely / seldom / hardly / no sooner / not until / not only / under no circumstances / at no time / in no way が文頭 → 疑問文の語順。',
   'Only + 副詞（句・節）が文頭のときも倒置：Only then did I understand.',
   '倒置するのは主節だけ。Not until he came home の came home は普通の語順。',
 ], [('Little did he know what was waiting for him.', '何が待ち受けているか、彼は知るよしもなかった')]),
 ('So / Neither / Nor による倒置', [
   '肯定への同意：So + 助動詞 / be + S「S もそうだ」。',
   '否定への同意：Neither / Nor + 助動詞 / be + S「S もそうではない」。',
   'So + S + 助動詞 は「本当にそうだ」で、意味が違う（So I am / So it is）。',
 ], [('"I love jazz." "So do I."', '「ジャズが好きだ」「私も」')]),
 ('場所・方向の句、補語の前置', [
   '場所・方向の副詞句が文頭 → V + S（On the hill stands a castle / Down came the rain）。',
   '主語が代名詞なら倒置しない：Here it comes. ／ Here comes the bus.',
   '補語の前置：Happy are those who ～、So + 形容詞 + be + S + that、Such was ～ that。',
 ], [('Such was his joy that he burst into tears.', '彼の喜びはたいへんなもので、泣き出してしまった')]),
 ('仮定法の if の省略', [
   'If I were → Were I、If I had p.p. → Had I p.p.、If S should → Should S。',
   'Were it not for ～ ／ Had it not been for ～「～がなければ／なかったら」。',
 ], [('Should you have any questions, please ask me.', '万一質問があれば聞いてください')]),
 ('強調', [
   '強調構文 It is A that ～：A に名詞・副詞句・副詞節を置く。人なら who も可。',
   '見分け方：It is と that を取り去って完全な文が残れば強調構文。',
   '疑問詞の強調 What is it that ～?、動詞の強調 do / does / did + 原形。',
   'the very + 名詞、疑問詞 + on earth / in the world、否定 + whatever / at all。',
 ], [('It was in Kyoto that I first met her.', '私が初めて彼女に会ったのは京都だった')]),
 ('省略・同格・挿入', [
   '副詞節で主節と同じ主語 + be は省略：When young / While staying / Though tired。',
   'if necessary / if possible / if any / if ever / if anything。',
   '代不定詞 to（want to / used to）、I think so / I hope not。',
   '同格：名詞 + that 節（the fact that）、名詞 + 名詞（Mr. Smith, our teacher）。',
 ], [('There are few, if any, errors in this report.', 'この報告書には誤りがあるとしてもほとんどない')]),
],
'mistakes': [
 '「Never I have seen」×→ Never have I seen。',
 '「Only yesterday I found out」×→ Only yesterday did I find out。',
 '「Here comes it」×→ Here it comes。',
 '「It was yesterday which I met her」×→ It was yesterday that I met her。',
 '「So can\'t I」×→ Neither can I。',
],
'exam': [
 '共通テスト・私大：否定語の倒置の語順、Were / Had / Should による if の省略、強調構文と関係詞の見分け。',
 '東大・京大・一橋：長文中の倒置文を元の語順に戻して和訳する。主語を取り違えない。',
 '英作文：Not until ～、It is ～ that で強調を自然に表せると表現の幅が広がる。',
],
}
