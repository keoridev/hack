import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/presentation/pages/overview_page.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:flutter/material.dart';

/// Corpus plan: floors → rooms → beds. The women's floor is a block of its own.
class RoomsPage extends StatefulWidget {
  const RoomsPage({this.camp, this.corpus, super.key});

  final String? camp;
  final String? corpus;

  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  late String camp = widget.camp ?? kPioneer;
  late String? corpus = widget.corpus;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final corpora = s.corpora(camp);
    final cur = corpora.contains(corpus) ? corpus! : corpora.first;
    final rooms = s.model.rooms.where((r) => r.camp == camp && r.corpus == cur).toList();
    final floors = {for (final r in rooms) r.floor}.toList()..sort();
    final c = s.count(camp: camp, corpus: cur);

    return AdminPage(
      title: 'Номерной фонд',
      subtitle: 'Корпус $cur · ${kCorpusWho[cur] ?? ''} · мест ${c.total}, занято ${c.busy}, свободно ${c.free}'
          '${c.repair > 0 ? ', на ремонте ${c.repair}' : ''}',
      children: [
        Row(children: [
          Segments<String>(
            values: const [kPioneer, kCamp2700],
            value: camp,
            label: (v) => v == kPioneer ? 'Пионерский лагерь' : 'Лагерь 2700',
            onChanged: (v) => setState(() {
              camp = v;
              corpus = null;
            }),
          ),
          const SizedBox(width: 16),
          Segments<String>(values: corpora, value: cur, label: (v) => v, onChanged: (v) => setState(() => corpus = v)),
          const Spacer(),
          const _Legend(),
        ]),
        const SizedBox(height: 32),
        for (final f in floors) _Floor(rooms: rooms.where((r) => r.floor == f).toList(), floor: f),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData i, String t, [Color c = AA.darkGray]) => Padding(
          padding: const EdgeInsets.only(left: 18),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 18, color: c),
            const SizedBox(width: 6),
            Text(t, style: const TextStyle(fontSize: 14, color: AA.darkGray)),
          ]),
        );
    return Row(children: [
      item(Icons.wb_sunny_outlined, 'дневная'),
      item(Icons.nightlight_outlined, 'ночная'),
      item(Icons.luggage_outlined, 'гость'),
      item(Icons.circle_outlined, 'свободно', AA.norma),
    ]);
  }
}

class _Floor extends StatelessWidget {
  const _Floor({required this.rooms, required this.floor});

  final List<Room> rooms;
  final int floor;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final female = rooms.every((r) => r.female);
    final beds = [for (final r in rooms) ...?s.model.bedsByRoom[r.id]];
    final busy = beds.where((b) => s.stays.containsKey(b.id)).length;
    final grid = Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [for (final r in rooms) _RoomCard(room: r)],
    );
    final head = Row(children: [
      if (female) ...[const Icon(Icons.woman_outlined, color: AA.orange, size: 22), const SizedBox(width: 6)],
      Text('$floor этаж${female ? ' · женский' : ''}'.toUpperCase(), style: AA.label(female ? AA.orange : AA.gray)),
      const SizedBox(width: 14),
      Text('${rooms.length} комнат · занято $busy из ${beds.length}',
          style: const TextStyle(fontSize: 14, color: AA.gray, fontFeatures: AA.tnum)),
      const SizedBox(width: 14),
      Expanded(child: Container(height: 1, color: female ? AA.orange.withValues(alpha: 0.4) : AA.gray200)),
      const Padding(padding: EdgeInsets.only(left: 10), child: Cross()),
    ]);
    if (!female) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 36),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [head, const SizedBox(height: 16), grid]),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 36),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AA.yellowSoft.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AA.rCard),
        border: Border.all(color: AA.yellow.withValues(alpha: 0.6)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        head,
        const SizedBox(height: 10),
        const Text(
          'Правило 4: сюда селятся все женщины лагеря — сотрудницы любых служб и гостьи. Мужчин на этаж не селим. '
          'Правило сильнее профиля: женщина-ИТР живёт здесь, а не в П1.',
          style: TextStyle(fontSize: 14, height: 1.45, color: AA.darkGray),
        ),
        const SizedBox(height: 18),
        grid,
      ]),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final beds = s.model.bedsByRoom[room.id] ?? const <Bed>[];
    final shift = beds.map((b) => s.stays[b.id]).whereType<Stay>().map((st) => s.people[st.personId]).whereType<Person>()
        .where((p) => !p.isGuest).firstOrNull?.shift;
    return SizedBox(
      width: 236,
      child: Material(
        color: room.repair ? AA.gray100 : Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showDialog<void>(context: context, builder: (_) => AdminScope(store: s, child: _RoomDialog(room: room))),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: room.repair ? AA.gray300 : AA.gray200),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(room.short, style: AA.number(22)),
                const SizedBox(width: 8),
                if (shift != null)
                  Icon(shift == 'Ночная' ? Icons.nightlight_outlined : Icons.wb_sunny_outlined, size: 18, color: AA.darkGray),
                const Spacer(),
                if (room.repair) const Tag('Ремонт', color: AA.avariya),
                if (!room.repair) Text('${room.places} м.', style: const TextStyle(fontSize: 13, color: AA.gray)),
              ]),
              const SizedBox(height: 10),
              for (final b in beds) _BedLine(bed: b, repair: room.repair),
            ]),
          ),
        ),
      ),
    );
  }
}

