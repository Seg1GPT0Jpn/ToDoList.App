import 'package:rpg_game/rpg_game.dart';

import '../search/offline_pack.dart';
import '../search/pack_storage.dart';

/// 単語の「くわしい意味」に使う英和辞典（EJDict-hand、パブリックドメイン）を読みこむ。
///
/// オフライン検索と同じファイル `ejdict-00.tsv.gz`（約2MB）を使う。オフライン検索のデータを
/// 入れてあればそれを読み、なければ、そのファイルだけをダウンロードして端末に置く（1回だけ）
abstract final class WordDictLoader {
  static const file = 'ejdict-00.tsv.gz';

  /// テストで差しかえる
  static PackStorage Function() storageFactory = PackStorage.new;
  static List<String> bases = OfflinePack.defaultBases;

  static WordDictionary? _dict;
  static Future<WordDictionary?>? _loading;

  /// 読みこみずみの辞書（まだなら null）
  static WordDictionary? get loaded => _dict;

  /// テスト用：辞書をそのまま置く（null で消す）
  static void debugSet(WordDictionary? d) {
    _dict = d;
    _loading = null;
  }

  /// 端末に置いてあれば読みこむ（なければ null。ダウンロードはしない）
  static Future<WordDictionary?> fromDevice() {
    final d = _dict;
    if (d != null) return Future.value(d);
    return _loading ??= _read().then((v) {
      _dict = v;
      if (v == null) _loading = null;
      return v;
    });
  }

  static Future<WordDictionary?> _read() async {
    try {
      final s = storageFactory();
      final b = await s.read(file);
      if (b == null) return null;
      return WordDictionary.fromText(await s.gunzipText(b));
    } catch (_) {
      return null;
    }
  }

  /// ダウンロードして端末に置き、読みこむ。つながらなければ例外
  static Future<WordDictionary> download({
    void Function(int got, int? total)? progress,
  }) async {
    final s = storageFactory();
    Object? last;
    for (final base in bases) {
      try {
        final bytes = await s.download('$base$file', progress: progress);
        final d = WordDictionary.fromText(await s.gunzipText(bytes));
        if (d.length == 0) throw StateError('empty dictionary');
        await s.write(file, bytes);
        _dict = d;
        _loading = null;
        return d;
      } catch (e) {
        last = e;
      }
    }
    throw last ?? StateError('download failed');
  }
}
