import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<bool> exportFile(Uint8List bytes, String fileName, String mime) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$fileName');
  await f.writeAsBytes(bytes, flush: true);
  final r = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(f.path, mimeType: mime)],
      title: fileName,
    ),
  );
  return r.status != ShareResultStatus.unavailable;
}
