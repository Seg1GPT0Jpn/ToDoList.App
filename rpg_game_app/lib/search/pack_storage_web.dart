import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'pack_storage.dart';

PackStorage createPackStorage() => _WebPackStorage();

/// Web：ブラウザのキャッシュ（Cache Storage）に置く。オフラインでも読める
class _WebPackStorage implements PackStorage {
  static const _cacheName = 'tsuzuri-offline-search-v1';

  /// キャッシュの中で使う名前（このサイトの中のパスの形にする）
  static String _key(String name) => '/offline-search/$name';

  Future<web.Cache> _cache() => web.window.caches.open(_cacheName).toDart;

  @override
  Future<Uint8List?> read(String name) async {
    final c = await _cache();
    final r = await c.match(_key(name).toJS).toDart;
    if (r == null) return null;
    final buf = await r.arrayBuffer().toDart;
    return buf.toDart.asUint8List();
  }

  @override
  Future<void> write(String name, Uint8List bytes) async {
    final c = await _cache();
    await c
        .put(
          _key(name).toJS,
          web.Response(
            bytes.toJS,
            web.ResponseInit(
              headers:
                  {'Content-Length': '${bytes.length}'}.jsify()!
                      as web.HeadersInit,
            ),
          ),
        )
        .toDart;
  }

  @override
  Future<int?> size(String name) async {
    final c = await _cache();
    final r = await c.match(_key(name).toJS).toDart;
    if (r == null) return null;
    final h = r.headers.get('Content-Length');
    return h == null ? (await read(name))?.length : int.tryParse(h);
  }

  @override
  Future<void> clear() async {
    await web.window.caches.delete(_cacheName).toDart;
  }

  @override
  Future<Uint8List> download(
    String url, {
    void Function(int got, int? total)? progress,
  }) {
    final done = Completer<Uint8List>();
    final xhr = web.XMLHttpRequest()
      ..open('GET', url)
      ..responseType = 'arraybuffer';
    xhr.onprogress = (web.ProgressEvent e) {
      progress?.call(e.loaded, e.lengthComputable ? e.total : null);
    }.toJS;
    xhr.onload = (web.Event _) {
      if (xhr.status == 200) {
        final buf = xhr.response as JSArrayBuffer;
        done.complete(buf.toDart.asUint8List());
      } else {
        done.completeError(StateError('HTTP ${xhr.status}: $url'));
      }
    }.toJS;
    xhr.onerror = (web.Event _) {
      done.completeError(StateError('network error: $url'));
    }.toJS;
    xhr.send();
    return done.future;
  }

  @override
  Future<String> gunzipText(Uint8List bytes) async {
    // ブラウザの展開（速い）を使う
    final ds = web.DecompressionStream('gzip');
    final blob = web.Blob([bytes.toJS].toJS);
    final stream = blob.stream().pipeThrough(
      web.ReadableWritablePair(readable: ds.readable, writable: ds.writable),
    );
    final buf = await web.Response(stream).arrayBuffer().toDart;
    return web.TextDecoder().decode(buf);
  }
}
