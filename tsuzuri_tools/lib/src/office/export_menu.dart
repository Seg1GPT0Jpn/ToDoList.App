import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'save_file.dart';

/// 書き出し方の1つ
class ExportOption {
  const ExportOption(this.label, this.hint, this.icon, this.ext, this.build);
  final String label;
  final String hint;
  final IconData icon;
  final String ext;
  final Uint8List Function() build;

  static ExportOption text(
    String label,
    String hint,
    String ext,
    String Function() text,
  ) => ExportOption(
    label,
    hint,
    Icons.text_snippet_outlined,
    ext,
    () => Uint8List.fromList(utf8.encode(text())),
  );
}

/// 書き出しのメニューを出す（[copyText] があれば「文字をコピー」も出す）
Future<void> showExportMenu(
  BuildContext context, {
  required String title,
  required List<ExportOption> options,
  String Function()? copyText,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final picked = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text('書き出す', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('スマホでは、保存先や送り先のアプリを選べます'),
          ),
          for (final o in options)
            ListTile(
              key: ValueKey('export-${o.ext}'),
              leading: Icon(o.icon),
              title: Text(o.label),
              subtitle: Text(o.hint),
              onTap: () => Navigator.pop(ctx, o),
            ),
          if (copyText != null)
            ListTile(
              key: const ValueKey('export-copy'),
              leading: const Icon(Icons.copy),
              title: const Text('文字だけをコピー'),
              subtitle: const Text('メールやメッセージにはりつけるとき'),
              onTap: () => Navigator.pop(ctx, 'copy'),
            ),
        ],
      ),
    ),
  );
  if (picked == null) return;
  if (picked == 'copy') {
    await Clipboard.setData(ClipboardData(text: copyText!()));
    messenger.showSnackBar(const SnackBar(content: Text('コピーしました')));
    return;
  }
  final o = picked as ExportOption;
  try {
    final ok = await exportFile(
      o.build(),
      safeFileName(title, o.ext),
      mimeOf[o.ext] ?? 'application/octet-stream',
    );
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text('書き出せませんでした')));
    }
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('書き出せませんでした')));
  }
}

/// 少し待ってからまとめて保存する（打つたびに保存しない）
class Debouncer {
  Debouncer(this.action, {this.delay = const Duration(milliseconds: 600)});
  final Future<void> Function() action;
  final Duration delay;
  Timer? _t;

  void call() {
    _t?.cancel();
    _t = Timer(delay, () => unawaited(action()));
  }

  /// 待っている保存を今すぐする
  Future<void> flush() async {
    if (_t?.isActive ?? false) {
      _t!.cancel();
      await action();
    }
  }
}
