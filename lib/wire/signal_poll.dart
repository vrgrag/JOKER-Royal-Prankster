import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Thin connectivity helper for Royal Prankster's shell.
///
/// [checkOnline] whitelists VPN / bluetooth / other adapters as valid
/// connectivity (see gray_part_pitfalls.md §3), then verifies with a
/// short DNS probe so captive-portal networks are treated as offline.
class SignalPoll {
  SignalPoll({Connectivity? connectivity})
      : _plugin = connectivity ?? Connectivity();

  final Connectivity _plugin;

  static const Set<ConnectivityResult> _liveAdapters = <ConnectivityResult>{
    ConnectivityResult.wifi,
    ConnectivityResult.mobile,
    ConnectivityResult.ethernet,
    ConnectivityResult.vpn,
    ConnectivityResult.bluetooth,
    ConnectivityResult.other,
  };

  Future<bool> checkOnline() async {
    final List<ConnectivityResult> adapters =
        await _plugin.checkConnectivity();
    if (!adapters.any(_liveAdapters.contains)) return false;

    try {
      final List<InternetAddress> answer = await InternetAddress.lookup(
        'cloudflare.com',
      ).timeout(const Duration(seconds: 7));
      return answer.isNotEmpty && answer.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get pulse =>
      _plugin.onConnectivityChanged;
}
