import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PIN issued by the commandant is the one the worker signs in with', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final admin = AdminStore(prefs);
    await admin.load();
    final worker = WorkerStore(prefs);

    expect(worker.login('1116', '1111'), LoginResult.ok, reason: 'demo PIN until a PIN is issued');
    final pin = admin.issuePin('1116');
    expect(pin, hasLength(4));
    expect(pin, isNot('1111'));
    expect(worker.login('1116', '1111'), LoginResult.wrongPin);
    expect(worker.login('1116', pin), LoginResult.ok);

    admin.setBlocked('1116', true, reason: 'потерял телефон');
    expect(worker.login('1116', pin), LoginResult.blocked);
    admin.setBlocked('1116', false, reason: '');
    final again = admin.issuePin('1116');
    expect(worker.login('1116', again), LoginResult.ok);
    if (again != pin) expect(worker.login('1116', pin), LoginResult.wrongPin);
    expect(admin.log.where((e) => e.text.contains(pin)), isEmpty, reason: 'PIN never written to the log');

    // Survives a restart: a new admin store reads the same storage.
    final admin2 = AdminStore(prefs);
    await admin2.load();
    expect(admin2.pinStatus('1116'), PinStatus.active);
  });
}
