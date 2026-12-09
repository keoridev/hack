import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:app_base/features/reports/domain/report.dart';
import 'package:http/http.dart' as http;

/// Where reports live. The screens only know this interface.
abstract class ReportsBackend {
  /// All reports (admin) or only those of [tab] (worker), newest first.
  Future<List<Report>> list({String? tab});

  /// [id] is chosen by the phone, so photo, video and voice can be uploaded
  /// (see [upload]) before and after the row exists.
  Future<Report> create({
    required String id,
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    List<String> media = const [],
    bool hasAudio = false,
    int audioSeconds = 0,
  });

  /// [file] is `p0.jpg`, `v.mp4` or `a.wav`; uploading it again replaces it.
  Future<void> upload(String id, String file, Uint8List bytes);

  Future<void> update(String id, {ReportStatus? status, String? answer});

  Future<bool> ping();

  String mediaUrl(String id, String file);
}

/// Random UUID v4.
String newReportId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

String mediaType(String file) => switch (file.split('.').last) {
  'jpg' || 'jpeg' => 'image/jpeg',
  'wav' => 'audio/wav',
  'mp4' => 'video/mp4',
  'mov' => 'video/quicktime',
  _ => 'application/octet-stream',
};

const _timeout = Duration(seconds: 6);

/// One client for the whole app: connections (and TLS sessions) are reused, which
/// is most of the difference between 1.5 s and 0.2 s per request to the cloud.
final _http = http.Client();

/// The same keep-alive client for media downloads.
http.Client get reportsHttp => _http;

Map<String, dynamic> _obj(String body) => jsonDecode(body) as Map<String, dynamic>;

/// The laptop relay (lib/features/reports/data/relay_server.dart).
class RelayBackend implements ReportsBackend {
  RelayBackend(this.address);

  /// «192.168.1.5:8787»
  final String address;

  Uri _uri(String path, [Map<String, String>? q]) {
    final base = Uri.parse(address.contains('://') ? address : 'http://$address');
    return base.replace(path: path, queryParameters: q);
  }

  @override
  Future<List<Report>> list({String? tab}) async {
    final res = await _http.get(_uri('/reports', tab == null ? null : {'tab': tab})).timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return (jsonDecode(utf8.decode(res.bodyBytes)) as List)
        .map((j) => Report.fromJson(j as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Report> create({
    required String id,
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    List<String> media = const [],
    bool hasAudio = false,
    int audioSeconds = 0,
  }) async {
    final res = await _http
        .post(
          _uri('/reports'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'id': id,
            'tab': tab,
            'name': name,
            'place': place,
            'category': category.name,
            'text': text,
            'media': media.join(','),
            'hasAudio': hasAudio,
            'audioSeconds': audioSeconds,
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return Report.fromJson(_obj(utf8.decode(res.bodyBytes)));
  }

  @override
  Future<void> upload(String id, String file, Uint8List bytes) async {
    final res = await _http
        .put(_uri('/reports/$id/media/$file'), headers: {'Content-Type': mediaType(file)}, body: bytes)
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
  }

  @override
  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    await _http
        .patch(
          _uri('/reports/$id'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'status': ?status?.name, 'answer': ?answer}),
        )
        .timeout(_timeout);
  }

  @override
  Future<bool> ping() async {
    try {
      return (await _http.get(_uri('/ping')).timeout(_timeout)).statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  String mediaUrl(String id, String file) => _uri('/reports/$id/media/$file').toString();
}

/// Supabase over plain REST (PostgREST + Storage), no SDK. Free plan is enough
/// for a demo; `tool/supabase_setup.sql` creates the table and the bucket.
class SupabaseBackend implements ReportsBackend {
  SupabaseBackend({required String url, required this.key}) : url = url.replaceAll(RegExp(r'/+$'), '');

  final String url;

  /// The «anon» (public) key from Project Settings → API.
  final String key;

  static const bucket = 'report-media';
  static const _cols = 'id,tab,name,place,category,text,created_at,status,media,has_audio,audio_seconds,answer';

  Map<String, String> get _auth => key.startsWith('eyJ')
      ? {'apikey': key, 'Authorization': 'Bearer $key'}
      : {'apikey': key}; // sb_publishable_* is not a JWT

  static Report _fromRow(Map<String, dynamic> r) => Report.fromJson({
    'id': r['id'],
    'tab': r['tab'],
    'name': r['name'],
    'place': r['place'],
    'category': r['category'],
    'text': r['text'],
    'createdAt': r['created_at'],
    'status': r['status'],
    'media': r['media'],
    'hasAudio': r['has_audio'],
    'audioSeconds': r['audio_seconds'],
    'answer': r['answer'],
  });

  @override
  Future<List<Report>> list({String? tab}) async {
    final q = {'select': _cols, 'order': 'created_at.desc', 'limit': '60', if (tab != null) 'tab': 'eq.$tab'};
    final res = await _http
        .get(Uri.parse('$url/rest/v1/reports').replace(queryParameters: q), headers: _auth)
        .timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return (jsonDecode(utf8.decode(res.bodyBytes)) as List).map((r) => _fromRow(r as Map<String, dynamic>)).toList();
  }

  Future<void> _uploadFile(String path, Uint8List bytes, String type) async {
    final res = await _http
        .post(
          Uri.parse('$url/storage/v1/object/$bucket/$path'),
          headers: {..._auth, 'Content-Type': type, 'x-upsert': 'true'},
          body: bytes,
        )
        .timeout(const Duration(seconds: 60));
    if (res.statusCode != 200 && res.statusCode != 201) throw Exception('Storage HTTP ${res.statusCode}: ${res.body}');
  }

  @override
  Future<void> upload(String id, String file, Uint8List bytes) => _uploadFile('$id/$file', bytes, mediaType(file));

  @override
  Future<Report> create({
    required String id,
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    List<String> media = const [],
    bool hasAudio = false,
    int audioSeconds = 0,
  }) async {
    final res = await _http
        .post(
          Uri.parse('$url/rest/v1/reports'),
          headers: {..._auth, 'Content-Type': 'application/json', 'Prefer': 'return=representation'},
          body: jsonEncode({
            'id': id,
            'tab': tab,
            'name': name,
            'place': place,
            'category': category.name,
            'text': text,
            'media': media.join(','),
            'has_photo': media.any((m) => m.startsWith('p')),
            'has_audio': hasAudio,
            'audio_seconds': audioSeconds,
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 201 && res.statusCode != 200) throw Exception('HTTP ${res.statusCode}: ${res.body}');
    return _fromRow((jsonDecode(utf8.decode(res.bodyBytes)) as List).first as Map<String, dynamic>);
  }

  @override
  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    final res = await _http
        .patch(
          Uri.parse('$url/rest/v1/reports').replace(queryParameters: {'id': 'eq.$id'}),
          headers: {..._auth, 'Content-Type': 'application/json'},
          body: jsonEncode({'status': ?status?.name, 'answer': ?answer}),
        )
        .timeout(_timeout);
    if (res.statusCode >= 300) throw Exception('HTTP ${res.statusCode}');
  }

  @override
  Future<bool> ping() async {
    try {
      final res = await _http
          .get(
            Uri.parse('$url/rest/v1/reports').replace(queryParameters: {'select': 'id', 'limit': '1'}),
            headers: _auth,
          )
          .timeout(_timeout);
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  String mediaUrl(String id, String file) => '$url/storage/v1/object/public/$bucket/$id/$file';
}
