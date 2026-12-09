import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:app_base/features/reports/domain/report.dart';
import 'package:http/http.dart' as http;

/// Where reports live. The screens only know this interface.
abstract class ReportsBackend {
  /// All reports (admin) or only those of [tab] (worker), newest first.
  Future<List<Report>> list({String? tab});

  Future<Report> create({
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    Uint8List? photo,
    Uint8List? audio,
    int audioSeconds = 0,
  });

  Future<void> update(String id, {ReportStatus? status, String? answer});

  Future<bool> ping();

  String photoUrl(String id);
  String audioUrl(String id);
}

const _timeout = Duration(seconds: 6);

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
    final res = await http.get(_uri('/reports', tab == null ? null : {'tab': tab})).timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return (jsonDecode(utf8.decode(res.bodyBytes)) as List).map((j) => Report.fromJson(j as Map<String, dynamic>)).toList();
  }

  @override
  Future<Report> create({
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    Uint8List? photo,
    Uint8List? audio,
    int audioSeconds = 0,
  }) async {
    final res = await http
        .post(
          _uri('/reports'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'tab': tab,
            'name': name,
            'place': place,
            'category': category.name,
            'text': text,
            'audioSeconds': audioSeconds,
            if (photo != null) 'photo': base64Encode(photo),
            if (audio != null) 'audio': base64Encode(audio),
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return Report.fromJson(_obj(utf8.decode(res.bodyBytes)));
  }

  @override
  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    await http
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
      return (await http.get(_uri('/ping')).timeout(_timeout)).statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  String photoUrl(String id) => _uri('/reports/$id/photo').toString();

  @override
  String audioUrl(String id) => _uri('/reports/$id/audio').toString();
}

/// Supabase over plain REST (PostgREST + Storage), no SDK. Free plan is enough
/// for a demo; `tool/supabase_setup.sql` creates the table and the bucket.
class SupabaseBackend implements ReportsBackend {
  SupabaseBackend({required String url, required this.key}) : url = url.replaceAll(RegExp(r'/+$'), '');

  final String url;

  /// The «anon» (public) key from Project Settings → API.
  final String key;

  static const bucket = 'report-media';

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
        'hasPhoto': r['has_photo'],
        'hasAudio': r['has_audio'],
        'audioSeconds': r['audio_seconds'],
        'answer': r['answer'],
      });

  @override
  Future<List<Report>> list({String? tab}) async {
    final q = {'select': '*', 'order': 'created_at.desc', 'limit': '100', if (tab != null) 'tab': 'eq.$tab'};
    final res = await http.get(Uri.parse('$url/rest/v1/reports').replace(queryParameters: q), headers: _auth).timeout(_timeout);
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
    return (jsonDecode(utf8.decode(res.bodyBytes)) as List).map((r) => _fromRow(r as Map<String, dynamic>)).toList();
  }

  /// Random UUID v4, so photo and voice can be uploaded before the row exists.
  static String newId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  Future<void> _upload(String path, Uint8List bytes, String type) async {
    final res = await http
        .post(Uri.parse('$url/storage/v1/object/$bucket/$path'), headers: {..._auth, 'Content-Type': type}, body: bytes)
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200 && res.statusCode != 201) throw Exception('Storage HTTP ${res.statusCode}: ${res.body}');
  }

  @override
  Future<Report> create({
    required String tab,
    required String name,
    required String place,
    required ReportCategory category,
    required String text,
    Uint8List? photo,
    Uint8List? audio,
    int audioSeconds = 0,
  }) async {
    final id = newId();
    if (photo != null) await _upload('$id.jpg', photo, 'image/jpeg');
    if (audio != null) await _upload('$id.wav', audio, 'audio/wav');
    final res = await http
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
            'has_photo': photo != null,
            'has_audio': audio != null,
            'audio_seconds': audioSeconds,
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 201 && res.statusCode != 200) throw Exception('HTTP ${res.statusCode}: ${res.body}');
    return _fromRow((jsonDecode(utf8.decode(res.bodyBytes)) as List).first as Map<String, dynamic>);
  }

  @override
  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    final res = await http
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
      final res = await http
          .get(Uri.parse('$url/rest/v1/reports').replace(queryParameters: {'select': 'id', 'limit': '1'}), headers: _auth)
          .timeout(_timeout);
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  @override
  String photoUrl(String id) => '$url/storage/v1/object/public/$bucket/$id.jpg';

  @override
  String audioUrl(String id) => '$url/storage/v1/object/public/$bucket/$id.wav';
}
