// Pure dart:io, no Flutter imports: also run by `dart run tool/relay_server.dart`.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const kRelayPort = 8787;

/// Tiny in-memory server on the commandant's laptop. Phones on the same Wi-Fi
/// post room reports here, the admin app reads them. Data lives until restart.
class RelayServer {
  final _reports = <String, Map<String, dynamic>>{};
  final _photos = <String, Uint8List>{};
  final _audio = <String, Uint8List>{};
  var _seq = 0;
  HttpServer? _server;

  Future<HttpServer> start({int port = kRelayPort}) async {
    final s = await HttpServer.bind(InternetAddress.anyIPv4, port, shared: true);
    _server = s;
    s.listen(_handle);
    return s;
  }

  Future<void> stop() async => _server?.close(force: true);

  Future<void> _handle(HttpRequest req) async {
    final res = req.response;
    res.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Methods', 'GET, POST, PATCH, OPTIONS')
      ..set('Access-Control-Allow-Headers', 'Content-Type');
    try {
      if (req.method == 'OPTIONS') return await _end(res, 204);
      final seg = req.uri.pathSegments;
      if (seg.isEmpty || seg.first == 'ping') {
        return await _json(res, {'ok': true, 'reports': _reports.length});
      }
      if (seg.first != 'reports') return await _end(res, 404);

      if (seg.length == 1 && req.method == 'GET') {
        final tab = req.uri.queryParameters['tab'];
        final list = _reports.values.where((r) => tab == null || r['tab'] == tab).toList()
          ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));
        return await _json(res, list);
      }
      if (seg.length == 1 && req.method == 'POST') {
        final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
        final id = 'R${DateTime.now().millisecondsSinceEpoch}-${_seq++}';
        final photo = body.remove('photo') as String?;
        final audio = body.remove('audio') as String?;
        if (photo != null && photo.isNotEmpty) _photos[id] = base64Decode(photo);
        if (audio != null && audio.isNotEmpty) _audio[id] = base64Decode(audio);
        final r = {
          ...body,
          'id': id,
          'createdAt': DateTime.now().toIso8601String(),
          'status': 'sent',
          'hasPhoto': _photos.containsKey(id),
          'hasAudio': _audio.containsKey(id),
        };
        _reports[id] = r;
        return await _json(res, r);
      }
      final r = seg.length >= 2 ? _reports[seg[1]] : null;
      if (r == null) return await _end(res, 404);
      if (seg.length == 2 && req.method == 'PATCH') {
        final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map<String, dynamic>;
        for (final k in const ['status', 'answer']) {
          if (body[k] is String) r[k] = body[k];
        }
        return await _json(res, r);
      }
      if (seg.length == 3 && seg[2] == 'photo' && _photos[seg[1]] != null) {
        return await _bytes(res, _photos[seg[1]]!, ContentType('image', 'jpeg'));
      }
      if (seg.length == 3 && seg[2] == 'audio' && _audio[seg[1]] != null) {
        return await _bytes(res, _audio[seg[1]]!, ContentType('audio', 'wav'));
      }
      return await _end(res, 404);
    } catch (e) {
      res.statusCode = 400;
      res.write('$e');
      await res.close();
    }
  }

  Future<void> _json(HttpResponse res, Object body) async {
    res.headers.contentType = ContentType.json;
    res.write(jsonEncode(body));
    await res.close();
  }

  Future<void> _bytes(HttpResponse res, Uint8List b, ContentType type) async {
    res.headers.contentType = type;
    res.headers.contentLength = b.length;
    res.add(b);
    await res.close();
  }

  Future<void> _end(HttpResponse res, int code) async {
    res.statusCode = code;
    await res.close();
  }
}

/// Wi-Fi addresses of this computer, for the «enter this on the phone» hint.
Future<List<String>> lanAddresses() async {
  final out = <String>[];
  for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
    for (final a in i.addresses) {
      if (!a.isLoopback) out.add(a.address);
    }
  }
  return out;
}
