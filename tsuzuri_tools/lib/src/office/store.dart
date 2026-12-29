import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';

/// 作った文書・表・プレゼンを端末に保存する
class OfficeStore {
  OfficeStore._(this._prefs);
  final SharedPreferences _prefs;

  static const _indexKey = 'tools_office_index';
  static String _fileKey(String id) => 'tools_office_file_$id';

  static Future<OfficeStore> open() async =>
      OfficeStore._(await SharedPreferences.getInstance());

  List<String> get _ids => _prefs.getStringList(_indexKey) ?? const [];

  /// [kind] のファイル（新しく直した順）
  List<OfficeFile> list(OfficeKind kind) {
    final out = <OfficeFile>[];
    for (final id in _ids) {
      final f = get(id);
      if (f != null && f.kind == kind) out.add(f);
    }
    out.sort((a, b) => b.updated.compareTo(a.updated));
    return out;
  }

  OfficeFile? get(String id) {
    final raw = _prefs.getString(_fileKey(id));
    if (raw == null) return null;
    try {
      return OfficeFile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(OfficeFile f) async {
    f.updated = DateTime.now();
    await _prefs.setString(_fileKey(f.id), jsonEncode(f.toJson()));
    if (!_ids.contains(f.id)) {
      await _prefs.setStringList(_indexKey, [..._ids, f.id]);
    }
  }

  Future<void> delete(String id) async {
    await _prefs.remove(_fileKey(id));
    await _prefs.setStringList(_indexKey, [
      for (final x in _ids)
        if (x != id) x,
    ]);
  }

  static String newId() {
    final r = Random();
    return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
        '${r.nextInt(1 << 30).toRadixString(36)}';
  }

  Future<OfficeFile> create(
    OfficeKind kind,
    String title, {
    Map<String, dynamic>? data,
  }) async {
    final f = OfficeFile(
      id: newId(),
      kind: kind,
      title: title,
      updated: DateTime.now(),
      data:
          data ??
          switch (kind) {
            OfficeKind.doc => DocData.empty(title).toJson(),
            OfficeKind.sheet => SheetData.empty().toJson(),
            OfficeKind.slides => SlidesData.empty(title).toJson(),
          },
    );
    await save(f);
    return f;
  }

  Future<OfficeFile> duplicate(OfficeFile f) => create(
    f.kind,
    '${f.title} のコピー',
    data: jsonDecode(jsonEncode(f.data)) as Map<String, dynamic>,
  );
}
