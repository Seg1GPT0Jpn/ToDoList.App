/// Web では使わない（同梱ファイルはサイトにあり、Service Worker が端末に残す）
Future<List<int>> Function(String path)? remoteAssetLoader({
  String base = '',
}) => null;

const lightRemoteAssetBase = '';
