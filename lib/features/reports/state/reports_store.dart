import 'dart:async';
import 'dart:typed_data';

import 'package:app_base/features/reports/data/relay_server.dart' show kRelayPort;
import 'package:app_base/features/reports/data/reports_backend.dart';
import 'package:app_base/features/reports/domain/report.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Room reports. Cloud mode (Supabase) when the app is built with
/// --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_KEY=...,
/// otherwise the laptop relay on the camp Wi-Fi.
class ReportsStore extends ChangeNotifier {
  ReportsStore([this._prefs, ReportsBackend? backend]) {
    relay = _prefs?.getString(_key) ?? _defaultRelay();
    this.backend = backend ?? _fromEnvironment() ?? RelayBackend(relay);
  }

  static const _key = 'reports.relay';
  static const _env = String.fromEnvironment('RELAY');
  static const _supaUrl = String.fromEnvironment('SUPABASE_URL');
  static const _supaKey = String.fromEnvironment('SUPABASE_KEY');

  /// Demo project. The publishable key is public by design. main() turns this
  /// on; tests leave it off so they never touch the network.
  static bool useDemoCloud = false;
  static const _demoUrl = 'https://xkjjuiluvexxzuowkgth.supabase.co';
  static const _demoKey = 'sb_publishable_orlrUnEbavOJvuIbvqwfNw_SG7JN9hs';

  static ReportsBackend? _fromEnvironment() {
    if (_supaUrl.isNotEmpty && _supaKey.isNotEmpty) {
      return SupabaseBackend(url: _supaUrl, key: _supaKey);
    }
    return useDemoCloud ? SupabaseBackend(url: _demoUrl, key: _demoKey) : null;
  }

  static String _defaultRelay() {
    if (_env.isNotEmpty) return _env;
    // Web build opened from the laptop itself, or the desktop admin.
    if (kIsWeb) return '${Uri.base.host.isEmpty ? 'localhost' : Uri.base.host}:$kRelayPort';
    return '127.0.0.1:$kRelayPort';
  }

  final SharedPreferences? _prefs;
  late ReportsBackend backend;

  /// True when reports live in Supabase: no laptop server, works from any network.
  bool get cloud => backend is SupabaseBackend;

  /// «192.168.1.5:8787» as the commandant reads it from the admin screen.
  late String relay;
  List<Report> reports = [];
  bool online = false;

  /// Why the last request failed, in words for the commandant.
  String? lastError;

  static String explain(Object e) {
    final t = e.toString();
    if (e is TimeoutException) return 'нет ответа за несколько секунд: слабый интернет';
    if (t.contains('PGRST205') || t.contains('42P01') || (t.contains('HTTP 404') && t.contains('reports'))) {
      return 'в Supabase нет таблицы reports: выполните tool/supabase_setup.sql в SQL Editor';
    }
    if (t.contains('42703') || t.contains('"media"') || t.contains('media column')) {
      return 'в таблице нет колонки media: выполните tool/supabase_setup.sql в SQL Editor ещё раз';
    }
    if (t.contains('HTTP 401') || t.contains('HTTP 403') || t.contains('42501')) {
      return 'Supabase не пускает: проверьте ключ и политики из tool/supabase_setup.sql';
    }
    if (t.contains('Failed host lookup') || t.contains('SocketException') || t.contains('ClientException') || t.contains('XMLHttpRequest')) {
      return 'нет соединения с Supabase: проверьте интернет и что сеть не блокирует supabase.co';
    }
    return t.length > 200 ? t.substring(0, 200) : t;
  }
  bool _polled = false;
  final _seen = <String>{};
  final _incoming = StreamController<Report>.broadcast();
  Timer? _timer;
  String? _tab;

  /// New reports that arrived while the app was open (admin toast).
  Stream<Report> get incoming => _incoming.stream;

  int get newCount => reports.where((r) => r.status == ReportStatus.sent).length;

  String mediaUrl(String id, String file) => backend.mediaUrl(id, file);

  // Admin: photos and voice are downloaded as soon as a report shows up, so a tap
  // shows or plays them from memory at once instead of starting a download.
  final _media = <String, Uint8List>{};
  final _mediaLoading = <String, Future<Uint8List?>>{};

  Uint8List? cachedMedia(String id, String file) => _media['$id/$file'];

