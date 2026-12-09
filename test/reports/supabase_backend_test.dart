import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_base/features/reports/data/reports_backend.dart';
import 'package:app_base/features/reports/domain/report.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Minimal stand-in for Supabase REST: PostgREST `reports` table and Storage.
/// Checks what the real service checks: apikey + Bearer, `Prefer`, eq. filters.
class _FakeSupabase {
  final rows = <Map<String, dynamic>>[];
  final files = <String, Uint8List>{};
  final seenAuth = <String>[];
  late HttpServer server;

  Future<String> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final res = req.response;
      seenAuth.add('${req.headers.value('apikey')}|${req.headers.value('authorization')}');
      final p = req.uri.path;
      final body = BytesBuilder();
      await for (final c in req) {
        body.add(c);
      }
      final bytes = body.takeBytes();
      if (p == '/rest/v1/reports' && req.method == 'POST') {
        final row = {
          ...jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
          'created_at': '2026-12-09T13:00:00.123456+00:00',
          'status': 'sent',
          'answer': '',
        };
        rows.add(row);
        res.statusCode = 201;
        res.write(jsonEncode([row]));
      } else if (p == '/rest/v1/reports' && req.method == 'GET') {
        final tab = req.uri.queryParameters['tab'];
        final list = rows.where((r) => tab == null || 'eq.${r['tab']}' == tab).toList().reversed.toList();
        res.write(jsonEncode(list));
      } else if (p == '/rest/v1/reports' && req.method == 'PATCH') {
        final id = req.uri.queryParameters['id']!.substring(3);
        rows.firstWhere((r) => r['id'] == id).addAll(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
        res.statusCode = 204;
      } else if (p.startsWith('/storage/v1/object/report-media/') && req.method == 'POST') {
        files[p.replaceFirst('/storage/v1/object/report-media/', '')] = bytes;
        res.write(jsonEncode({'Key': p}));
      } else if (p.startsWith('/storage/v1/object/public/report-media/')) {
        res.add(files[p.replaceFirst('/storage/v1/object/public/report-media/', '')] ?? <int>[]);
      } else {
        res.statusCode = 404;
      }
      await res.close();
    });
    return 'http://127.0.0.1:${server.port}';
  }
}

void main() {
  test('create with photo and voice, worker and admin views, status update', () async {
    final fake = _FakeSupabase();
    final url = await fake.start();
    addTearDown(() => fake.server.close(force: true));
    final b = SupabaseBackend(url: '$url/', key: 'sb_publishable_x');

    expect(await b.ping(), isTrue);
    final id = newReportId();
    // Files go first, the row follows; and a file can be replaced.
    await b.upload(id, 'p0.jpg', Uint8List.fromList([1, 2, 3]));
    await b.upload(id, 'p1.jpg', Uint8List.fromList([4, 5]));
    await b.upload(id, 'a.wav', Uint8List.fromList(List.filled(100, 7)));
    await b.upload(id, 'a.wav', Uint8List.fromList(List.filled(120, 7)));
    final r = await b.create(
      id: id,
      tab: '1116',
      name: 'Иманалиев Адилет',
      place: 'П2-101, кровать 2',
      category: ReportCategory.water,
      text: 'Течёт кран',
      media: ['p0.jpg', 'p1.jpg', 'v.mp4'],
      hasAudio: true,
      audioSeconds: 4,
    );
    expect(r.id, id);
    expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
    expect(r.photos, ['p0.jpg', 'p1.jpg']);
    expect(r.video, 'v.mp4');
    expect(r.hasAudio, isTrue);
    expect(r.audioSeconds, 4);
    expect(r.createdAt.isUtc, isFalse, reason: 'shown in local time');
    expect(fake.files.keys, containsAll(['$id/p0.jpg', '$id/p1.jpg', '$id/a.wav']));
    expect(fake.files['$id/a.wav']!.length, 120);
    expect(b.mediaUrl(id, 'a.wav'), '$url/storage/v1/object/public/report-media/$id/a.wav');

    await b.create(
      id: newReportId(),
      tab: '1206',
      name: 'Другой',
      place: 'П3-205',
      category: ReportCategory.heat,
      text: '',
    );
    expect((await b.list()).length, 2);
    expect((await b.list(tab: '1116')).single.id, r.id);

    await b.update(r.id, status: ReportStatus.inWork, answer: 'Мастер придёт');
    final back = (await b.list(tab: '1116')).single;
    expect(back.status, ReportStatus.inWork);
    expect(back.answer, 'Мастер придёт');
    expect(fake.seenAuth.toSet(), {'sb_publishable_x|null'});
  });

  test('store in cloud mode: send, poll, toast for a report from another phone', () async {
    final fake = _FakeSupabase();
    final url = await fake.start();
    addTearDown(() => fake.server.close(force: true));
    final backend = SupabaseBackend(url: url, key: 'k');
    final admin = ReportsStore(null, backend);
    expect(admin.cloud, isTrue);
    addTearDown(admin.stopPolling);

    await admin.refresh();
    final toast = <Report>[];
    admin.incoming.listen(toast.add);
    await backend.create(
      id: newReportId(),
      tab: '1206',
      name: 'Самат',
      place: 'П3-205',
      category: ReportCategory.power,
      text: 'нет света',
    );
    await admin.refresh();
    await Future<void>.delayed(Duration.zero);
    expect(admin.reports.single.name, 'Самат');
    expect(admin.newCount, 1);
    expect(toast.single.text, 'нет света');

    final err = await ReportsStore(
      null,
      SupabaseBackend(url: 'http://127.0.0.1:1', key: 'k'),
    ).send(id: newReportId(), tab: '1', name: 'n', place: 'p', category: ReportCategory.other, text: '');
    expect(err, contains('Не удалось отправить'));
  });
}
