import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'tile_store.dart';

TileStore createTileStore() => _CacheTileStore();

/// ブラウザの Cache Storage に置く（そのサイトだけが読める場所）
class _CacheTileStore implements TileStore {
  static String _name(bool area) =>
      area ? 'tsuzuri-map-area' : 'tsuzuri-map-seen';
  static String _url(String key) => 'https://tiles.tsuzuri.local/$key';

  Future<web.Cache> _open(bool area) =>
      web.window.caches.open(_name(area)).toDart;

  @override
  Future<Uint8List?> get(String key) async {
    for (final area in const [true, false]) {
      try {
        final c = await _open(area);
        final r = await c.match(_url(key).toJS).toDart;
        if (r == null) continue;
        final buf = await (r).arrayBuffer().toDart;
        return buf.toDart.asUint8List();
      } catch (_) {}
    }
    return null;
  }

  @override
  Future<void> put(String key, Uint8List bytes, {required bool area}) async {
    try {
      final c = await _open(area);
      await c.put(_url(key).toJS, web.Response(bytes.toJS)).toDart;
    } catch (_) {}
  }

  @override
  Future<void> remove(String key, {required bool area}) async {
    try {
      final c = await _open(area);
      await c.delete(_url(key).toJS).toDart;
    } catch (_) {}
  }

  @override
  Future<void> clear({required bool area}) async {
    try {
      await web.window.caches.delete(_name(area)).toDart;
    } catch (_) {}
  }
}
