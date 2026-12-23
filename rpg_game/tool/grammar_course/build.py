"""入試文法（単元ごとの問題セットと授業プリント）を作る。

units/<単元>.py に、問題（Q）とプリント（NOTE）を書く。このスクリプトは
- assets/questions/english/english_gx_<単元>.json（問題セット）
- lib/src/study/grammar_course_data.dart（単元の一覧とプリント）
を作る。そのあと tool/curriculum/assign.py と tool/generated_index.dart を動かす。

問題の書き方：
  ('f', 英文（空所は (   )）, 正解, 誤1, 誤2, 誤3, 解説)   空所補充
  ('s', 英文, 正解の英文, 誤1, 誤2, 誤3, 解説)               ほぼ同じ意味の文
  ('e', 英文（4か所を [ ] で囲み、誤りに * ）, 解説)        正誤問題

使い方: python3 tool/grammar_course/build.py
"""
import json
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]
UNITS = pathlib.Path(__file__).parent / 'units'
QDIR = ROOT / 'assets' / 'questions' / 'english'
DART = ROOT / 'lib' / 'src' / 'study' / 'grammar_course_data.dart'
MAP = ROOT / 'tool' / 'curriculum' / 'map.txt'

# 授業の順番（ファイルがある単元だけ使う）
ORDER = ['tense', 'aux', 'subj', 'voice', 'inf', 'ger', 'part', 'rel', 'conj', 'comp',
         'neg', 'special', 'noun', 'pron', 'adj', 'prep', 'verb', 'pattern', 'agree', 'mixed']
MARKS = '①②③④'


def build_question(set_id, i, item, unit):
    kind = item[0]
    q = {'id': f'{set_id}_{i + 1:03d}', 'unit': unit, 'unitLocked': True, 'category': 'usage'}
    if kind == 'e':
        _, s, expl = item
        parts = re.findall(r'\[(.*?)\]', s)
        assert len(parts) == 4 and sum(p.startswith('*') for p in parts) == 1, s
        it = iter(range(4))
        sent = re.sub(r'\[(.*?)\]', lambda m: f'{MARKS[next(it)]}［{m.group(1).lstrip("*")}］', s)
        q.update({'prompt': '［ ］の部分のうち、誤りを含むものは？', 'sentence': sent,
                  'choices': [f'{MARKS[k]} {p.lstrip("*")}' for k, p in enumerate(parts)],
                  'answerIndex': [k for k, p in enumerate(parts) if p.startswith('*')][0],
                  'explanation': expl})
        return q
    _, sent, ok, w1, w2, w3, expl = item
    k = (i * 7 + len(set_id)) % 4
    wrong = [w1, w2, w3]
    choices = wrong[:k] + [ok] + wrong[k:]
    assert len(set(choices)) == 4, item
    prompt = '(   ) に入る最も適切なものは？' if kind == 'f' else 'ほぼ同じ意味を表す英文は？'
    if kind == 'f':
        assert '(   )' in sent, sent
    q.update({'prompt': prompt, 'sentence': sent, 'choices': choices, 'answerIndex': k, 'explanation': expl})
    return q


def dart_str(s):
    return "'" + s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$').replace('\n', '\\n') + "'"


def main():
    # ほかの問題セットと同じ問題（問題文・本文・正解が同じ）にならないように
    others = {}
    for f in QDIR.glob('*.json'):
        if f.stem.startswith('english_gx_'):
            continue
        for q in json.loads(f.read_text(encoding='utf-8')).get('questions', []):
            ch = q.get('choices') or ['']
            others[(q['prompt'], q.get('sentence', ''), ch[q.get('answerIndex', 0)] if q.get('answerIndex', 0) < len(ch) else '')] = q['id']
    dup = []
    units = []
    for key in ORDER:
        f = UNITS / f'{key}.py'
        if not f.exists():
            continue
        ns = {}
        exec(f.read_text(encoding='utf-8'), ns)
        set_id = f'english_gx_{key}'
        qs = [build_question(set_id, i, it, ns['UNIT']) for i, it in enumerate(ns['Q'])]
        for q in qs:
            k = (q['prompt'], q.get('sentence', ''), q['choices'][q['answerIndex']])
            if k in others:
                dup.append(f"{q['id']} = {others[k]}: {q.get('sentence', '')}")
            others[k] = q['id']  # 入試文法の単元どうしの重なりも見る
        seen = set()
        for q in qs:
            k = (q['prompt'], q.get('sentence', ''))
            assert k not in seen, k
            seen.add(k)
        data = {'setId': set_id, 'worldId': 'english', 'origin': 'original', 'version': 1, 'questions': qs}
        (QDIR / f'{set_id}.json').write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        units.append((key, ns['TITLE'], set_id, len(qs), ns['NOTE']))
        print(f'{set_id}: {len(qs)} 問')

    if dup:
        raise SystemExit('ほかのセットと同じ問題があります:\n' + '\n'.join(dup))

    # 学習体系の対応表（map.txt）に、まだない問題セットを書き足す
    lines = MAP.read_text(encoding='utf-8')
    add = [f'{set_id} english english.eng.grammar.tense' for _, _, set_id, _, _ in units
           if not re.search(rf'^{set_id} ', lines, re.M)]
    if add:
        MAP.write_text(lines.rstrip('\n') + '\n' + '\n'.join(add) + '\n', encoding='utf-8')

    out = ['// tool/grammar_course/build.py が作るファイル。手で直さない。', '',
           "import 'grammar_course.dart';", '',
           '/// 入試文法の単元（授業の順）', 'const grammarCourseUnits = <GrammarUnit>[']
    for key, title, set_id, n, note in units:
        out.append('  GrammarUnit(')
        out.append(f'    key: {dart_str(key)},')
        out.append(f'    title: {dart_str(title)},')
        out.append(f'    setId: {dart_str(set_id)},')
        out.append(f'    questionCount: {n},')
        out.append(f'    summary: {dart_str(note["summary"])},')
        out.append('    sections: [')
        for h, points, examples in note['sections']:
            out.append('      GrammarNoteSection(')
            out.append(f'        heading: {dart_str(h)},')
            out.append('        points: [' + ', '.join(dart_str(p) for p in points) + '],')
            out.append('        examples: [' + ', '.join(f'({dart_str(e)}, {dart_str(j)})' for e, j in examples) + '],')
            out.append('      ),')
        out.append('    ],')
        out.append('    mistakes: [' + ', '.join(dart_str(m) for m in note['mistakes']) + '],')
        out.append('    examTips: [' + ', '.join(dart_str(m) for m in note['exam']) + '],')
        out.append('  ),')
    out.append('];')
    DART.write_text('\n'.join(out) + '\n', encoding='utf-8')
    print(f'{DART.name}: {len(units)} 単元')


if __name__ == '__main__':
    main()
