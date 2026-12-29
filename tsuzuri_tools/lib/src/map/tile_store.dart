import 'dart:typed_data';

import 'tile_store_io.dart'
    if (dart.library.js_interop) 'tile_store_web.dart'
    as impl;

/// 地図の画像（タイル）を端末に置く場所。
///
/// [area] は「この範囲を保存」でダウンロードしたもの（消すまで残る）、
/// そうでないものは見たときにためておくもの（たまりすぎたら消す）。
abstract class TileStore {
  static TileStore? _shared;

  /// アプリの中で1つ（テストでは差しかえる）
  static TileStore get shared => _shared ??= impl.createTileStore();
  static set shared(TileStore s) => _shared = s;

  Future<Uint8List?> get(String key);
  Future<void> put(String key, Uint8List bytes, {required bool area});
  Future<void> remove(String key, {required bool area});
  Future<void> clear({required bool area});
}

/// メモリに置く（テスト用・保存できない端末用）
class MemoryTileStore implements TileStore {
  final Map<String, Uint8List> area = {};
  final Map<String, Uint8List> seen = {};

  @override
  Future<Uint8List?> get(String key) async => area[key] ?? seen[key];

  @override
  Future<void> put(String key, Uint8List bytes, {required bool area}) async =>
      (area ? this.area : seen)[key] = bytes;

  @override
  Future<void> remove(String key, {required bool area}) async =>
      (area ? this.area : seen).remove(key);

  @override
  Future<void> clear({required bool area}) async =>
      (area ? this.area : seen).clear();
}
