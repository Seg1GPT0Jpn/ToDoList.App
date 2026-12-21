import 'package:flutter/material.dart';
import 'package:rpg_game/rpg_game.dart';

import '../app/theme.dart';
import 'vocab_session_screen.dart';
import 'vocab_store.dart';

/// 途中で終わった練習の続きと、前回の練習でまちがえた単語（単語帳ごと）。
/// 「続きから」で保存したところから再開し、「復習する」でまちがえた単語だけをもう一度やる
class ResumeCard extends StatelessWidget {
  const ResumeCard({
    super.key,
    required this.store,
    required this.books,
    required this.onChanged,
  });

  final VocabStore store;
  final List<VocabBook> books;

  /// 再開した練習から戻ったとき・続きを消したとき
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final items = [
      for (final b in books)
        if (store.paused(b.id) case final p?) (b, p),
    ];
    final missed = [
      for (final b in books)
        if (store.lastMissed(b.id) case final m?) (b, m),
    ];
    if (items.isEmpty && missed.isEmpty) return const SizedBox.shrink();
    return Card(
      key: const ValueKey('vocab-resume'),
      color: TsuzuriColors.tint(0xFFE3F2FD),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (items.isNotEmpty) Text('前回の続き（途中で保存したところ）', style: serif(17)),
            for (final (b, p) in items) ...[
              const SizedBox(height: 6),
              Text(
                '「${p.title}」の残り ${p.tasks.length}問',
                style: TextStyle(color: TsuzuriColors.inkSoft),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  FilledButton.icon(
                    key: ValueKey('vocab-resume-go-${b.id}'),
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => VocabSessionScreen(
                            store: store,
                            book: b,
                            title: p.title,
                            tasks: p.tasks,
                            resumable: true,
                          ),
                        ),
                      );
                      onChanged();
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('続きから'),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    key: ValueKey('vocab-resume-drop-${b.id}'),
                    onPressed: () async {
                      await store.clearPaused(b.id);
                      onChanged();
                    },
                    child: const Text('やめる'),
                  ),
                ],
              ),
            ],
            if (missed.isNotEmpty) ...[
              if (items.isNotEmpty) const Divider(height: 20),
              Text('前回まちがえた${missed.first.$1.noun}', style: serif(17)),
              for (final (b, m) in missed) ...[
                const SizedBox(height: 6),
                Text(
                  '${books.length > 1 ? '「${b.title}」で' : ''}前回の練習でまちがえた ${m.length}${b.unit}'
                  '：${m.take(4).map((t) => b.card(t.cardId)?.term ?? '').join('・')}${m.length > 4 ? ' ほか' : ''}',
                  style: TextStyle(color: TsuzuriColors.inkSoft),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    FilledButton.icon(
                      key: ValueKey('vocab-missed-go-${b.id}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: TsuzuriColors.wrong,
                      ),
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => VocabSessionScreen(
                              store: store,
                              book: b,
                              title: '前回まちがえた${b.noun}',
                              tasks: m,
                            ),
                          ),
                        );
                        onChanged();
                      },
                      icon: const Icon(Icons.replay),
                      label: const Text('復習する'),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      key: ValueKey('vocab-missed-drop-${b.id}'),
                      onPressed: () async {
                        await store.clearMissed(b.id);
                        onChanged();
                      },
                      child: const Text('消す'),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
