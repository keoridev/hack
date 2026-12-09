import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('forecast over the 16 HR lists leaves only 2039 without a bed', () async {
    final s = AdminStore();
    await s.load();
    expect(s.loadError, isNull);
    expect(s.forecast.length, 16);
    final none = <String>[];
    for (final f in s.forecast) {
      final r = f.result;
      // ignore: avoid_print
      print('${r.fileName}: back ${r.returned.length}, algo ${r.placed.length}, '
          'none ${r.noPlace.map((n) => n.person.id).join(',')}, out ${r.departed.length}');
      none.addAll(r.noPlace.map((n) => n.person.id));
    }
    for (final f in s.forecast) {
      for (final n in f.result.noPlace) {
        // ignore: avoid_print
        print('${n.person.id}: ${n.why.join(' | ')} || ${n.options.join(' | ')}');
      }
    }
    expect(none, ['2039']);
  });
}
