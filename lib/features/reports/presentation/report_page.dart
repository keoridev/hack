import 'dart:async';
import 'dart:typed_data';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/reports/data/voice_recorder.dart';
import 'package:app_base/features/reports/domain/report.dart';
import 'package:app_base/features/reports/state/reports_store.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const kReportIcons = {
  ReportCategory.water: Icons.water_drop_outlined,
  ReportCategory.power: Icons.lightbulb_outline,
  ReportCategory.heat: Icons.ac_unit,
  ReportCategory.furniture: Icons.door_front_door_outlined,
  ReportCategory.cleaning: Icons.cleaning_services_outlined,
  ReportCategory.noise: Icons.volume_up_outlined,
  ReportCategory.other: Icons.more_horiz,
};

/// Worker: one screen, three steps — what happened, details (any of text,
/// photo, voice), send. Big targets for a tired person after a 12-hour shift.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  ReportCategory? category;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  Uint8List? photo;
  Uint8List? audio;
  int audioSeconds = 0;
  bool recording = false;
  bool sending = false;
  int recSeconds = 0;
  Timer? _recTimer;
  VoiceRecorder? _rec;
  String? error;

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    _recTimer?.cancel();
    unawaited(_rec?.dispose());
    super.dispose();
  }

  Future<void> _photo() async {
    final picker = ImagePicker();
    XFile? f;
    try {
      f = await picker.pickImage(source: ImageSource.camera, maxWidth: 1280, imageQuality: 70);
    } catch (_) {
      f = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 70);
    }
    if (f == null) return;
    final b = await f.readAsBytes();
    setState(() => photo = b);
  }

  Future<void> _voice() async {
    final store = WorkerScope.read(context);
    if (recording) {
      _recTimer?.cancel();
      final (bytes, secs) = await _rec!.stop();
      // 44 bytes is a WAV header without a single sample: the microphone gave nothing.
      if (bytes.length <= 44) {
        setState(() {
          recording = false;
          error = store.t('rep.emptyAudio');
        });
        return;
      }
      setState(() {
        recording = false;
        audio = bytes;
        audioSeconds = secs < 1 ? 1 : secs;
      });
      return;
    }
    _rec ??= VoiceRecorder();
    bool ok;
    try {
      ok = await _rec!.start();
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      // Browsers give the microphone only to https pages (and localhost).
      final plainHttp = kIsWeb && Uri.base.scheme == 'http' && Uri.base.host != 'localhost' && Uri.base.host != '127.0.0.1';
      setState(() => error = store.t(plainHttp ? 'rep.micHttps' : 'rep.noMic'));
      return;
    }
    setState(() {
      recording = true;
      recSeconds = 0;
      error = null;
    });
    _recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => recSeconds++);
      if (recSeconds >= 60) unawaited(_voice());
    });
  }

  Future<void> _send() async {
    final store = WorkerScope.read(context);
    final reports = ReportsScope.read(context);
    final w = store.user!;
    setState(() {
      sending = true;
      error = null;
    });
    final err = await reports.send(
      tab: w.tabNo,
      name: w.fullName,
      place: '${w.corpus}-${w.room}, кровать ${w.bed}',
      category: category!,
      text: _text.text.trim(),
      photo: photo,
      audio: audio,
      audioSeconds: audioSeconds,
    );
    if (!mounted) return;
    if (err == null) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(SnackBar(
        content: Text(store.t('rep.sent'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
      ));
    } else {
      setState(() {
        sending = false;
        error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final reports = context.reports;
    final c = context.colors;
    final w = store.user;
    if (w == null) return const Scaffold(body: SizedBox.shrink());

    return Scaffold(
      appBar: AppBar(
        title: Text(store.t('rep.title'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
        toolbarHeight: 64,
      ),
      body: SafeArea(
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: [
            Panel(
              child: Row(children: [
                Icon(Icons.bed_outlined, size: 28, color: c.textSecondary),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    '${store.t('home.corpus')} ${w.corpus} · ${store.t('home.room')} ${w.room} · ${store.t('home.bed')} ${w.bed}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            Caption(store.t('rep.what')),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.5,
              children: [
                for (final cat in ReportCategory.values)
                  _CategoryTile(
                    icon: kReportIcons[cat]!,
                    label: store.t('rep.cat.${cat.name}'),
                    selected: category == cat,
                    onTap: () {
                      final first = category == null;
                      setState(() => category = cat);
                      if (first) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (_scroll.hasClients) {
                            unawaited(_scroll.animateTo(_scroll.position.maxScrollExtent,
                                duration: const Duration(milliseconds: 350), curve: Curves.easeOut));
                          }
                        });
                      }
                    },
                  ),
              ],
            ),
            if (category != null) ...[
              const SizedBox(height: 24),
              Caption(store.t('rep.details')),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                minLines: 2,
                maxLines: 5,
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(hintText: store.t('rep.textHint')),
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: _MediaButton(
                    icon: photo == null ? Icons.photo_camera_outlined : Icons.check_circle,
                    label: photo == null ? store.t('rep.photo') : store.t('rep.photoDone'),
                    active: photo != null,
                    onTap: _photo,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MediaButton(
                    icon: recording ? Icons.stop_circle : (audio == null ? Icons.mic_none : Icons.check_circle),
                    label: recording
                        ? '${store.t('rep.stop')} 0:${recSeconds.toString().padLeft(2, '0')}'
                        : audio == null
                            ? store.t('rep.voice')
                            : '${store.t('rep.voiceDone')} 0:${audioSeconds.toString().padLeft(2, '0')}',
                    active: audio != null,
                    danger: recording,
                    onTap: _voice,
                  ),
                ),
              ]),
              if (photo != null) ...[
                const SizedBox(height: 12),
                Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(photo!, height: 180, width: double.infinity, fit: BoxFit.cover),
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IconButton.filled(
                      onPressed: () => setState(() => photo = null),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ]),
              ],
              if (audio != null && !recording)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => audio = null),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(store.t('rep.voiceDelete'), style: const TextStyle(fontSize: 16)),
                  ),
                ),
            ],
            if (error != null) ...[
              const SizedBox(height: 16),
              Notice(
                icon: Icons.error_outline_rounded,
                color: c.error,
                title: error!,
                text: reports.online ? '' : store.t(reports.cloud ? 'rep.cloudHint' : 'rep.offlineHint'),
              ),
              if (!reports.cloud && !reports.online) ...[
                const SizedBox(height: 10),
                _RelayField(store: reports),
              ],
            ],
            const SizedBox(height: 24),
            BigButton(
              label: sending ? store.t('rep.sending') : store.t('rep.send'),
              icon: Icons.send_rounded,
              onPressed: category == null || sending || recording ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? AA.yellow : c.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AA.yellow : c.border, width: 1.2),
          ),
          child: Row(children: [
            Icon(icon, size: 28, color: selected ? AA.ink : c.textPrimary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(label,
                  style: TextStyle(fontSize: 16, height: 1.2, fontWeight: FontWeight.w500, color: selected ? AA.ink : c.textPrimary)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _MediaButton extends StatelessWidget {
  const _MediaButton({required this.icon, required this.label, required this.onTap, this.active = false, this.danger = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final color = danger ? c.error : (active ? c.success : c.textPrimary);
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        side: BorderSide(color: danger ? c.error : (active ? c.success : c.borderStrong), width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        foregroundColor: color,
      ),
      icon: Icon(icon, size: 26),
      label: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
    );
  }
}

class _RelayField extends StatefulWidget {
  const _RelayField({required this.store});

  final ReportsStore store;

  @override
  State<_RelayField> createState() => _RelayFieldState();
}

class _RelayFieldState extends State<_RelayField> {
  late final _c = TextEditingController(text: widget.store.relay);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    return Row(children: [
      Expanded(
        child: TextField(
          controller: _c,
          keyboardType: TextInputType.url,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(labelText: store.t('rep.relay'), hintText: '192.168.1.5:8787'),
        ),
      ),
      const SizedBox(width: 10),
      FilledButton(
        onPressed: () => widget.store.setRelay(_c.text),
        style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
        child: Text(store.t('rep.check')),
      ),
    ]);
  }
}

/// Home screen block: the big button and the status of my recent reports.
class MyReports extends StatelessWidget {
  const MyReports({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final reports = context.reports;
    final c = context.colors;
    final mine = reports.reports.where((r) => r.tab == store.user?.tabNo).take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      BigButton(
        label: store.t('rep.button'),
        icon: Icons.build_outlined,
        kind: BigButtonKind.dark,
        onPressed: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => const ReportPage())),
      ),
      for (final r in mine) ...[
        const SizedBox(height: 10),
        Panel(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(kReportIcons[r.category], size: 22, color: c.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(store.t('rep.cat.${r.category.name}'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
              ),
              Text(
                store.t('rep.st.${r.status.name}'),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: r.status == ReportStatus.done ? c.success : (r.status == ReportStatus.sent ? c.textMuted : c.accent),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              for (var i = 0; i < ReportStatus.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i <= r.status.index ? (r.status == ReportStatus.done ? c.success : c.accent) : c.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ]),
            if (r.answer.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('${store.t('rep.answer')}: ${r.answer}', style: TextStyle(fontSize: 16, color: c.textSecondary)),
            ],
          ]),
        ),
      ],
    ]);
  }
}
