import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';
import 'package:tsuzuri_tools/tsuzuri_tools.dart' show exportFile;

import '../app/services.dart';
import '../app/theme.dart';
import '../art/paper.dart';
import 'study_quiz_screen.dart';
import 'weak_test.dart';
import 'weak_test_pdf.dart' deferred as wpdf;

/// 苦手克服小テスト。苦手な単元を選んで、
/// ・アプリで解く（敵なし。単語帳と同じく選択肢・入力で答える）
/// ・紙のテスト（PDF。問題と解答・解説）
/// のどちらかで解く。
class WeakTestScreen extends StatefulWidget {
  const WeakTestScreen({super.key});

  @override
  State<WeakTestScreen> createState() => _WeakTestScreenState();
}

class _WeakTestScreenState extends State<WeakTestScreen> {
  late final RpgServices _services = RpgServices.of(context);
  String? _subject;
  int _count = 10;
  final Set<String> _picked = {};
  bool _busy = false;

  static const _subjects = {
    null: 'すべて',
    'english': '英語',
    'math': '数学',
    'science': '理科',
    'social': '社会',
    'japanese': '国語',
  };

  List<NodeProgress> get _weak =>
      WeakTest.weakUnits(_services.meta.record, subject: _subject, limit: 8);

  List<String> _units(List<NodeProgress> weak) => _picked.isEmpty
      ? [for (final p in weak.take(3)) p.node.id]
      : [
          for (final p in weak)
            if (_picked.contains(p.node.id)) p.node.id,
        ];

  Future<void> _start(List<NodeProgress> weak, {required bool paper}) async {
    final units = _units(weak);
    if (units.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final qs = await WeakTest.pick(
        source: _services.questions,
        record: _services.meta.record,
        units: units,
        n: _count,
        paper: paper,
      );
      if (!mounted) return;
      if (qs.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('この単元の問題が見つかりませんでした')));
        return;
      }
      final names = [for (final u in units) Curriculum.node(u).name];
      if (paper) {
        await wpdf.loadLibrary();
        final bytes = await wpdf.weakTestPdf(
          title: '苦手克服小テスト',
          units: names,
          questions: qs,
          date: DateTime.now(),
        );
        final now = DateTime.now();
        await exportFile(
          bytes,
          '苦手克服小テスト_${now.month}${now.day.toString().padLeft(2, '0')}.pdf',
          'application/pdf',
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => StudyQuizScreen(
            title: '苦手克服小テスト',
            subject: qs.first.unit?.split('.').first ?? 'english',
            questions: qs,
            limit: qs.length,
          ),
        ),
      );
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final weak = _weak;
    final units = _units(weak);
    return Scaffold(
      appBar: AppBar(title: Text('苦手克服小テスト', style: serif(18))),
      body: NotebookPaper(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(44, 16, 16, 24),
          children: [
            const Text(
              'これまでの答えから、正答率の低い単元を見つけて小テストを作ります。'
              'まちがえた問題・まだ解いていない問題を中心に出します。',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                for (final e in _subjects.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _subject == e.key,
                    onSelected: (_) => setState(() {
                      _subject = e.key;
                      _picked.clear();
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (weak.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'まだ苦手な単元は見つかっていません。'
                    '1つの単元で5問以上解くと、正答率から苦手が分かるようになります。',
                  ),
                ),
              )
            else ...[
              Text('苦手な単元（選ばなければ上の3つ）', style: serif(15)),
              for (final p in weak)
                CheckboxListTile(
                  dense: true,
                  value: units.contains(p.node.id),
                  onChanged: (v) => setState(() {
                    if (_picked.isEmpty) _picked.addAll(units);
                    v == true
                        ? _picked.add(p.node.id)
                        : _picked.remove(p.node.id);
                  }),
                  title: Text(p.node.name),
                  subtitle: Text(
                    '${Curriculum.breadcrumb(p.node.id)}\n'
                    '正答率 ${p.accuracy}%（${p.attempts}回）',
                  ),
                  isThreeLine: true,
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('問題数'),
                  const SizedBox(width: 12),
                  for (final n in const [10, 20, 30])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text('$n問'),
                        selected: _count == n,
                        onSelected: (_) => setState(() => _count = n),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy || units.isEmpty
                    ? null
                    : () => _start(weak, paper: false),
                icon: const Icon(Icons.edit_note),
                label: const Text('アプリで解く（敵なし・選択肢と記述）'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy || units.isEmpty
                    ? null
                    : () => _start(weak, paper: true),
                icon: const Icon(Icons.print_outlined),
                label: const Text('紙のテストにする（PDF・解答つき）'),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
