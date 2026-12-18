import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'pack_storage_io.dart'
    if (dart.library.js_interop) 'pack_storage_web.dart'
    as platform;

/// オフライン検索のデータを置く場所と、ダウンロード。
///
/// Web はブラウザのキャッシュ（Cache Storage）、アプリは端末の中のファイルに置く。
/// どちらも、そのアプリ（サイト）だけが読める場所で、ほかのデータとはまざらない
abstract class PackStorage {
  /// この端末に合ったもの
  factory PackStorage() => platform.createPackStorage();

  /// 置いてあるファイル（なければ null）
  Future<Uint8List?> read(String name);

  Future<void> write(String name, Uint8List bytes);

  /// 置いてあるファイルの大きさ（なければ null）
  Future<int?> size(String name);

  /// すべて消す
  Future<void> clear();

  /// [url] から取ってくる。[progress] は受けとったバイト数と全体（わからなければ null）
  Future<Uint8List> download(
    String url, {
    void Function(int got, int? total)? progress,
  });

  /// gzip を展開して UTF-8 の文字にする
  Future<String> gunzipText(Uint8List bytes);
}

/// テスト用：メモリの中に置く（gzip は展開せず、そのまま文字として読む）
class MemoryPackStorage implements PackStorage {
  MemoryPackStorage({this.remote = const {}});

  /// ダウンロードできるもの（URL の最後の名前 → 中身）
  final Map<String, Uint8List> remote;
  final Map<String, Uint8List> files = {};

  /// ダウンロードした名前（テストでたしかめる）
  final List<String> downloaded = [];

  @override
  Future<Uint8List?> read(String name) async => files[name];

  @override
  Future<void> write(String name, Uint8List bytes) async => files[name] = bytes;

  @override
  Future<int?> size(String name) async => files[name]?.length;

  @override
  Future<void> clear() async => files.clear();

  @override
  Future<Uint8List> download(
    String url, {
    void Function(int got, int? total)? progress,
  }) async {
    final name = url.split('/').last;
    final b = remote[name];
    if (b == null) throw StateError('not found: $url');
    downloaded.add(name);
    progress?.call(b.length, b.length);
    return b;
  }

  @override
  Future<String> gunzipText(Uint8List bytes) async => utf8.decode(bytes);
}
