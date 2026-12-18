import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:rpg_game/rpg_game.dart';

import 'pack_storage.dart';

/// オフライン検索のデータの1ファイル
class PackFile {
  const PackFile({
    required this.name,
    required this.kind,
    required this.bytes,
    this.bucket,
  });

  final String name;

  /// wiki（百科事典の基本）・wikt（辞書）・dict（英和辞典）・more（すべての記事）
  final String kind;

  /// ダウンロードする大きさ（gzip のまま）
  final int bytes;

  /// すべての記事のデータの、見出しのファイルの番号
  final int? bucket;

  factory PackFile.fromJson(Map<String, dynamic> j) => PackFile(
    name: j['name'] as String,
    kind: j['kind'] as String,
    bytes: (j['bytes'] as num).toInt(),
    bucket: (j['bucket'] as num?)?.toInt(),
  );
}

/// データの一覧（manifest.json）
class PackManifest {
  const PackManifest({
    required this.version,
    required this.built,
    required this.basic,
    required this.full,
    required this.counts,
    required this.sources,
  });

  final int version;
  final String built;

  /// 基本（百科事典の人気の記事・辞書・英和辞典）
  final List<PackFile> basic;

  /// すべての記事（見出しと1文）
  final List<PackFile> full;
  final Map<String, int> counts;

  /// データの出どころ（ライセンスの表示）
  final List<String> sources;

  int get basicBytes => basic.fold(0, (a, f) => a + f.bytes);
  int get fullBytes => full.fold(0, (a, f) => a + f.bytes);

  factory PackManifest.fromJson(Map<String, dynamic> j) {
    List<PackFile> files(String k) => [
      for (final f in (j[k] as List? ?? const []))
        PackFile.fromJson(f as Map<String, dynamic>),
    ];
    return PackManifest(
      version: (j['version'] as num).toInt(),
      built: '${j['built'] ?? ''}',
      basic: files('basic'),
      full: files('full'),
      counts: {
        for (final e in (j['counts'] as Map? ?? const {}).entries)
          '${e.key}': (e.value as num).toInt(),
      },
      sources: [for (final s in (j['sources'] as List? ?? const [])) '$s'],
    );
  }
}

/// ダウンロードのようす
class PackProgress {
  const PackProgress(this.done, this.total, this.file);
  final int done;
  final int total;
  final String file;
  double get rate => total == 0 ? 0 : (done / total).clamp(0, 1);
}

/// オフライン検索のデータ：ダウンロード・保存・読みこみ
class OfflinePack {
  OfflinePack({PackStorage? storage, List<String>? bases})
    : storage = storage ?? PackStorage(),
      bases = bases ?? defaultBases;

  final PackStorage storage;
  final List<String> bases;

  /// データの置き場所（つながるところから、順に試す）。リポジトリの公開ファイルを CDN から配る
  static const defaultBases = [
    'https://cdn.jsdelivr.net/gh/Seg1GPT0Jpn/ToDoList.App@claude/gallant-tesla-kvdjs2/offline_search/v1/',
    'https://raw.githubusercontent.com/Seg1GPT0Jpn/ToDoList.App/claude/gallant-tesla-kvdjs2/offline_search/v1/',
  ];

  static const _manifest = 'manifest.json';

  /// アプリを開いているあいだは、読みこんだデータを使いまわす
  static OfflineIndex? _loaded;
  static Future<OfflineIndex?>? _loading;

  /// 読みこみ直す（データを入れなおしたとき）
  static void forget() {
    _loaded = null;
    _loading = null;
  }

