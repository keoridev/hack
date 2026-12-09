// Run when the admin is opened in a browser (a browser cannot host a server):
//   dart run tool/relay_server.dart
// The Windows/macOS/Linux admin app starts the same server by itself.
import 'package:app_base/features/reports/data/relay_server.dart';

Future<void> main() async {
  await RelayServer().start();
  final ips = await lanAddresses();
  print('Сервер заявок запущен на порту $kRelayPort.');
  print('На телефоне в профиле укажите адрес: ${ips.isEmpty ? 'IP этого компьютера' : ips.map((i) => '$i:$kRelayPort').join(' или ')}');
  print('Остановить: Ctrl+C');
}
