import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// 設定の「ネットがなくても全部使えるようにする」（Web 版）。
///
/// 問題・単語帳・教材・模試・音などのファイルを、いま全部読んでおく。読んだファイルは
/// Service Worker（sw.js）が端末に残すので、そのあとはネットがなくても全部の画面で使える。
/// ふだんは使うときに読むので軽い。アプリ版（Android）は最初から全部入っている
class OfflineAllTile extends StatefulWidget {
  const OfflineAllTile({super.key, this.client});

  final http.Client? client;

  static const doneKey = 'offline_all_done';

  @override
  State<OfflineAllTile> createState() => _OfflineAllTileState();
}

class _OfflineAllTileState extends State<OfflineAllTile> {
  bool _done = false;
  bool _busy = false;
  bool _stop = false;
  int _got = 0;
  int _total = 0;
  int _failed = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() => _done = p.getBool(OfflineAllTile.doneKey) ?? false);
      }
    });
  }

  Future<void> _run() async {
    final keys = (await AssetManifest.loadFromAssetBundle(rootBundle))
        .listAssets();
    final client = widget.client ?? http.Client();
    setState(() {
      _busy = true;
      _stop = false;
      _got = 0;
      _failed = 0;
      _total = keys.length;
    });
    // 3つずつ読む
    for (var i = 0; i < keys.length && !_stop; i += 3) {
      await Future.wait([
        for (final k in keys.skip(i).take(3))
          () async {
            try {
              final r = await client.get(
                Uri.base.resolveUri(Uri(path: 'assets/$k')),
              );
              if (r.statusCode != 200) _failed++;
            } catch (_) {
              _failed++;
            }
            if (mounted) setState(() => _got++);
          }(),
      ]);
    }
    final ok = !_stop && _failed == 0;
    if (ok) {
      final p = await SharedPreferences.getInstance();
      await p.setBool(OfflineAllTile.doneKey, true);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _done = ok || _done;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _stop
              ? 'とちゅうでやめました（読んだ分は残っています）'
              : _failed == 0
              ? 'ネットがなくても全部使えるようになりました'
              : '$_failed個のファイルを読めませんでした。ネットにつながる場所で、もう一度ためしてください',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) {
      return const ListTile(
        leading: Icon(Icons.offline_pin_outlined),
        title: Text('ネットがなくても使える'),
        subtitle: Text('アプリ版は、問題・単語帳・教材が最初から全部入っています（オンライン対戦・同期などはネットが必要）'),
      );
    }
    return ListTile(
      key: const ValueKey('settings-offline-all'),
      leading: Icon(
        _done ? Icons.offline_pin : Icons.download_for_offline_outlined,
      ),
      title: const Text('ネットがなくても全部使えるようにする'),
      subtitle: _busy
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: _total == 0 ? null : _got / _total,
                ),
                const SizedBox(height: 2),
                Text('$_got / $_total'),
              ],
            )
          : Text(
              _done
                  ? 'すみ。問題・単語帳・教材・模試がネットなしで使えます（新しい問題はつながったときに入ります）'
                  : '問題・単語帳・教材・模試などを、いま全部読んでおきます（約100MB。Wi-Fi のときがおすすめ）。'
                        'ふだんは使うときに読むので軽いままです',
            ),
      trailing: _busy
          ? TextButton(
              onPressed: () => setState(() => _stop = true),
              child: const Text('やめる'),
            )
          : const Icon(Icons.chevron_right),
      onTap: _busy ? null : _run,
    );
  }
}
