import 'dart:async';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/core/widgets/aa_logo.dart';
import 'package:app_base/features/worker/domain/models.dart';
import 'package:app_base/features/worker/presentation/widgets/qr_activation_sheet.dart';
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
  final _nameCtrl = TextEditingController();
  final _regTabCtrl = TextEditingController();

  bool _isRegister = false;
  bool _byPhone = false;
  bool _pinStep = false;

  String _tab = '';
  String _phone = '';
  String _pin = '';

  int _regStep = 0;
  String _regPhone = '';
  Camp _regCamp = Camp.pioneer;
  Shift _regShift = Shift.day;
  bool _regConfirmingPin = false;
  String _regPin1 = '';
  String _regPin2 = '';

  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _regTabCtrl.dispose();
    super.dispose();
  }

  void _press(String digit) {
    unawaited(HapticFeedback.selectionClick());
    if (_isRegister) {
      _pressRegisterDigit(digit);
      return;
    }
    var shouldSubmit = false;
    setState(() {
      _error = null;
      if (_pinStep) {
        if (_pin.length < 4) _pin += digit;
        shouldSubmit = _pin.length == 4;
      } else if (_byPhone) {
        if (_phone.length < 9) _phone += digit;
      } else {
        if (_tab.length < 6) _tab += digit;
      }
    });
    if (shouldSubmit) {
      _submitPin();
    }
  }

  void _pressRegisterDigit(String digit) {
    var finishCreate = false;
    var finishConfirm = false;
    setState(() {
      _error = null;
      if (_regStep == 0) {
        if (_regPhone.length < 9) _regPhone += digit;
      } else if (_regStep == 2) {
        if (!_regConfirmingPin) {
          if (_regPin1.length < 4) _regPin1 += digit;
          finishCreate = _regPin1.length == 4;
        } else {
          if (_regPin2.length < 4) _regPin2 += digit;
          finishConfirm = _regPin2.length == 4;
        }
      }
    });
    if (finishCreate) {
      setState(() {
        _regConfirmingPin = true;
        _regPin2 = '';
      });
    } else if (finishConfirm) {
      _completeRegistration();
    }
  }

  void _erase() {
    setState(() {
      _error = null;
      if (_isRegister) {
        if (_regStep == 0) {
          if (_regPhone.isNotEmpty) {
            _regPhone = _regPhone.substring(0, _regPhone.length - 1);
          }
        } else if (_regStep == 2) {
          if (_regConfirmingPin) {
            if (_regPin2.isNotEmpty) {
              _regPin2 = _regPin2.substring(0, _regPin2.length - 1);
            }
          } else if (_regPin1.isNotEmpty) {
            _regPin1 = _regPin1.substring(0, _regPin1.length - 1);
          }
        }
        return;
      }
      if (_pinStep) {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_byPhone) {
        if (_phone.isNotEmpty) _phone = _phone.substring(0, _phone.length - 1);
      } else if (_tab.isNotEmpty) {
        _tab = _tab.substring(0, _tab.length - 1);
      }
    });
  }

  void _nextSignIn() {
    final store = WorkerScope.read(context);
    if (_byPhone) {
      if (!store.isKnownPhone(_phone)) {
        setState(() => _error = store.t('login.unknownPhone'));
        return;
      }
    } else {
      if (!store.isKnownTab(_tab)) {
        setState(() => _error = store.t('login.unknownTab'));
        return;
      }
    }
    setState(() {
      _pinStep = true;
      _pin = '';
      _error = null;
    });
  }

  void _submitPin() {
    final store = WorkerScope.read(context);
    final result = _byPhone
        ? store.loginByPhone(_phone, _pin)
        : store.login(_tab, _pin);
    if (result != LoginResult.ok && mounted) {
      setState(() {
        _error = store.t(
          switch (result) {
            LoginResult.unknownTab => 'login.unknownTab',
            LoginResult.unknownPhone => 'login.unknownPhone',
            LoginResult.blocked => 'login.blocked',
            _ => 'login.wrongPin',
          },
        );
        _pin = '';
      });
    }
  }

  void _startRegister() {
    FocusScope.of(context).unfocus();
    setState(() {
      _isRegister = true;
      _regStep = 0;
      _regPhone = _byPhone && _phone.isNotEmpty ? _phone : '';
      _regPin1 = '';
      _regPin2 = '';
      _regConfirmingPin = false;
      _error = null;
    });
  }

  void _switchToSignIn({bool preferPhone = false}) {
    FocusScope.of(context).unfocus();
    setState(() {
      _isRegister = false;
      _pinStep = false;
      _pin = '';
      if (preferPhone && _regPhone.isNotEmpty) {
        _byPhone = true;
        _phone = _regPhone;
      }
      _error = null;
    });
  }

  void _nextRegister() {
    final store = WorkerScope.read(context);
    if (_regStep == 0) {
      if (_regPhone.length != 9) {
        setState(() => _error = store.t('reg.phoneInvalid'));
        return;
      }
      if (store.findByPhone(_regPhone) != null) {
        setState(() => _error = store.t('reg.phoneTaken'));
        return;
      }
      setState(() {
        _regStep = 1;
        _error = null;
      });
      return;
    }
    if (_regStep == 1) {
      final linked = store.findByTab(_regTabCtrl.text);
      final name = _nameCtrl.text.trim();
      if (name.isEmpty && linked == null) {
        setState(() => _error = store.t('reg.nameRequired'));
        return;
      }
      if (linked != null) {
        final existingPhoneOwner = store.findByPhone(_regPhone);
        if (existingPhoneOwner != null &&
            existingPhoneOwner.tabNo != linked.tabNo) {
          setState(() => _error = store.t('reg.phoneTaken'));
          return;
        }
      }
      FocusScope.of(context).unfocus();
      setState(() {
        _regStep = 2;
        _regConfirmingPin = false;
        _regPin1 = '';
        _regPin2 = '';
        _error = null;
      });
    }
  }

  void _backRegister() {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      if (_regStep == 2 && _regConfirmingPin) {
        _regConfirmingPin = false;
        _regPin1 = '';
        _regPin2 = '';
      } else if (_regStep > 0) {
        _regStep -= 1;
      } else {
        _isRegister = false;
      }
    });
  }

  void _completeRegistration() {
    final store = WorkerScope.read(context);
    if (_regPin1 != _regPin2) {
      setState(() {
        _error = store.t('reg.pinMismatch');
        _regConfirmingPin = false;
        _regPin1 = '';
        _regPin2 = '';
      });
      return;
    }
    final res = store.registerWithPhone(
      rawPhone: _regPhone,
      fullName: _nameCtrl.text.trim(),
      pin: _regPin1,
      tabNo: _regTabCtrl.text.trim(),
      camp: _regCamp,
      shift: _regShift,
    );
    if (res != RegisterResult.ok && mounted) {
      setState(() {
        _error = store.t(
          switch (res) {
            RegisterResult.invalidPhone => 'reg.phoneInvalid',
            RegisterResult.phoneTaken => 'reg.phoneTaken',
            RegisterResult.emptyName => 'reg.nameRequired',
            RegisterResult.ok => 'reg.phoneInvalid',
          },
        );
        _regConfirmingPin = false;
        _regPin1 = '';
        _regPin2 = '';
      });
    }
  }

  void _pickDemo(Worker w) {
    Navigator.of(context).pop();
    if (!mounted) return;
    setState(() {
      _isRegister = false;
      _tab = w.tabNo;
      _phone = normalizePhoneDigits(w.phone);
      _pinStep = true;
      _pin = '';
      _error = null;
    });
  }

  double get _progress {
    if (!_isRegister) {
      return _pinStep ? 1.0 : 0.5;
    }
    if (_regStep == 0) return 0.33;
    if (_regStep == 1) return 0.66;
    return _regConfirmingPin ? 1.0 : 0.85;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final store = context.store;
    final activeWorker = _byPhone
        ? store.findByPhone(_phone)
        : store.findByTab(_tab);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (box.maxHeight - 32).clamp(0, double.infinity),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const AaLogo(height: 34),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _LangToggle(
                                lang: store.lang,
                                onChanged: store.setLang,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: c.background,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: c.border, width: 1.4),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(23),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LinearProgressIndicator(
                                value: _progress,
                                minHeight: 4,
                                backgroundColor: c.surface,
                                valueColor: AlwaysStoppedAnimation(c.accent),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  20,
                                  18,
                                  20,
                                ),
                                child: _isRegister
                                    ? _buildRegisterBody(context, store)
                                    : _buildSignInBody(
                                        context,
                                        store,
                                        activeWorker,
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.wifi_outlined, size: 18, color: c.success),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              store.t('login.offline'),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 13, color: c.textMuted),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: c.background,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                          ),
                          builder: (_) => QrActivationSheet(store: store),
                        ),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                        label: const Text('Активировать по QR / коду'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.textPrimary,
                          side: BorderSide(color: c.border, width: 1.2),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                      const SizedBox(height: 6),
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

  Widget _buildSignInBody(
    BuildContext context,
    WorkerStore store,
    Worker? activeWorker,
  ) {
    final c = context.colors;
    if (_pinStep) {
      final subtitle = _byPhone
          ? formatKgPhone(_phone)
          : '${store.t('prof.tab')} $_tab';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() {
                  _pinStep = false;
                  _pin = '';
                  _error = null;
                }),
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: store.t('login.back'),
              ),
              Expanded(
                child: _AccountPill(
                  initials: activeWorker?.initials ?? '?',
                  title: activeWorker?.fullName ?? subtitle,
                  subtitle: activeWorker != null ? subtitle : null,
                  onTap: () => setState(() {
                    _pinStep = false;
                    _pin = '';
                    _error = null;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PageTitle(store.t('login.pinHint')),
          const SizedBox(height: 6),
          Text(
            store.t('login.pinCaption'),
            style: TextStyle(fontSize: 15, color: c.textMuted),
          ),
          const SizedBox(height: 20),
          _PinDots(count: _pin.length),
          _ErrorSlot(error: _error),
          _Keypad(onDigit: _press, onErase: _erase),
        ],
      );
    }

    final canNext = _byPhone ? _phone.length == 9 : _tab.length >= 4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ModeSwitch(
          byPhone: _byPhone,
          tabLabel: store.t('login.byTab'),
          phoneLabel: store.t('login.byPhone'),
          onChanged: (byPhone) => setState(() {
            _byPhone = byPhone;
            _error = null;
          }),
        ),
        const SizedBox(height: 18),
        PageTitle(store.t(_byPhone ? 'login.phoneHint' : 'login.tabHint')),
        const SizedBox(height: 6),
        Text(
          store.t(_byPhone ? 'login.phoneCaption' : 'login.tabCaption'),
          style: TextStyle(fontSize: 15, color: c.textMuted),
        ),
        const SizedBox(height: 18),
        if (_byPhone)
          _PhoneDisplay(digits: _phone)
        else
          _TabDisplay(value: _tab),
        _ErrorSlot(error: _error),
        _Keypad(onDigit: _press, onErase: _erase),
        const SizedBox(height: 12),
        BigButton(
          label: store.t('login.next'),
          icon: Icons.arrow_forward_rounded,
          onPressed: canNext ? _nextSignIn : null,
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _startRegister,
          style: OutlinedButton.styleFrom(
            foregroundColor: c.textPrimary,
            side: BorderSide(color: c.borderStrong),
            minimumSize: const Size(double.infinity, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AA.rButton),
            ),
            textStyle: const TextStyle(
              fontFamily: AA.font,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          icon: Icon(Icons.person_add_alt_1_rounded, size: 20, color: c.accent),
          label: Text(store.t('login.createAccount')),
        ),
      ],
    );
  }

  Widget _buildRegisterBody(BuildContext context, WorkerStore store) {
    final c = context.colors;
    if (_regStep == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageTitle(store.t('reg.titlePhone')),
          const SizedBox(height: 6),
          Text(
            store.t('reg.subPhone'),
            style: TextStyle(fontSize: 15, color: c.textMuted),
          ),
          const SizedBox(height: 18),
          _PhoneDisplay(digits: _regPhone),
          _ErrorSlot(error: _error),
          _Keypad(onDigit: _press, onErase: _erase),
          const SizedBox(height: 12),
          BigButton(
            label: store.t('login.next'),
            icon: Icons.arrow_forward_rounded,
            onPressed: _regPhone.length == 9 ? _nextRegister : null,
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _switchToSignIn(preferPhone: true),
            style: TextButton.styleFrom(
              foregroundColor: c.textSecondary,
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
            child: Text(store.t('login.haveAccount')),
          ),
        ],
      );
    }

    if (_regStep == 1) {
      final linked = store.findByTab(_regTabCtrl.text);
      final canContinue =
          _nameCtrl.text.trim().isNotEmpty || linked != null;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _backRegister,
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: store.t('login.back'),
              ),
              Expanded(
                child: _AccountPill(
                  initials: '+996',
                  title: formatKgPhone(_regPhone),
                  onTap: _backRegister,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PageTitle(store.t('reg.titleProfile')),
          const SizedBox(height: 6),
          Text(
            store.t('reg.subProfile'),
            style: TextStyle(fontSize: 15, color: c.textMuted),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _error = null),
            style: TextStyle(fontSize: 17, color: c.textPrimary),
            decoration: InputDecoration(
              labelText: store.t('reg.nameLabel'),
              hintText: store.t('reg.nameHint'),
              prefixIcon: const Icon(Icons.person_outline_rounded),
              filled: true,
              fillColor: c.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.borderStrong),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.accent, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _regTabCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            onChanged: (_) => setState(() => _error = null),
            style: TextStyle(fontSize: 17, color: c.textPrimary),
            decoration: InputDecoration(
              labelText: store.t('reg.tabOptional'),
              helperText: linked != null
                  ? '${linked.fullName} · ${linked.corpus}-${linked.room}'
                  : store.t('reg.tabOptionalHint'),
              helperMaxLines: 2,
              helperStyle: TextStyle(
                fontSize: 13,
                color: linked != null ? c.success : c.textMuted,
                fontWeight: linked != null ? FontWeight.w500 : FontWeight.w400,
              ),
              prefixIcon: const Icon(Icons.badge_outlined),
              filled: true,
              fillColor: c.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.borderStrong),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: c.accent, width: 2),
              ),
            ),
          ),
          if (linked == null) ...[
            const SizedBox(height: 16),
            _MiniSegmented<Camp>(
              value: _regCamp,
              options: [
                (Camp.pioneer, store.t('camp.pioneer')),
                (Camp.camp2700, store.t('camp.camp2700')),
              ],
              onChanged: (v) => setState(() => _regCamp = v),
            ),
            const SizedBox(height: 10),
            _MiniSegmented<Shift>(
              value: _regShift,
              options: [
                (Shift.day, store.t('shift.dayShort')),
                (Shift.night, store.t('shift.nightShort')),
              ],
              onChanged: (v) => setState(() => _regShift = v),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: c.error,
              ),
            ),
          ],
          const SizedBox(height: 20),
          BigButton(
            label: store.t('login.next'),
            icon: Icons.arrow_forward_rounded,
            onPressed: canContinue ? _nextRegister : null,
          ),
        ],
      );
    }

    final linked = store.findByTab(_regTabCtrl.text);
    final displayName = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : (linked?.fullName ?? formatKgPhone(_regPhone));
    final parts = displayName
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : parts.take(2).map((s) => s[0].toUpperCase()).join();
    final pinCount = _regConfirmingPin ? _regPin2.length : _regPin1.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _backRegister,
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: store.t('login.back'),
            ),
            Expanded(
              child: _AccountPill(
                initials: initials,
                title: displayName,
                subtitle: formatKgPhone(_regPhone),
                onTap: _backRegister,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        PageTitle(
          store.t(_regConfirmingPin ? 'reg.pinConfirm' : 'reg.pinCreate'),
        ),
        const SizedBox(height: 6),
        Text(
          store.t(_regConfirmingPin ? 'reg.pinConfirmSub' : 'reg.pinCreateSub'),
          style: TextStyle(fontSize: 15, color: c.textMuted),
        ),
        const SizedBox(height: 18),
        _PinDots(count: pinCount),
        _ErrorSlot(error: _error),
        _Keypad(onDigit: _press, onErase: _erase),
      ],
    );
  }

  void _openDemo(BuildContext context) {
    final store = WorkerScope.read(context);
    unawaited(
      showBigSheet<void>(
        context,
        builder: (ctx) {
          final c = ctx.colors;
          final workers = store.allWorkers;
          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
            ),
            child: SingleChildScrollView(
              child: Column(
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
                  for (final w in workers)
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
                        '${w.formattedPhone} · ${store.t('camp.${w.camp.name}')} · ${store.t(w.shift == Shift.day ? 'shift.dayShort' : 'shift.nightShort')}',
                        style: TextStyle(fontSize: 14, color: c.textMuted),
                      ),
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        color: c.textMuted,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.byPhone,
    required this.tabLabel,
    required this.phoneLabel,
    required this.onChanged,
  });

  final bool byPhone;
  final String tabLabel;
  final String phoneLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            Expanded(
              child: _ModeOption(
                selected: !byPhone,
                icon: Icons.badge_outlined,
                label: tabLabel,
                onTap: () => onChanged(false),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _ModeOption(
                selected: byPhone,
                icon: Icons.phone_iphone_rounded,
                label: phoneLabel,
                onTap: () => onChanged(true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  const _ModeOption({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? c.background : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          border: selected ? Border.all(color: c.borderStrong) : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? c.accent : c.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: selected ? c.textPrimary : c.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountPill extends StatelessWidget {
  const _AccountPill({
    required this.initials,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final String initials;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: StadiumBorder(side: BorderSide(color: c.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
          child: Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: c.accent,
                child: Text(
                  initials,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: c.textMuted),
                      ),
                  ],
                ),
              ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: c.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniSegmented<T> extends StatelessWidget {
  const _MiniSegmented({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final (v, label) in options)
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(v),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    height: 42,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: v == value ? c.background : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: v == value
                          ? Border.all(color: c.borderStrong)
                          : null,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: v == value ? c.textPrimary : c.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ErrorSlot extends StatelessWidget {
  const _ErrorSlot({required this.error});

  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 50,
      child: error == null
          ? null
          : Center(
              child: Text(
                error!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: c.error,
                ),
              ),
            ),
    );
  }
}

class _LangToggle extends StatelessWidget {
  const _LangToggle({required this.lang, required this.onChanged});

  final String lang;
  final ValueChanged<String> onChanged;

  static const _langs = [('ru', 'RU'), ('ky', 'KY'), ('en', 'EN')];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (code, label) in _langs)
              GestureDetector(
                onTap: () => onChanged(code),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: lang == code ? c.background : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: lang == code
                        ? Border.all(color: c.borderStrong)
                        : null,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: lang == code ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PhoneDisplay extends StatelessWidget {
  const _PhoneDisplay({required this.digits});

  final String digits;

  String _masked() {
    String ch(int idx) => idx < digits.length ? digits[idx] : '•';
    return '(${ch(0)}${ch(1)}${ch(2)}) ${ch(3)}${ch(4)}-${ch(5)}${ch(6)}-${ch(7)}${ch(8)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: digits.isEmpty ? c.borderStrong : c.accent,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: c.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.border),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(
                '+996',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _masked(),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.5,
                  color: digits.isEmpty
                      ? c.textMuted.withValues(alpha: 0.55)
                      : c.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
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
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: value.isEmpty ? c.borderStrong : c.accent,
          width: 2,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            value.isEmpty ? '— — — —' : value,
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w500,
              letterSpacing: 6,
              color: value.isEmpty
                  ? c.textMuted.withValues(alpha: 0.5)
                  : c.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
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
      height: 72,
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
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (final k in row)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: k.isEmpty
                          ? const SizedBox(height: 64)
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
          height: 64,
          child: Center(
            child: isErase
                ? Icon(
                    Icons.backspace_outlined,
                    size: 26,
                    color: c.textSecondary,
                  )
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 28,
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
