import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('forecast over the 16 HR lists leaves only 2039 without a bed', () async {
    final s = AdminStore();
    await s.load();
    expect(s.loadError, isNull);
    expect(s.forecast.length, 16);
    final none = <String>[
      for (final f in s.forecast) ...f.result.noPlace.map((n) => n.person.id),
    ];
    expect(none, ['2039']);
  });
}
