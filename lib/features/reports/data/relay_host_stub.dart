/// Web build: a browser cannot open a server. Run `dart run tool/relay_server.dart`.
Future<bool> startEmbeddedRelay() async => false;

Future<List<String>> relayAddresses() async => const [];
