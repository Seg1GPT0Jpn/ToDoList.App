import 'dart:typed_data';

import 'save_file_io.dart'
    if (dart.library.js_interop) 'save_file_web.dart'
    as impl;

/// ファイルを書き出す（Web はダウンロード、スマホは共有メニューで保存先やアプリを選ぶ）。
/// 書き出せたら true
Future<bool> exportFile(Uint8List bytes, String fileName, String mime) =>
    impl.exportFile(bytes, fileName, mime);

/// ファイル名に使えない文字を落とす
String safeFileName(String title, String ext) {
  var s = title.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ').trim();
  if (s.isEmpty) s = '無題';
  if (s.length > 60) s = s.substring(0, 60);
  return '$s.$ext';
}

const mimeOf = {
  'docx':
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  'csv': 'text/csv',
  'txt': 'text/plain',
};
