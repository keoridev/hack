import 'dart:async';

import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/presentation/widgets/access_cards_dialog.dart';
import 'package:app_base/features/admin/presentation/widgets/qr_access_dialog.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/worker/data/mock_data.dart';
import 'package:flutter/material.dart';

enum _Filter { all, none, pending, active, blocked, onSite }

class AccessPage extends StatefulWidget {
  const AccessPage({super.key});

  @override
  State<AccessPage> createState() => _AccessPageState();
}

class _AccessPageState extends State<AccessPage> {
  String q = '';
  _Filter filter = _Filter.all;
  Timer? _debounce;
  final _ctrl = TextEditingController();
  Object? _key;
  List<Person> _rows = const [];

  static final _demoTabs = {for (final w in kWorkers) w.tabNo};

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _filter(AdminStore s) {
    final key = (q, filter, s.version);
    if (key == _key) return;
    _key = key;
    final onSite = {for (final st in s.stays.values) st.personId};
    final ql = q.toLowerCase();
    _rows = [
      for (final p in s.people.values)
        if (!p.isGuest &&
            switch (filter) {
              _Filter.all => true,
              _Filter.none => s.pinStatus(p.id) == PinStatus.none,
              _Filter.pending => s.activeCodeFor(p.id) != null && s.pinStatus(p.id) == PinStatus.none,
              _Filter.active => s.pinStatus(p.id) == PinStatus.active,
              _Filter.blocked => s.pinStatus(p.id) == PinStatus.blocked,
              _Filter.onSite =>
                onSite.contains(p.id) && s.pinStatus(p.id) == PinStatus.none,
            } &&
            (ql.isEmpty ||
                p.id.toLowerCase().contains(ql) ||
                p.name.toLowerCase().contains(ql) ||
                p.dept.toLowerCase().contains(ql) ||
                p.position.toLowerCase().contains(ql) ||
                campShort(p.camp).toLowerCase().contains(ql)))
          p,
    ]..sort((a, b) {
        final d = (_demoTabs.contains(b.id) ? 1 : 0)
            .compareTo(_demoTabs.contains(a.id) ? 1 : 0);
        return d != 0 ? d : a.id.compareTo(b.id);
      });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _ctrl.clear();
    setState(() => q = '');
  }

