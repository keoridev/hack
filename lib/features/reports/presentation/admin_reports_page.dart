import 'dart:async';
import 'dart:typed_data';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/reports/data/relay_host.dart';
import 'package:app_base/features/reports/data/relay_server.dart' show kRelayPort;
import 'package:app_base/features/reports/domain/report.dart';
import 'package:app_base/features/reports/presentation/report_page.dart' show kReportIcons;
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

enum _Filter { open, done, all }

/// Commandant: every report from the rooms, newest first, with photo, voice
/// and one-tap status that the worker sees on the phone.
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  _Filter filter = _Filter.open;
  List<String> ips = const [];

  @override
  void initState() {
    super.initState();
    unawaited(
      relayAddresses().then((v) {
        if (mounted) setState(() => ips = v);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = context.reports;
    final list = r.reports.where(
      (x) => switch (filter) {
        _Filter.open => x.status != ReportStatus.done,
        _Filter.done => x.status == ReportStatus.done,
        _Filter.all => true,
      },
    );
    final open = r.reports.where((x) => x.status != ReportStatus.done).length;
    return AdminPage(
      title: 'Заявки из комнат',
      subtitle: 'Вахтовик нажимает «Сообщить о проблеме» в приложении, заявка появляется здесь за 1–2 секунды.',
      children: [
        _Connection(online: r.online, ips: ips, cloud: r.cloud, error: r.lastError),
        const SizedBox(height: 24),
        KpiRow(
          children: [
            Kpi(
              label: 'Новые',
              value: '${r.newCount}',
              color: r.newCount > 0 ? AA.avariya : null,
              note: 'ещё никто не взял',
            ),
            Kpi(label: 'Открытые', value: '$open', note: 'новые и в работе'),
            Kpi(
              label: 'Закрыто',
              value: '${r.reports.where((x) => x.status == ReportStatus.done).length}',
              note: 'вахтовик видит «Готово»',
            ),
          ],
        ),
        const SizedBox(height: 24),
        Segments<_Filter>(
          values: _Filter.values,
          value: filter,
          label: (f) => switch (f) {
            _Filter.open => 'Открытые · $open',
            _Filter.done => 'Готово',
            _Filter.all => 'Все · ${r.reports.length}',
          },
          onChanged: (f) => setState(() => filter = f),
        ),
        const SizedBox(height: 16),
        if (list.isEmpty)
          const Panel(
            child: Text(
              'Заявок нет. Дайте телефон вахтовика и нажмите «Сообщить о проблеме в комнате».',
              style: TextStyle(fontSize: 16, color: AA.gray),
            ),
          ),
        for (final x in list) _ReportCard(report: x),
      ],
    );
  }
}

class _Connection extends StatelessWidget {
  const _Connection({required this.online, required this.ips, required this.cloud, this.error});

  final bool online;
  final List<String> ips;
  final bool cloud;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final addr = ips.isEmpty ? 'IP этого компьютера:$kRelayPort' : ips.map((i) => '$i:$kRelayPort').join('   или   ');
    if (cloud) {
      return Callout(
        color: online ? AA.norma : AA.avariya,
        icon: online ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
        title: online ? 'Приём заявок включён · облако' : 'Облако не отвечает',
        text: online
            ? 'Заявки приходят через интернет: телефон может быть в любой сети, один адрес приложения для всех.'
            : (error == null ? 'Проверьте интернет и ключи Supabase.' : 'Причина: $error'),
      );
    }
    return Callout(
      color: online ? AA.norma : AA.avariya,
      icon: online ? Icons.wifi : Icons.wifi_off,
      title: online ? 'Приём заявок включён' : 'Сервер заявок не отвечает',
      text: online
          ? 'Телефоны в той же Wi-Fi сети отправляют на адрес: $addr'
          : 'Откройте админку как приложение на компьютере или запустите «dart run tool/relay_server.dart». '
                'Windows может спросить разрешение для сети: нажмите «Разрешить».',
    );
  }
}

class _ReportCard extends StatefulWidget {
  const _ReportCard({required this.report});

  final Report report;

  @override
  State<_ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<_ReportCard> {
  AudioPlayer? _player;
  bool playing = false;
  String? playError;

  @override
  void dispose() {
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _play(String url) async {
    final p = _player ??= AudioPlayer()
      ..onPlayerComplete.listen((_) => mounted ? setState(() => playing = false) : null);
    if (playing) {
      await p.stop();
      setState(() => playing = false);
      return;
    }
    setState(() {
      playing = true;
      playError = null;
    });
    try {
      // Streaming from the URL; some players (Windows Media Foundation) are picky about it.
      await p.play(UrlSource(url, mimeType: 'audio/wav'));
    } catch (_) {
      try {
        // Fallback: download the file ourselves and play it from memory.
        final res = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
        if (res.statusCode != 200 || res.bodyBytes.length <= 44)
          throw Exception('HTTP ${res.statusCode}, ${res.bodyBytes.length} байт');
        await p.play(BytesSource(Uint8List.fromList(res.bodyBytes), mimeType: 'audio/wav'));
      } catch (e) {
        if (mounted) {
          setState(() {
            playing = false;
            playError = 'Не удалось воспроизвести ($e). Откройте файл: $url';
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final x = widget.report;
    final store = context.reports;
    final isNew = x.status == ReportStatus.sent;
    final ago = DateTime.now().difference(x.createdAt);
    final when = ago.inMinutes < 1 ? 'только что' : (ago.inHours < 1 ? '${ago.inMinutes} мин назад' : hm(x.createdAt));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Panel(
        color: Colors.white,
        border: isNew ? AA.avariya : AA.gray200,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isNew ? AA.avariya : AA.gray100,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(kReportIcons[x.category], size: 30, color: isNew ? Colors.white : AA.black),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        kReportCategoryRu[x.category]!,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 12),
                      if (isNew)
                        const Tag('Новая', color: AA.avariya, filled: true)
                      else
                        Tag(kReportStatusRu[x.status]!, color: AA.norma),
                      const Spacer(),
                      Text(when, style: const TextStyle(fontSize: 14, color: AA.gray)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${x.place} · ${x.name} (${x.tab})', style: const TextStyle(fontSize: 16, color: AA.darkGray)),
                  if (x.text.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('«${x.text}»', style: const TextStyle(fontSize: 18, height: 1.4)),
                  ],
                  if (x.photos.isNotEmpty || x.video != null || x.hasAudio) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final f in x.photos)
                          GestureDetector(
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (_) =>
                                  Dialog(child: InteractiveViewer(child: Image.network(store.mediaUrl(x.id, f)))),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: _Remote(url: store.mediaUrl(x.id, f), width: 170, height: 124),
                            ),
                          ),
                        if (x.video != null)
                          Btn(
                            'Смотреть видео',
                            icon: Icons.play_circle_outline,
                            kind: BtnKind.dark,
                            onPressed: () => launchUrl(Uri.parse(store.mediaUrl(x.id, x.video!))),
                          ),
                        if (x.hasAudio)
                          Btn(
                            playing ? 'Остановить' : 'Голосовое · 0:${x.audioSeconds.toString().padLeft(2, '0')}',
                            icon: playing ? Icons.stop : Icons.play_arrow,
                            kind: BtnKind.dark,
                            onPressed: () => _play(store.mediaUrl(x.id, 'a.wav')),
                          ),
                      ],
                    ),
                  ],
                  if (playError != null) ...[
                    const SizedBox(height: 8),
                    SelectableText(playError!, style: const TextStyle(fontSize: 14, color: AA.avariya)),
                  ],
                  if (x.answer.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Ваш ответ: ${x.answer}', style: const TextStyle(fontSize: 15, color: AA.gray)),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (x.status == ReportStatus.sent)
                        Btn(
                          'Принять',
                          icon: Icons.check,
                          kind: BtnKind.primary,
                          onPressed: () => store.update(x.id, status: ReportStatus.accepted),
                        ),
                      if (x.status.index < ReportStatus.inWork.index)
                        Btn(
                          'Отправить мастера',
                          icon: Icons.handyman_outlined,
                          onPressed: () =>
                              store.update(x.id, status: ReportStatus.inWork, answer: 'Мастер придёт сегодня'),
                        ),
                      if (x.status != ReportStatus.done)
                        Btn(
                          'Готово',
                          icon: Icons.done_all,
                          onPressed: () => store.update(x.id, status: ReportStatus.done),
                        ),
                      Btn(
                        'Ответить',
                        icon: Icons.chat_bubble_outline,
                        kind: BtnKind.ghost,
                        onPressed: () async {
                          final a = await askReason(
                            context,
                            title: 'Ответ вахтовику',
                            hint: 'Например: заменим кран завтра до 12:00',
                            ok: 'Отправить',
                          );
                          if (a != null && a.isNotEmpty) await store.update(x.id, answer: a);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A picture that may not be uploaded yet: the report appears first, files follow.
/// Shows a spinner and asks again every 1.5 s (up to a minute) instead of a broken icon.
class _Remote extends StatefulWidget {
  const _Remote({required this.url, required this.width, required this.height});

  final String url;
  final double width;
  final double height;

  @override
  State<_Remote> createState() => _RemoteState();
}

class _RemoteState extends State<_Remote> {
  int attempt = 0;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Image.network(
        widget.url,
        key: ValueKey(attempt),
        fit: BoxFit.cover,
        cacheWidth: (widget.width * 2).round(),
        loadingBuilder: (_, child, p) => p == null
            ? child
            : const ColoredBox(
                color: AA.gray100,
                child: Center(
                  child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5)),
                ),
              ),
        errorBuilder: (_, _, _) {
          if (attempt < 40) {
            _t ??= Timer(const Duration(milliseconds: 1500), () {
              _t = null;
              if (mounted) setState(() => attempt++);
            });
            return const ColoredBox(
              color: AA.gray100,
              child: Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.5))),
            );
          }
          return const ColoredBox(color: AA.gray100, child: Icon(Icons.broken_image_outlined));
        },
      ),
    );
  }
}

/// Wraps the admin shell: starts the relay on desktop, polls, and shows a
/// toast for every new report wherever the commandant is.
class ReportsListener extends StatefulWidget {
  const ReportsListener({required this.child, required this.onOpen, super.key});

  final Widget child;
  final VoidCallback onOpen;

  @override
  State<ReportsListener> createState() => _ReportsListenerState();
}

class _ReportsListenerState extends State<ReportsListener> {
  StreamSubscription<Report>? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sub != null) return;
    final store = ReportsScope.read(context);
    _sub = store.incoming.listen(_toast);
    if (store.cloud) {
      store.startPolling();
    } else {
      unawaited(startEmbeddedRelay().whenComplete(() => store.startPolling()));
    }
  }

  void _toast(Report r) {
    final m = ScaffoldMessenger.maybeOf(context);
    if (m == null) return;
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 560,
          duration: const Duration(seconds: 8),
          backgroundColor: AA.black,
          content: Row(
            children: [
              Icon(kReportIcons[r.category], color: AA.yellow, size: 30),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Новая заявка · ${r.place}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
                    ),
                    Text(
                      '${kReportCategoryRu[r.category]} · ${r.name}',
                      style: const TextStyle(fontSize: 15, color: AA.lightGray),
                    ),
                  ],
                ),
              ),
            ],
          ),
          action: SnackBarAction(label: 'Открыть', textColor: AA.yellow, onPressed: widget.onOpen),
        ),
      );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