  /// 端末にあるデータの一覧（まだなければ null）
  Future<PackManifest?> localManifest() async {
    final b = await storage.read(_manifest);
    if (b == null) return null;
    try {
      return PackManifest.fromJson(
        jsonDecode(utf8.decode(b)) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List> _fetch(
    String name, {
    void Function(int got, int? total)? progress,
  }) async {
    Object? last;
    for (final base in bases) {
      try {
        return await storage.download('$base$name', progress: progress);
      } catch (e) {
        last = e;
      }
    }
    throw last ?? StateError('download failed: $name');
  }

  /// ネットから、いまのデータの一覧を取ってくる
  Future<PackManifest> remoteManifest() async => PackManifest.fromJson(
    jsonDecode(utf8.decode(await _fetch(_manifest))) as Map<String, dynamic>,
  );

  /// 入っているか（基本・すべての記事）
  Future<({bool basic, bool full})> installed() async {
    final m = await localManifest();
    if (m == null) return (basic: false, full: false);
    Future<bool> all(List<PackFile> fs) async {
      if (fs.isEmpty) return false;
      for (final f in fs) {
        if (await storage.size(f.name) != f.bytes) return false;
      }
      return true;
    }

    return (basic: await all(m.basic), full: await all(m.full));
  }

  /// ダウンロードして端末に置く。途中で止まっても、次はつづきから（置けたファイルは飛ばす）
  Future<void> install(
    PackManifest m, {
    bool full = false,
    void Function(PackProgress p)? progress,
    bool Function()? cancelled,
  }) async {
    final files = full ? m.full : m.basic;
    final total = files.fold(0, (a, f) => a + f.bytes);
    var done = 0;
    // 一覧が新しくなっていたら、古いデータは消す
    final old = await localManifest();
    if (old != null && old.built != m.built) {
      await storage.clear();
      forget();
    }
    await storage.write(_manifest, utf8.encode(jsonEncode(_toJson(m))));
    for (final f in files) {
      if (cancelled?.call() ?? false) return;
      if (await storage.size(f.name) == f.bytes) {
        done += f.bytes;
        progress?.call(PackProgress(done, total, f.name));
        continue;
      }
      final bytes = await _fetch(
        f.name,
        progress: (got, _) =>
            progress?.call(PackProgress(done + got, total, f.name)),
      );
      if (bytes.length != f.bytes) {
        throw StateError('${f.name}: ${bytes.length} != ${f.bytes}');
      }
      await storage.write(f.name, bytes);
      done += f.bytes;
      progress?.call(PackProgress(done, total, f.name));
    }
    forget();
  }

  static Map<String, dynamic> _toJson(PackManifest m) => {
    'version': m.version,
    'built': m.built,
    'basic': [for (final f in m.basic) _file(f)],
    'full': [for (final f in m.full) _file(f)],
    'counts': m.counts,
    'sources': m.sources,
  };

  static Map<String, dynamic> _file(PackFile f) => {
    'name': f.name,
    'kind': f.kind,
    'bytes': f.bytes,
    if (f.bucket != null) 'bucket': f.bucket,
  };

  /// 端末のデータを消す
  Future<void> remove() async {
    await storage.clear();
    forget();
  }

  /// 端末のデータを読みこむ（基本が入っていなければ null）
  Future<OfflineIndex?> load({void Function(double rate)? progress}) {
    final l = _loaded;
    if (l != null) return Future.value(l);
    return _loading ??= _load(progress).then((v) {
      _loaded = v;
      if (v == null) _loading = null;
      return v;
    });
  }

  Future<OfflineIndex?> _load(void Function(double rate)? progress) async {
    final m = await localManifest();
    if (m == null || m.basic.isEmpty) return null;
    final index = OfflineIndex();
    var i = 0;
    for (final f in m.basic) {
      final b = await storage.read(f.name);
      if (b == null) return null;
      final text = await storage.gunzipText(b);
      switch (f.kind) {
        case 'wiki':
          index.addWiki(text);
        case 'wikt':
          index.addWikt(text);
        case 'dict':
          index.addDict(text);
        case 'docs':
          index.addDocs(text);
      }
      progress?.call(++i / m.basic.length);
      // 画面が止まらないように、ファイルごとに一息つく
      await Future<void>.delayed(Duration.zero);
    }
    final buckets = {
      for (final f in m.full)
        if (f.bucket != null) f.bucket!: f.name,
    };
    if (buckets.isNotEmpty) {
      index.more = (b) async {
        final name = buckets[b];
        if (name == null) return null;
        final bytes = await storage.read(name);
        return bytes == null ? null : storage.gunzipText(bytes);
      };
    }
    return index;
  }
}
