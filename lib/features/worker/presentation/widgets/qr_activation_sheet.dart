import 'package:app_base/core/auth/activation_code.dart';
import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/core/theme/app_colors.dart';
import 'package:app_base/features/worker/state/worker_store.dart';
import 'package:flutter/material.dart';

class QrActivationSheet extends StatefulWidget {
  const QrActivationSheet({required this.store, super.key});

  final WorkerStore store;

  @override
  State<QrActivationSheet> createState() => _QrActivationSheetState();
}

class _QrActivationSheetState extends State<QrActivationSheet> {
  final _codeCtrl = TextEditingController();
  final _pin1Ctrl = TextEditingController();
  final _pin2Ctrl = TextEditingController();

  ActivationCode? _found;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _pin1Ctrl.dispose();
    _pin2Ctrl.dispose();
    super.dispose();
  }

  void _checkCode([String? override]) {
    final raw = (override ?? _codeCtrl.text).trim();
    final match = widget.store.lookupActivationCode(raw);
    if (match == null) {
      setState(() {
        _error = 'Код не найден, уже использован или истёк срок (24 ч.).';
      });
      return;
    }
    setState(() {
      _found = match;
      _error = null;
    });
  }

  void _complete() {
    final code = _found;
    if (code == null) return;
    final p1 = _pin1Ctrl.text.trim();
    final p2 = _pin2Ctrl.text.trim();
    if (p1.length != 4 || int.tryParse(p1) == null) {
      setState(() => _error = 'Введите 4 цифры для ПИН-кода.');
      return;
    }
    if (WorkerStore.isWeakPin(p1)) {
      setState(() => _error = 'Слишком простой ПИН (например, 1111 или 1234). Придумайте другой.');
      return;
    }
    if (p1 != p2) {
      setState(() => _error = 'ПИН-коды не совпадают.');
      return;
    }

    final res = widget.store.activateWithCode(code: code, pin: p1);
    if (res == ActivationResult.ok) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _error = switch (res) {
        ActivationResult.alreadyUsed => 'Этот одноразовый код уже был использован.',
        ActivationResult.invalidOrExpired => 'Срок действия кода истёк (24 ч.). Запросите новый у коменданта.',
        ActivationResult.weakPin => 'Слишком простой ПИН. Придумайте другой.',
        ActivationResult.ok => null,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activeCodes = widget.store.availableActivationCodes;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.qr_code_scanner_rounded, color: c.accent),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Активация по QR-коду',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_found == null) ...[
              Text(
                'Введите короткий 6-значный код с листка заселения или вставьте данные отсканированного QR.',
                style: TextStyle(fontSize: 14, color: c.textMuted),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'Например: K7M-492',
                  prefixIcon: const Icon(Icons.key_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onSubmitted: (_) => _checkCode(),
              ),
              if (activeCodes.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Выданные QR-коды на этом устройстве (демо):',
                  style: TextStyle(fontSize: 12.5, color: c.textMuted),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in activeCodes.take(4))
                      ActionChip(
                        avatar: const Icon(Icons.qr_code_2, size: 16),
                        label: Text('${item.code} · ${item.fullName.split(' ').first}'),
                        onPressed: () {
                          _codeCtrl.text = item.code;
                          _checkCode(item.code);
                        },
                      ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(fontSize: 13.5, color: AA.avariya)),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _checkCode,
                style: FilledButton.styleFrom(
                  backgroundColor: AA.yellow,
                  foregroundColor: AA.ink,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Проверить код', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.verified_outlined, size: 18, color: c.success),
                        const SizedBox(width: 6),
                        Text(
                          'Код ${_found!.code} подтверждён',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.success),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _found!.fullName,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      'Таб. № ${_found!.tabNo} · ${_found!.dept}',
                      style: TextStyle(fontSize: 13.5, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Придумайте личный 4-значный ПИН. Его не знает даже комендант.',
                style: TextStyle(fontSize: 14, color: c.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pin1Ctrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: 'Новый ПИН (4 цифры)',
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pin2Ctrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                decoration: InputDecoration(
                  labelText: 'Повторите ПИН',
                  counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onSubmitted: (_) => _complete(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(fontSize: 13.5, color: AA.avariya)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _complete,
                style: FilledButton.styleFrom(
                  backgroundColor: AA.yellow,
                  foregroundColor: AA.ink,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Сохранить ПИН и войти', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
