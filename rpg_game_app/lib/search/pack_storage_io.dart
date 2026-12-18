import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'pack_storage.dart';

PackStorage createPackStorage() => _IoPackStorage();

/// アプリ：端末の中の、このアプリだけのフォルダに置く
class _IoPackStorage implements PackStorage {
  Directory? _dir;

  Future<Directory> _folder() async {
    final d = _dir;
    if (d != null) return d;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/offline_search');
    await dir.create(recursive: true);
    return _dir = dir;
  }

  Future<File> _file(String name) async =>
      File('${(await _folder()).path}/${name.replaceAll('/', '_')}');

  @override
  Future<Uint8List?> read(String name) async {
    final f = await _file(name);
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    final f = await _file(name);
    // 途中で止まっても壊れたファイルが残らないように、書いてから名前を変える
    final tmp = File('${f.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
  }

  @override
  Future<int?> size(String name) async {
    final f = await _file(name);
    return await f.exists() ? f.length() : null;
  }

  @override
  Future<void> clear() async {
    final d = await _folder();
    if (await d.exists()) await d.delete(recursive: true);
    _dir = null;
  }

  @override
  Future<Uint8List> download(
    String url, {
    void Function(int got, int? total)? progress,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}', uri: Uri.parse(url));
      }
      final total = res.contentLength >= 0 ? res.contentLength : null;
      final out = BytesBuilder(copy: false);
      await for (final chunk in res) {
        out.add(chunk);
        progress?.call(out.length, total);
      }
      return out.takeBytes();
    } finally {
      client.close();
    }
  }

  @override
  Future<String> gunzipText(Uint8List bytes) async =>
      utf8.decode(gzip.decode(bytes));
}