  Future<void> _issueQrAccess(AdminStore s, Person p) async {
    final had = s.pinStatus(p.id) != PinStatus.none;
    if (had) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AA.rCard),
          ),
          title: Text(
            'Выдать новый QR-доступ: ${p.name}?',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w400),
          ),
          content: const SizedBox(
            width: 440,
            child: Text(
              'Подойдёт, если сотрудник потерял телефон или забыл ПИН. '
              'Новый одноразовый код действует 24 часа, после активации старый ПИН будет заменён.',
              style: TextStyle(
                fontSize: 16,
                height: 1.45,
                color: AA.darkGray,
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          actions: [
            Btn(
              'Отмена',
              kind: BtnKind.ghost,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            Btn(
              'Выдать новый QR',
              kind: BtnKind.dark,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    final code = s.issueActivationCode(p.id);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => QrAccessDialog(store: s, person: p, code: code),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    _filter(s);
    final all = s.people.values.where((p) => !p.isGuest).length;
    final active = s.pins.values.where((r) => !r.blocked).length;
    final pendingQr = s.activationCodes.values
        .where((c) => c.isValidAt(DateTime.now()))
        .length;
    final blocked = s.pins.values.where((r) => r.blocked).length;
    return AdminListPage(
      title: 'Доступ и QR-активация',
      subtitle:
          'Коды готовятся сами при подтверждении расселения. Вручную выдают только тем, кто потерял телефон. Сотрудник сам придумывает свой ПИН.',
      header: [
        KpiRow(
          children: [
            Kpi(
              label: 'Доступ активен',
              value: '$active',
              color: AA.norma,
              note: 'ПИН задан сотрудником',
            ),
            Kpi(
              label: 'Ждут активации QR',
              value: '$pendingQr',
              color: pendingQr > 0 ? AA.orange : null,
              note: 'код действует 24 часа',
            ),
            Kpi(
              label: 'Без доступа',
              value: '${(all - active - blocked).clamp(0, all)}',
              note: 'ещё не получали QR',
            ),
            Kpi(
              label: 'Блок',
              value: '$blocked',
              color: blocked > 0 ? AA.avariya : null,
              note: 'уволен, потерял телефон',
            ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'ПИН никто не диктует и не передаёт: комендант показывает QR или короткий код на 24 ч., '
          'вахтовик сканирует его, проверяет свою фамилию и сам задаёт 4 цифры.',
          style: TextStyle(fontSize: 15, color: AA.gray),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 340,
              child: TextField(
                controller: _ctrl,
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(
                    const Duration(milliseconds: 140),
                    () => setState(() => q = v.trim()),
                  );
                },
                decoration: InputDecoration(
                  hintText: 'Таб. №, ФИО или подразделение',
                  prefixIcon: const Icon(Icons.search, color: AA.gray),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close, size: 18, color: AA.gray),
                        ),
                ),
              ),
            ),
            Segments<_Filter>(
              values: _Filter.values,
              value: filter,
              label: (v) => switch (v) {
                _Filter.all => 'Все',
                _Filter.none => 'Без ПИН',
                _Filter.pending => 'Ждут QR · $pendingQr',
                _Filter.active => 'Выдан',
                _Filter.blocked => 'Заблокирован',
                _Filter.onSite => 'На объекте без ПИН',
              },
              onChanged: (v) => setState(() => filter = v),
            ),
            if (pendingQr > 0)
              Btn(
                'Карточки доступа · $pendingQr',
                icon: Icons.qr_code_2,
                kind: BtnKind.dark,
                onPressed: () => unawaited(showDialog<void>(context: context, builder: (_) => AccessCardsDialog(store: s))),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      table: VirtualTable(
        columns: const [
          'Таб. №',
          'ФИО',
          'Подразделение',
          'Статус',
          'Выдан',
          'Действия',
        ],
        flex: const [2, 4, 4, 3, 3, 9],
        count: _rows.length,
        rowHeight: 68,
        row: (i) {
          final p = _rows[i];
          final st = s.pinStatus(p.id);
          final rec = s.pins[p.id];
          final pendingCode = s.activeCodeFor(p.id);
          return [
            Cell(p.id, number: true),
            Cell(
              p.name,
              strong: true,
              sub: _demoTabs.contains(p.id)
                  ? 'демо-пользователь приложения'
                  : null,
            ),
            Cell(p.dept, sub: campShort(p.camp)),
            Align(
              alignment: Alignment.centerLeft,
              child: switch (st) {
                PinStatus.none => pendingCode != null
                    ? Tag('QR · ${pendingCode.code}', color: AA.orange)
                    : const Tag('Нет доступа'),
                PinStatus.active => const Tag('Активен', color: AA.norma),
                PinStatus.blocked =>
                  const Tag('Заблокирован', color: AA.avariya, filled: true),
              },
            ),
            Cell(
              rec != null
                  ? '${dm(rec.issued)} ${hm(rec.issued)}'
                  : pendingCode != null
                      ? 'QR до ${hm(pendingCode.expiresAt)}'
                      : '—',
              number: true,
              color: rec == null && pendingCode == null ? AA.lightGray : AA.black,
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Btn(
                    st == PinStatus.none ? 'Выдать доступ' : 'Новый QR',
                    small: true,
                    icon: Icons.qr_code_2,
                    kind: st == PinStatus.none ? BtnKind.primary : BtnKind.outline,
                    onPressed: () => unawaited(_issueQrAccess(s, p)),
                  ),
                  if (st != PinStatus.none) ...[
                    const SizedBox(width: 8),
                    Btn(
                      st == PinStatus.blocked
                          ? 'Разблокировать'
                          : 'Заблокировать',
                      small: true,
                      kind: st == PinStatus.blocked
                          ? BtnKind.ghost
                          : BtnKind.danger,
                      onPressed: () async {
                        final reason = await askReason(
                          context,
                          title: st == PinStatus.blocked
                              ? 'Разблокировать ${p.name}'
                              : 'Заблокировать вход ${p.name}',
                          hint: 'Причина, попадёт в журнал',
                        );
                        if (reason == null) return;
                        s.setBlocked(
                          p.id,
                          st != PinStatus.blocked,
                          reason: reason,
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ];
        },
      ),
    );
  }
}
