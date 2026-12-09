import 'package:app_base/features/admin/domain/allocator.dart';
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
    // The data on 10.12 and every state after a rotation keep rules 1–6.
    expect(s.violations.map((v) => v.text), isEmpty);
    final extra = <String, dynamic>{};
    for (final f in s.forecast) {
      extra.addAll(f.result.newPeople);
      final v = Allocator(s.model, f.result.stays, extra: extra.cast()).audit();
      expect(v.map((x) => '${f.result.fileName}: ${x.text}'), isEmpty);
    }
    final n = s.forecast[10].result.noPlace.single;
    // ignore: avoid_print
    print(n.reason);
    expect(n.reason, contains('нет свободных комнат для дневной смены'));
  });
}
