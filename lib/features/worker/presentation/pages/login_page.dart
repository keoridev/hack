import 'dart:async';

import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/widgets/aa_logo.dart';
import 'package:app_base/features/worker/data/mock_data.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/presentation/widgets/ui.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  String _tab = '';
  String _pin = '';
  bool _pinStep = false;
  String? _error;

  void _press(String digit) {
    unawaited(HapticFeedback.selectionClick());
    var shouldSubmit = false;
    setState(() {
      _error = null;
      if (_pinStep) {
        if (_pin.length < 4) _pin += digit;
        shouldSubmit = _pin.length == 4;
      } else if (_tab.length < 6) {
        _tab += digit;
      }
    });
    if (shouldSubmit) {
      _submitPin();
    }
  }

  void _erase() {
    setState(() {
      _error = null;
      if (_pinStep) {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_tab.isNotEmpty) {
        _tab = _tab.substring(0, _tab.length - 1);
      }
    });
  }

  void _next() {
    final store = WorkerScope.read(context);
    if (!store.isKnownTab(_tab)) {
      setState(() => _error = store.t('login.unknownTab'));
      return;
    }
    setState(() {
      _pinStep = true;
      _pin = '';
    });
  }

  void _submitPin() {
    final store = WorkerScope.read(context);
    final result = store.login(_tab, _pin);
    if (result != LoginResult.ok && mounted) {
      setState(() {
        _error = store.t(
          switch (result) {
            LoginResult.unknownTab => 'login.unknownTab',
            LoginResult.blocked => 'login.blocked',
            _ => 'login.wrongPin',
          },
        );
        _pin = '';
      });
    }
  }

  void _pickDemo(Worker w) {
    Navigator.of(context).pop();
    if (!mounted) return;
    setState(() {
      _tab = w.tabNo;
      _pinStep = true;
      _pin = '';
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final store = context.store;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (box.maxHeight - 32).clamp(0, double.infinity),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const AaLogo(height: 36),
                          const Spacer(),
                          _LangToggle(
                            lang: store.lang,
                            onChanged: store.setLang,
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      if (_pinStep)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => setState(() {
                              _pinStep = false;
                              _pin = '';
                              _error = null;
                            }),
                            style: TextButton.styleFrom(
                              foregroundColor: c.textSecondary,
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 12,
                              ),
                            ),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 22,
                            ),
                            label: Text('${store.t('login.back')} · $_tab'),
                          ),
                        ),
                      PageTitle(
                        store.t(_pinStep ? 'login.pinHint' : 'login.tabHint'),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        store.t(
                          _pinStep ? 'login.pinCaption' : 'login.tabCaption',
                        ),
                        style: TextStyle(fontSize: 16, color: c.textMuted),
                      ),
                      const SizedBox(height: 24),
                      if (_pinStep)
                        _PinDots(count: _pin.length)
                      else
                        _TabDisplay(value: _tab),
                      SizedBox(
                        height: 52,
                        child: _error == null
                            ? null
                            : Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: c.error,
                                  ),
                                ),
                              ),
                      ),
                      _Keypad(onDigit: _press, onErase: _erase),
                      const SizedBox(height: 16),
                      if (!_pinStep)
                        BigButton(
                          label: store.t('login.next'),
                          icon: Icons.arrow_forward_rounded,
                          onPressed: _tab.length >= 4 ? _next : null,
                        ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.wifi_outlined, size: 18, color: c.success),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              store.t('login.offline'),
                              style: TextStyle(fontSize: 14, color: c.textMuted),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _openDemo(context),
                        style: TextButton.styleFrom(
                          foregroundColor: c.accent,
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        child: Text(store.t('login.demo')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openDemo(BuildContext context) {
    final store = WorkerScope.read(context);
    unawaited(
      showBigSheet<void>(
        context,
        builder: (ctx) {
          final c = ctx.colors;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                store.t('login.demo'),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                store.t('login.demoPin'),
                style: TextStyle(fontSize: 16, color: c.textMuted),
              ),
              const SizedBox(height: 12),
              for (final w in kWorkers)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  onTap: () => _pickDemo(w),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: c.surfaceElevated,
                    child: Text(
                      w.initials,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  title: Text(
                    '${w.fullName} · ${w.tabNo}',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    '${store.t('camp.${w.camp.name}')} · ${store.t(w.shift == Shift.day ? 'shift.dayShort' : 'shift.nightShort')}'
                    '${w.status == StayStatus.home ? ' · ${store.t('home.statusHome')}' : w.status == StayStatus.upcoming ? ' · ${store.t('home.statusUpcoming')}' : ''}',
                    style: TextStyle(fontSize: 15, color: c.textMuted),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: c.textMuted,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LangToggle extends StatelessWidget {
  const _LangToggle({required this.lang, required this.onChanged});

  final String lang;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OutlinedButton(
      onPressed: () => onChanged(lang == 'ru' ? 'ky' : 'ru'),
      style: OutlinedButton.styleFrom(
        foregroundColor: c.textPrimary,
        side: BorderSide(color: c.borderStrong, width: 1.5),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
      child: Text(lang == 'ru' ? 'Кыргызча' : 'Русский'),
    );
  }
}

class _TabDisplay extends StatelessWidget {
  const _TabDisplay({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 76,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: value.isEmpty ? c.borderStrong : c.accent,
          width: 2,
        ),
      ),
      child: Text(
        value.isEmpty ? '— — — —' : value,
        style: TextStyle(
          fontSize: 38,
          fontWeight: FontWeight.w500,
          letterSpacing: 6,
          color: value.isEmpty
              ? c.textMuted.withValues(alpha: 0.5)
              : c.textPrimary,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

class _PinDots extends StatelessWidget {
  const _PinDots({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 76,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(4, (i) {
          final filled = i < count;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 24,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? c.accent : Colors.transparent,
              border: Border.all(
                color: filled ? c.accent : c.borderStrong,
                width: 2.5,
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit, required this.onErase});

  final ValueChanged<String> onDigit;
  final VoidCallback onErase;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', '<'],
    ];
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                for (final k in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: k.isEmpty
                          ? const SizedBox(height: 68)
                          : _Key(
                              label: k,
                              onTap: k == '<' ? onErase : () => onDigit(k),
                            ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isErase = label == '<';
    return Material(
      color: isErase ? Colors.transparent : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isErase ? BorderSide.none : BorderSide(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 68,
          child: Center(
            child: isErase
                ? Icon(
                    Icons.backspace_outlined,
                    size: 28,
                    color: c.textSecondary,
                  )
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w500,
                      color: c.textPrimary,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