  /// Downloads one file; while it is still being uploaded (404) it asks again
  /// every second for up to a minute.
  Future<Uint8List?> loadMedia(String id, String file) {
    final key = '$id/$file';
    final have = _media[key];
    if (have != null) return Future.value(have);
    return _mediaLoading[key] ??= () async {
      try {
        for (var i = 0; i < 60; i++) {
          try {
            final res = await http.get(Uri.parse(backend.mediaUrl(id, file))).timeout(const Duration(seconds: 20));
            if (res.statusCode == 200 && res.bodyBytes.length > 44) {
              _media[key] = res.bodyBytes;
              notifyListeners();
              return res.bodyBytes;
            }
          } catch (_) {}
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        return null;
      } finally {
        unawaited(_mediaLoading.remove(key));
      }
    }();
  }

  void _prefetch(List<Report> list) {
    for (final r in list.take(20)) {
      for (final f in [...r.photos, if (r.hasAudio) 'a.wav']) {
        if (_media['${r.id}/$f'] == null) unawaited(loadMedia(r.id, f));
      }
    }
  }

  /// Uploads still running (photo, video, voice are sent while the worker types).
  int pendingUploads = 0;
  final _uploads = <Future<bool>>{};

  /// Starts uploading at once and returns whether it worked (3 tries). The upload
  /// belongs to the store, so it goes on if the worker leaves the screen.
  Future<bool> upload(String id, String file, Uint8List bytes) {
    late Future<bool> f;
    f = () async {
      pendingUploads++;
      notifyListeners();
      var ok = false;
      for (var i = 0; i < 3 && !ok; i++) {
        try {
          await backend.upload(id, file, bytes);
          ok = true;
        } catch (_) {
          await Future<void>.delayed(Duration(milliseconds: 400 * (i + 1)));
        }
      }
      pendingUploads--;
      _uploads.remove(f);
      notifyListeners();
      return ok;
    }();
    _uploads.add(f);
    return f;
  }

  /// Waits for the uploads that are still running, at most [max].
  Future<void> flushUploads({Duration max = const Duration(seconds: 12)}) async {
    if (_uploads.isEmpty) return;
    await Future.wait(_uploads.toList()).timeout(max, onTimeout: () => const []);
  }

  Future<void> setRelay(String value) async {
    relay = value.trim().replaceAll(' ', '');
    if (!relay.contains(':') && relay.isNotEmpty) relay = '$relay:$kRelayPort';
    await _prefs?.setString(_key, relay);
    if (!cloud) backend = RelayBackend(relay);
    _polled = false;
    notifyListeners();
    await refresh();
  }

  /// Admin: all reports. Worker: only their own (tab).
  void startPolling({String? tab}) {
    if (_timer != null && _tab == tab) return;
    _tab = tab;
    _timer?.cancel();
    _polled = false;
    unawaited(refresh());
    _timer = Timer.periodic(Duration(milliseconds: cloud ? 1500 : 1000), (_) => refresh());
  }

  void stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() async {
    try {
      final list = await backend.list(tab: _tab);
      for (final r in list) {
        if (_seen.add(r.id) && _polled) _incoming.add(r);
      }
      _polled = true;
      reports = list;
      online = true;
      lastError = null;
      if (_tab == null) _prefetch(list);
    } catch (e) {
      online = false;
      lastError = explain(e);
    }
    notifyListeners();
  }

  Future<bool> ping() async {
    online = await backend.ping();
    notifyListeners();
    return online;
  }

  /// Returns null on success, otherwise a message for the worker.
  Future<String?> send({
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
    try {
      final r = await backend.create(
        id: id,
        tab: tab,
        name: name,
        place: place,
        category: category,
        text: text,
        media: media,
        hasAudio: hasAudio,
        audioSeconds: audioSeconds,
      );
      _seen.add(r.id);
      reports = [r, ...reports];
      online = true;
      notifyListeners();
      return null;
    } catch (e) {
      online = false;
      lastError = explain(e);
      notifyListeners();
      return cloud ? 'Не удалось отправить: ${explain(e)}' : 'Нет связи с комендантом ($relay)';
    }
  }

  Future<void> update(String id, {ReportStatus? status, String? answer}) async {
    try {
      await backend.update(id, status: status, answer: answer);
    } catch (_) {}
    await refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_incoming.close());
    super.dispose();
  }
}

class ReportsScope extends InheritedNotifier<ReportsStore> {
  const ReportsScope({required ReportsStore store, required super.child, super.key}) : super(notifier: store);

  static ReportsStore of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ReportsScope>()!.notifier!;

  static ReportsStore read(BuildContext context) => context.getInheritedWidgetOfExactType<ReportsScope>()!.notifier!;
}

extension ReportsContext on BuildContext {
  ReportsStore get reports => ReportsScope.of(this);
}
