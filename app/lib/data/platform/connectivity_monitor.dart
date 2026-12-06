import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Simplified network reachability state surfaced to chat banners and ICE restart logic.
enum NetworkReachability { online, offline }

/// Wraps `connectivity_plus` cleanly with an offline/online stream and fallback.
abstract interface class ConnectivityMonitor {
  Future<NetworkReachability> current();
  Stream<NetworkReachability> watch();
}

final class PlusConnectivityMonitor implements ConnectivityMonitor {
  PlusConnectivityMonitor({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  NetworkReachability _map(List<ConnectivityResult> results) {
    final connected = results.any((r) => r != ConnectivityResult.none);
    return connected ? NetworkReachability.online : NetworkReachability.offline;
  }

  @override
  Future<NetworkReachability> current() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _map(results);
    } on Exception catch (_) {
      return NetworkReachability.online;
    }
  }

  @override
  Stream<NetworkReachability> watch() {
    return _connectivity.onConnectivityChanged.map(_map).distinct();
  }
}

/// Deterministic connectivity monitor for headless tests.
final class FakeConnectivityMonitor implements ConnectivityMonitor {
  FakeConnectivityMonitor([this._state = NetworkReachability.online]);

  NetworkReachability _state;
  final _controller = StreamController<NetworkReachability>.broadcast();

  void emit(NetworkReachability next) {
    _state = next;
    _controller.add(next);
  }

  @override
  Future<NetworkReachability> current() async => _state;

  @override
  Stream<NetworkReachability> watch() => _controller.stream;

  Future<void> dispose() => _controller.close();
}