class _BedLine extends StatelessWidget {
  const _BedLine({required this.bed, required this.repair});

  final Bed bed;
  final bool repair;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final st = s.stays[bed.id];
    final p = st == null ? null : s.people[st.personId];
    final IconData icon;
    final String text;
    var color = AA.black;
    if (p != null) {
      icon = p.isGuest ? Icons.luggage_outlined : p.night ? Icons.nightlight_outlined : Icons.wb_sunny_outlined;
      text = _short(p.name);
    } else if (repair) {
      icon = Icons.construction_outlined;
      text = 'закрыта';
      color = AA.gray;
    } else {
      icon = Icons.circle_outlined;
      text = 'свободно';
      color = AA.norma;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        SizedBox(width: 18, child: Text('${bed.number}', style: const TextStyle(fontSize: 13, color: AA.gray, fontFeatures: AA.tnum))),
        Icon(icon, size: 16, color: p == null ? color : AA.darkGray),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: color, fontWeight: st?.source == StaySource.algorithm ? FontWeight.w500 : FontWeight.w400)),
        ),
        if (st?.source == StaySource.algorithm || st?.source == StaySource.manual)
          const Tooltip(message: 'Заселён алгоритмом / вручную', child: Cross(size: 9, color: AA.orange)),
      ]),
    );
  }

  static String _short(String fio) {
    final p = fio.split(' ');
    return p.length > 1 ? '${p[0]} ${p[1][0]}.' : fio;
  }
}

class _RoomDialog extends StatefulWidget {
  const _RoomDialog({required this.room});

  final Room room;

  @override
  State<_RoomDialog> createState() => _RoomDialogState();
}

class _RoomDialogState extends State<_RoomDialog> {
  String? error;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final r = widget.room;
    final beds = s.model.bedsByRoom[r.id] ?? const <Bed>[];
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AA.rCard)),
      titlePadding: const EdgeInsets.fromLTRB(28, 28, 28, 0),
      contentPadding: const EdgeInsets.fromLTRB(28, 16, 28, 8),
      title: Row(children: [
        Text('Комната ${r.id}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w400)),
        const Spacer(),
        if (r.female) const Padding(padding: EdgeInsets.only(left: 8), child: Tag('Женский этаж', color: AA.orange)),
        if (r.repair) const Padding(padding: EdgeInsets.only(left: 8), child: Tag('На ремонте', color: AA.avariya)),
      ]),
      content: SizedBox(
        width: 620,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${campShort(r.camp)} · корпус ${r.corpus} · ${r.floor} этаж · ${r.places} места',
              style: const TextStyle(fontSize: 15, color: AA.gray)),
          const SizedBox(height: 20),
          for (final b in beds) _bedBlock(context, s, b),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: const TextStyle(color: AA.avariya, fontSize: 14)),
          ],
        ]),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
      actions: [
        Btn(r.repair ? 'Снять с ремонта' : 'Закрыть на ремонт',
            icon: Icons.construction_outlined,
            kind: r.repair ? BtnKind.outline : BtnKind.danger, onPressed: () async {
          final reason = await askReason(context,
              title: r.repair ? 'Снять ${r.id} с ремонта' : 'Закрыть ${r.id} на ремонт', hint: 'Причина, попадёт в журнал');
          if (reason == null) return;
          setState(() => error = s.toggleRepair(r, reason: reason));
        }),
        Btn('Готово', kind: BtnKind.dark, onPressed: () => Navigator.pop(context)),
      ],
    );
  }

  Widget _bedBlock(BuildContext context, AdminStore s, Bed b) {
    final st = s.stays[b.id];
    final p = st == null ? null : s.people[st.personId];
    final fixed = s.people[b.fixedTab];
    final partner = s.people[b.partnerTab];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AA.gray100, borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 90, child: Text(b.id, style: AA.number(16))),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (p == null)
              const Text('Свободно', style: TextStyle(fontSize: 16, color: AA.norma, fontWeight: FontWeight.w500))
            else ...[
              Text('${p.name} · ${p.id}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              Text(
                p.isGuest
                    ? 'Гость · ${p.dept} · до ${dmy(st!.to)}'
                    : '${p.dept} · ${p.position} · ${p.shift.toLowerCase()} · ${dm(st!.from)}–${dm(st.to)}',
                style: const TextStyle(fontSize: 14, color: AA.gray),
              ),
              for (final w in st.why)
                Text('+ $w', style: const TextStyle(fontSize: 13, height: 1.4, color: AA.darkGray)),
            ],
            if (fixed != null) ...[
              const SizedBox(height: 6),
              Text('Закреплена: ${fixed.name} (${fixed.id})${partner != null ? ' / сменщик ${partner.name} (${partner.id})' : ''}',
                  style: const TextStyle(fontSize: 13, color: AA.gray)),
            ],
          ]),
        ),
        if (p != null)
          Btn('Выселить', small: true, kind: BtnKind.ghost, onPressed: () async {
            final reason = await askReason(context, title: 'Выселить ${p.name}', hint: 'Причина, попадёт в журнал', ok: 'Выселить');
            if (reason == null) return;
            s.evict(b.id, reason: reason);
            setState(() {});
          }),
      ]),
    );
  }
}
