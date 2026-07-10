import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkService {
  /// Mengecek status internet saat ini (sekali cek)
  static Future<bool> isConnected() async {
    final result = await Connectivity().checkConnectivity();
    return _parseResult(result);
  }

  /// Memantau perubahan internet secara real-time (Stream)
  static Stream<bool> get connectivityStream {
    return Connectivity().onConnectivityChanged.map((dynamic result) {
      return _parseResult(result);
    });
  }

  /// Helper untuk menerjemahkan versi package lama maupun baru
  static bool _parseResult(dynamic result) {
    if (result is List<ConnectivityResult>) {
      return !result.contains(ConnectivityResult.none);
    } else if (result is ConnectivityResult) {
      return result != ConnectivityResult.none;
    }
    return false;
  }
}
