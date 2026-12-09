import 'dart:io';

import 'package:app_base/features/reports/data/relay_server.dart';

RelayServer? _relay;

/// Desktop admin hosts the relay itself, so the demo needs no extra program.
/// Returns false when the port is busy (for example the tool server is running).
Future<bool> startEmbeddedRelay() async {
  if (_relay != null) return true;
  if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
  try {
    final r = RelayServer();
    await r.start();
    _relay = r;
    return true;
  } catch (_) {
    return false;
  }
}

Future<List<String>> relayAddresses() => lanAddresses();
