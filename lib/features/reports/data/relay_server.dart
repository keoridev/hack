// Pure dart:io, no Flutter imports: also run by `dart run tool/relay_server.dart`.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const kRelayPort = 8787;

/// Tiny in-memory server on the commandant's laptop. Phones on the same Wi-Fi
/// post room reports here, the admin app reads them. Data lives until restart.
class RelayServer {
  final _reports = <String, Map<String, dynamic>>{};
  final _media = <String, Uint8List>{}; // '<id>/<file>'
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
      ..set('Access-Control-Allow-Methods', 'GET, POST, PUT, PATCH, OPTIONS')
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
        final id = (body['id'] as String?) ?? 'R${DateTime.now().millisecondsSinceEpoch}';
        final r = {...body, 'id': id, 'createdAt': DateTime.now().toIso8601String(), 'status': 'sent'};
        _reports[id] = r;
        return await _json(res, r);
      }
      // Photos, video and voice are uploaded before and after the report itself.
      if (seg.length == 4 && seg[2] == 'media') {
        final key = '${seg[1]}/${seg[3]}';
        if (req.method == 'PUT') {
          final b = BytesBuilder(copy: false);
          await for (final c in req) {
            b.add(c);
          }
          _media[key] = b.takeBytes();
          return await _json(res, {'ok': true});
        }
        final bytes = _media[key];
        if (bytes == null) return await _end(res, 404);
        return await _bytes(res, bytes, _type(seg[3]));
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
      return await _end(res, 404);
    } catch (e) {
      res.statusCode = 400;
      res.write('$e');
      await res.close();
    }
  }

  ContentType _type(String file) => switch (file.split('.').last) {
    'jpg' => ContentType('image', 'jpeg'),
    'wav' => ContentType('audio', 'wav'),
    'mp4' => ContentType('video', 'mp4'),
    _ => ContentType.binary,
  };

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
