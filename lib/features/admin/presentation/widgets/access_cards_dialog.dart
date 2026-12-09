import 'package:app_base/core/auth/activation_code.dart';
import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Every code that is waiting to be scanned, as cards with the room: this is the
/// check-in sheet the commandant hands out with the key. Created by settlement.
class AccessCardsDialog extends StatelessWidget {
  const AccessCardsDialog({required this.store, super.key});

  final AdminStore store;

  String _room(String tab) {
    for (final st in store.stays.values) {
      if (st.personId != tab) continue;
      final i = st.bedId.lastIndexOf('-');
      return i < 0 ? st.bedId : '${st.bedId.substring(0, i)}, кровать ${st.bedId.substring(i + 1)}';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final codes = store.pendingCodes;
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AA.rCard)),
      child: SizedBox(
        width: 980,
        height: 680,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 28, 32, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('КАРТОЧКИ ДОСТУПА · ${codes.length}', style: AA.label()),
              const Spacer(),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 6),
            const Text(
              'Вахтовик сканирует QR или вводит код, сам задаёт ПИН. Код одноразовый, действует 24 часа.',
              style: TextStyle(fontSize: 15, color: AA.gray),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 290,
                  mainAxisExtent: 330,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                ),
                itemCount: codes.length,
                itemBuilder: (_, i) => _Card(code: codes[i], room: _room(codes[i].tabNo)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.code, required this.room});

  final ActivationCode code;
  final String room;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AA.gray200, width: 1.2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(code.fullName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
        Text('Таб. № ${code.tabNo}${room.isEmpty ? '' : ' · $room'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AA.gray)),
        const SizedBox(height: 10),
        Center(child: QrImageView(data: code.qrPayload, size: 170, padding: EdgeInsets.zero)),
        const SizedBox(height: 10),
        Center(
          child: Text(
            code.code,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 2, fontFeatures: [FontFeature.tabularFigures()]),
          ),
        ),
      ]),
    );
  }
}
