import 'package:app_base/core/auth/activation_code.dart';
import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Print/screen QR pass shown to the commandant when issuing one-time access.
class QrAccessDialog extends StatelessWidget {
  const QrAccessDialog({
    required this.store,
    required this.person,
    required this.code,
    super.key,
  });

  final AdminStore store;
  final Person person;
  final ActivationCode code;

  String get _spacedCode => code.code.split('').join(' ');

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AA.rCard)),
      contentPadding: const EdgeInsets.fromLTRB(32, 28, 32, 12),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('ОДНОРАЗОВЫЙ ДОСТУП · QR', style: AA.label()),
                  const Spacer(),
                  const Tag('Действует 24 ч.', color: AA.norma),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                person.name,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                'Таб. № ${person.id} · ${person.dept} · ${campShort(person.camp)}',
                style: const TextStyle(fontSize: 15, color: AA.gray),
              ),
              const SizedBox(height: 22),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AA.gray200, width: 1.4),
                    ),
                    child: QrImageView(
                      data: code.qrPayload,
                      size: 184,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: AA.black,
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: AA.black,
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('КОРОТКИЙ КОД АКТИВАЦИИ', style: AA.label(AA.gray)),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                          decoration: BoxDecoration(
                            color: AA.black,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _spacedCode,
                            style: AA.number(28, color: AA.yellow),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Btn(
                          'Скопировать код',
                          small: true,
                          icon: Icons.copy_rounded,
                          kind: BtnKind.outline,
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: code.code));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Код ${code.code} скопирован')),
                            );
                          },
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Покажите QR с экрана или распечатайте листок заселения. '
                          'После активации код сгорает автоматически.',
                          style: TextStyle(fontSize: 13.5, height: 1.4, color: AA.darkGray),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Callout(
                color: AA.norma,
                icon: Icons.shield_outlined,
                title: 'ПИН знает только сотрудник',
                text: 'Комендант не видит и не диктует цифры. Вахтовик сканирует QR телефоном, '
                    'проверяет свою фамилию и сам задаёт 4-значный ПИН.',
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
      actions: [
        Btn(
          'Закрыть',
          kind: BtnKind.ghost,
          onPressed: () => Navigator.pop(context),
        ),
        Btn(
          'Экран вахтовика (демо)',
          icon: Icons.smartphone_outlined,
          kind: BtnKind.primary,
          onPressed: () async {
            Navigator.pop(context);
            await showDialog<void>(
              context: context,
              builder: (_) => _WorkerQrSimulatorDialog(
                store: store,
                code: code,
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Interactive phone-framed demo of the worker scanning the QR and creating their own PIN.
class _WorkerQrSimulatorDialog extends StatefulWidget {
  const _WorkerQrSimulatorDialog({
    required this.store,
    required this.code,
  });

  final AdminStore store;
  final ActivationCode code;

  @override
  State<_WorkerQrSimulatorDialog> createState() => _WorkerQrSimulatorDialogState();
}

class _WorkerQrSimulatorDialogState extends State<_WorkerQrSimulatorDialog> {
  // 0 = QR recognized (confirm identity), 1 = create PIN, 2 = confirm PIN, 3 = done
  int _step = 0;
  String _pin1 = '';
  String _pin2 = '';
  String? _error;

  void _pressDigit(String d) {
    setState(() {
      _error = null;
      if (_step == 1) {
        if (_pin1.length < 4) _pin1 += d;
        if (_pin1.length == 4) {
          if (AdminStore.isWeakPin(_pin1)) {
            _error = 'Слишком простой ПИН (например, 1111 или 1234). Придумайте другой.';
            _pin1 = '';
          } else {
            _step = 2;
            _pin2 = '';
          }
        }
      } else if (_step == 2) {
        if (_pin2.length < 4) _pin2 += d;
        if (_pin2.length == 4) {
          if (_pin2 != _pin1) {
            _error = 'ПИН-коды не совпадают. Введите ещё раз.';
            _pin2 = '';
          } else {
            widget.store.completeWorkerActivation(widget.code, _pin1);
            _step = 3;
          }
        }
      }
    });
  }

  void _erase() {
    setState(() {
      _error = null;
      if (_step == 1 && _pin1.isNotEmpty) {
        _pin1 = _pin1.substring(0, _pin1.length - 1);
      } else if (_step == 2 && _pin2.isNotEmpty) {
        _pin2 = _pin2.substring(0, _pin2.length - 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final code = widget.code;
    final activeLen = _step == 1 ? _pin1.length : _pin2.length;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: 430,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AA.black, width: 3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Tag('ЭКРАН ВАХТОВИКА', color: AA.orange),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20, color: AA.gray),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_step == 0) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AA.gray100,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.qr_code_scanner_rounded, size: 20, color: AA.norma),
                        SizedBox(width: 8),
                        Text(
                          'QR-код распознан',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AA.norma),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      code.fullName,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Таб. № ${code.tabNo} · ${code.dept}',
                      style: const TextStyle(fontSize: 14, color: AA.gray),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Код: ${code.code}',
                      style: const TextStyle(fontSize: 13, color: AA.darkGray, fontFeatures: AA.tnum),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Проверьте, что на экране ваша фамилия, и придумайте личный 4-значный ПИН для входа в «Жайлоо».',
                style: TextStyle(fontSize: 14, height: 1.45, color: AA.darkGray),
              ),
              const SizedBox(height: 20),
              Btn(
                'Это я — задать ПИН',
                kind: BtnKind.primary,
                onPressed: () => setState(() => _step = 1),
              ),
            ] else if (_step == 1 || _step == 2) ...[
              Text(
                _step == 1 ? 'Придумайте 4-значный ПИН' : 'Повторите ПИН для проверки',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 4),
              Text(
                code.fullName,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: AA.gray),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < activeLen ? AA.black : AA.gray200,
                      ),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: AA.avariya),
                ),
              ],
              const SizedBox(height: 20),
              _DemoKeypad(onDigit: _pressDigit, onErase: _erase),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AA.gray100,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.verified_rounded, size: 44, color: AA.norma),
                    const SizedBox(height: 12),
                    const Text(
                      'Доступ активирован!',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${code.fullName} вошёл в «Жайлоо» со своим личным ПИН-кодом. '
                      'Одноразовый QR-код ${code.code} аннулирован.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 14, height: 1.45, color: AA.darkGray),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Btn(
                'Готово',
                kind: BtnKind.dark,
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DemoKeypad extends StatelessWidget {
  const _DemoKeypad({required this.onDigit, required this.onErase});

  final ValueChanged<String> onDigit;
  final VoidCallback onErase;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, VoidCallback onTap, {IconData? icon}) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: SizedBox(
            height: 50,
            child: OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AA.gray200),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                foregroundColor: AA.black,
              ),
              child: icon != null
                  ? Icon(icon, size: 20)
                  : Text(label, style: AA.number(20, color: AA.black)),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(children: [
          key('1', () => onDigit('1')),
          key('2', () => onDigit('2')),
          key('3', () => onDigit('3')),
        ]),
        Row(children: [
          key('4', () => onDigit('4')),
          key('5', () => onDigit('5')),
          key('6', () => onDigit('6')),
        ]),
        Row(children: [
          key('7', () => onDigit('7')),
          key('8', () => onDigit('8')),
          key('9', () => onDigit('9')),
        ]),
        Row(children: [
          const Expanded(child: SizedBox()),
          key('0', () => onDigit('0')),
          key('', onErase, icon: Icons.backspace_outlined),
        ]),
      ],
    );
  }
}
