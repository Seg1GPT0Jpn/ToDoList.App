import 'package:geolocator/geolocator.dart';

/// 現在地を調べられなかったとき
class LocateError implements Exception {
  const LocateError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 現在地（緯度・経度）を調べる。使えないときは [LocateError]
Future<(double, double)> currentPosition() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocateError('位置情報がオフになっています。端末の設定でオンにしてください。');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw const LocateError('位置情報の使用が許可されていません。設定で許可すると使えます。');
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return (p.latitude, p.longitude);
  } on LocateError {
    rethrow;
  } catch (_) {
    throw const LocateError('現在地を調べられませんでした。');
  }
}
