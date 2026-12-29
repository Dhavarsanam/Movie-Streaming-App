import 'package:connectivity_plus/connectivity_plus.dart';

enum Connection { none, mobile, unmetered }

/// What the device is connected through. Replaced by a fake in tests.
class Network {
  Connection _kind(List<ConnectivityResult> r) {
    if (r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet)) {
      return Connection.unmetered;
    }
    if (r.every((c) => c == ConnectivityResult.none)) return Connection.none;
    // VPN or unknown: treat as metered, so "Wi-Fi only" never spends mobile data.
    return Connection.mobile;
  }

  Future<Connection> current() async => _kind(await Connectivity().checkConnectivity());

  Stream<Connection> get changes => Connectivity().onConnectivityChanged.map(_kind);
}
