import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// つづりの雨雲レーダー・地震の地図で使う、Google マップの部品（Web 版）。
/// ホームを軽くするため、つづりを開いたときにはじめて読みこむ。
const _src =
    'https://maps.googleapis.com/maps/api/js?key=AIzaSyCxG4PlVOnzoZwbqa3kVodmZRt-bCLbC88';

Future<void> loadMapsScript() async {
  if (web.document.querySelector('script[data-tsuzuri-maps]') != null) return;
  final done = Completer<void>();
  final s = web.document.createElement('script') as web.HTMLScriptElement
    ..src = _src
    ..async = true
    ..setAttribute('data-tsuzuri-maps', '1');
  s.onload = ((web.Event _) => done.complete()).toJS;
  s.onerror = ((web.Event _) => done.complete()).toJS;
  web.document.head!.append(s);
  // 地図が読めなくても、ほかの画面は使えるようにする
  await done.future.timeout(const Duration(seconds: 8), onTimeout: () {});
}
