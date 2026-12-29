import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'tile_store.dart';

TileStore createTileStore() => _FileTileStore();

class _FileTileStore implements TileStore {
  Future<Directory>? _root;

  Future<Directory> _dir() => _root ??= getApplicationSupportDirectory().then(
    (d) => Directory('${d.path}/map_tiles'),
  );

  Future<File> _file(String key, bool area) async =>
      File('${(await _dir()).path}/${area ? 'area' : 'seen'}/$key');

  @override
  Future<Uint8List?> get(String key) async {
    for (final area in const [true, false]) {
      try {
        final f = await _file(key, area);
        if (await f.exists()) return await f.readAsBytes();
      } catch (_) {}
    }
    return null;
  }

  @override
  Future<void> put(String key, Uint8List bytes, {required bool area}) async {
    try {
      final f = await _file(key, area);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: false);
    } catch (_) {}
  }

  @override
  Future<void> remove(String key, {required bool area}) async {
    try {
      final f = await _file(key, area);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  @override
  Future<void> clear({required bool area}) async {
    try {
      final d = Directory('${(await _dir()).path}/${area ? 'area' : 'seen'}');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
  }
}
