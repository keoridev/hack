import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

enum _Tab { returned, placed, none, out }

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  _Tab tab = _Tab.placed;
  String? error;
  String draftQuery = '';
  final _draftSearch = TextEditingController();

  @override
  void dispose() {
    _draftSearch.dispose();
    super.dispose();
  }

  bool _matchesPerson(Person p, String? bedId) {
    final ql = draftQuery.toLowerCase();
    if (ql.isEmpty) return true;
    return p.id.toLowerCase().contains(ql) ||
        p.name.toLowerCase().contains(ql) ||
        p.dept.toLowerCase().contains(ql) ||
        p.shift.toLowerCase().contains(ql) ||
        p.camp.toLowerCase().contains(ql) ||
        (bedId?.toLowerCase().contains(ql) ?? false);
  }

  Future<void> _pick(AdminStore s) async {
    final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
    final f = files.firstOrNull;
    if (f == null) return;
    try {
      s.importBytes(await f.readAsBytes(), f.name);
      setState(() => error = null);
    } catch (e) {
      setState(() => error = 'Файл не читается как Excel (.xlsx): $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final list = s.imported;
    final draft = s.draft;
    if (draft != null && tab == _Tab.placed && draft.placed.isEmpty && draft.noPlace.isNotEmpty) tab = _Tab.none;

    return AdminPage(
      title: 'Пересменка',
      subtitle: list == null
          ? 'Загрузите список отдела кадров: лист «Заезд» и лист «Выезд». Колонки найдём сами.'
          : '${list.fileName} · пересменка ${dmy(list.date)}',
      actions: [
        if (list != null) Btn('Другой файл', kind: BtnKind.ghost, icon: Icons.close, onPressed: s.clearImport),
        if (list != null && draft == null)
          Btn('Запустить расселение',
              icon: Icons.play_arrow_outlined, kind: BtnKind.primary, onPressed: list.blocked ? null : s.runAllocation),
        if (draft != null)
          Btn('Подтвердить расселение', icon: Icons.check, kind: BtnKind.primary, onPressed: () {
            s.confirmDraft();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Расселение подтверждено. Вахтовики видят комнату в приложении.')));
            context.go('/admin');
          }),
      ],
      children: [
        if (error != null) ...[
          Callout(color: AA.avariya, title: 'Ошибка файла', text: error!),
          const SizedBox(height: 24),
        ],
        if (list == null) _Upload(onPick: () => _pick(s)),
        if (list != null) _Quality(list: list),
        if (draft != null) ...[
          const SizedBox(height: 40),
          Rule('Черновик расселения ${dmy(draft.date)}'),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Segments<_Tab>(
                values: _Tab.values,
                value: tab,
                label: (t) => switch (t) {
                  _Tab.returned => 'На свою кровать · ${draft.returned.length}',
                  _Tab.placed => 'Заселены алгоритмом · ${draft.placed.length}',
                  _Tab.none => 'Без места · ${draft.noPlace.length}',
                  _Tab.out => 'Выезжают · ${draft.departed.length}',
                },
                onChanged: (t) => setState(() => tab = t),
              ),
              SizedBox(
                width: 320,
                child: TextField(
                  controller: _draftSearch,
                  onChanged: (v) => setState(() => draftQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Фильтр по таб. №, ФИО, отделу или кровати',
                    prefixIcon: const Icon(Icons.search, color: AA.gray),
                    suffixIcon: draftQuery.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _draftSearch.clear();
                              setState(() => draftQuery = '');
                            },
                            icon: const Icon(Icons.close, size: 18, color: AA.gray),
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ...switch (tab) {
            _Tab.returned => [
                for (final p in draft.returned)
                  if (_matchesPerson(p.person, p.bedId)) _PlacementTile(p: p),
              ],
            _Tab.placed => draft.placed.isEmpty
                ? [const _Empty('Новых и переселяемых нет')]
                : [
                    for (final p in draft.placed)
                      if (_matchesPerson(p.person, p.bedId))
                        _PlacementTile(p: p, open: true),
                  ],
            _Tab.none => draft.noPlace.isEmpty
                ? [const _Empty('Места хватило всем')]
                : [
                    for (final n in draft.noPlace)
                      if (_matchesPerson(n.person, n.corpus)) _NoPlaceTile(n: n),
                  ],
            _Tab.out => [
                SimpleTable(
                  columns: const ['Таб. №', 'ФИО', 'Подразделение', 'Освобождает'],
                  flex: const [1, 3, 3, 2],
                  rows: [
                    for (final d in draft.departed)
                      if (_matchesPerson(d.person, d.bedId))
                        [
                          Cell(d.person.id, number: true),
                          Cell(d.person.name, strong: true),
                          Cell(d.person.dept),
                          Cell(d.bedId ?? 'не числился в кровати', color: d.bedId == null ? AA.gray : AA.black),
                        ],
                  ],
                ),
              ],
          },
        ],
      ],
    );
  }
}

class _Upload extends StatelessWidget {
  const _Upload({required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final byFile = {for (final f in s.forecast) f.result.fileName: f.result};
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 5,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Rule('Загрузка файла'),
          Container(
            height: 460,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: AA.gray100,
              borderRadius: BorderRadius.circular(AA.rCard),
              border: Border.all(color: AA.gray300, width: 1.2),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.upload_file_outlined, size: 48, color: AA.darkGray),
              const SizedBox(height: 16),
              const Text(
                'Список на вахту из отдела кадров',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: 8),
              const Text(
                'Excel .xlsx · листы «Заезд» и «Выезд» · порядок колонок любой',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: AA.gray),
              ),
              const SizedBox(height: 24),
              Btn('Выбрать файл Excel', icon: Icons.folder_open_outlined, kind: BtnKind.primary, onPressed: onPick),
            ]),
          ),
        ]),
      ),
      const SizedBox(width: 24),
      Expanded(
        flex: 6,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Rule('Списки кейса · что внутри каждого файла'),
          Container(
            constraints: const BoxConstraints(maxHeight: 460),
            decoration: BoxDecoration(border: Border.all(color: AA.gray200), borderRadius: BorderRadius.circular(AA.rCard)),
            clipBehavior: Clip.antiAlias,
            child: ListView(shrinkWrap: true, children: [
              for (final f in s.demoFileNames)
                _FileRow(
                  fileName: f,
                  applied: _isApplied(s, f),
                  forecast: byFile[f],
                  onTap: () => s.importDemo(f),
                ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  static bool _isApplied(AdminStore s, String f) {
    final d = parseDate(f);
    return d != null && !d.isAfter(s.appliedUntil);
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({
    required this.fileName,
    required this.applied,
    required this.forecast,
    required this.onTap,
  });

  final String fileName;
  final bool applied;
  final AllocationResult? forecast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = parseDate(fileName);
    final title = d == null ? fileName : '${dayMonth(d)} (${kWeekday[d.weekday]}) · $fileName';
    final res = forecast;
    final incoming = res == null ? 0 : res.returned.length + res.placed.length + res.noPlace.length;
    final sub = applied
        ? 'Пересменка уже применена'
        : res == null
            ? 'Нажмите, чтобы загрузить и проверить'
            : 'Заезд $incoming · выезд ${res.departed.length} · на свою ${res.returned.length} · алгоритмом ${res.placed.length}';
    final shortage = res?.noPlace ?? const <NoPlace>[];

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AA.gray200))),
        child: Row(children: [
          Icon(
            Icons.description_outlined,
            size: 20,
            color: shortage.isNotEmpty ? AA.avariya : AA.norma,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 13, color: AA.gray)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (applied)
            const Tag('применён')
          else if (shortage.isNotEmpty)
            Tag('Без места: ${shortage.length}', color: AA.avariya, filled: true)
          else if (res != null)
            const Tag('Всем хватает', color: AA.norma),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right, size: 20, color: AA.gray),
        ]),
      ),
    );
  }
}

class _Quality extends StatelessWidget {
  const _Quality({required this.list});

  final RotationList list;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final blocks = list.issues.where((i) => i.level == IssueLevel.block).toList();
    final warns = list.issues.where((i) => i.level == IssueLevel.warn).toList();
    final skipped = s.skippedBefore(list.date);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KpiRow(children: [
        Kpi(label: 'Заезжают', value: '${list.arrivals.length}', note: 'лист «Заезд»'),
        Kpi(label: 'Уезжают', value: '${list.departures.length}', note: 'лист «Выезд»'),
        Kpi(label: 'Новые сотрудники', value: '${list.newcomers}', note: 'кровать не закреплена'),
        Kpi(
          label: 'Ошибки',
          value: '${blocks.length}',
          color: blocks.isEmpty ? AA.norma : AA.avariya,
          note: blocks.isEmpty ? 'расселение можно запускать' : 'исправьте файл',
        ),
        Kpi(label: 'Предупреждения', value: '${warns.length}', note: 'не мешают расселению'),
      ]),
      const SizedBox(height: 24),
      if (skipped.isNotEmpty) ...[
        Callout(
          title: 'Есть неподтверждённые пересменки до ${dmy(list.date)}',
          text: '${skipped.map((f) => dm(parseDate(f)!)).join(', ')}: расселение посчитаем с их учётом, чтобы черновик был на реальное состояние этого дня.',
        ),
        const SizedBox(height: 24),
      ],
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Rule('Распознанные колонки'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in list.columns.entries)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(color: AA.gray100, borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(e.key, style: const TextStyle(fontSize: 14)),
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.arrow_forward, size: 14, color: AA.gray)),
                    Text(fieldTitles[e.value] ?? e.value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  ]),
                ),
            ]),
          ]),
        ),
        const SizedBox(width: 24),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Rule('Проверка данных'),
            if (list.issues.isEmpty)
              const Callout(
                color: AA.norma,
                icon: Icons.check_circle_outline,
                title: 'Ошибок нет',
                text: 'ФИО, пол, подразделение, смена и лагерь совпадают со справочником. Дублей нет.',
              ),
            for (final i in list.issues.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(i.level == IssueLevel.block ? Icons.block : Icons.error_outline,
                      size: 20, color: i.level == IssueLevel.block ? AA.avariya : AA.orange),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('${i.sheet}, строка ${i.line}: ${i.text}',
                        style: const TextStyle(fontSize: 14, height: 1.4, color: AA.darkGray)),
                  ),
                ]),
              ),
            if (list.issues.length > 8)
              Text('и ещё ${list.issues.length - 8}', style: const TextStyle(fontSize: 14, color: AA.gray)),
          ]),
        ),
      ]),
    ]);
  }
}

class _PlacementTile extends StatefulWidget {
  const _PlacementTile({required this.p, this.open = false});

  final Placement p;
  final bool open;

  @override
  State<_PlacementTile> createState() => _PlacementTileState();
}

class _PlacementTileState extends State<_PlacementTile> {
  late bool open = widget.open;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return _Tile(
      open: open,
      onTap: () => setState(() => open = !open),
      leading: Text(p.bedId, style: AA.number(20)),
      title: p.person.name,
      sub: '${p.person.id} · ${p.person.dept} · ${p.person.shift.toLowerCase()} смена${p.person.isNew ? ' · новый' : ''}',
      tag: p.why.first.startsWith('Исключение')
          ? const Tag('Исключение', color: AA.orange)
          : p.person.isNew
              ? const Tag('Новый', color: AA.darkGray)
              : null,
      body: _Why(lines: p.why),
    );
  }
}

class _NoPlaceTile extends StatelessWidget {
  const _NoPlaceTile({required this.n});

  final NoPlace n;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    return _Tile(
      open: true,
      border: AA.avariya,
      leading: const Text('—', style: TextStyle(fontSize: 20, color: AA.avariya)),
      title: n.person.name,
      sub: '${n.person.id} · ${n.person.dept} · ${n.person.shift.toLowerCase()} смена · нужен ${n.corpus}',
      tag: const Tag('Без места', color: AA.avariya, filled: true),
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(n.reason, style: const TextStyle(fontSize: 18, height: 1.4, color: AA.black)),
        const SizedBox(height: 12),
        _Why(lines: n.why),
        const SizedBox(height: 16),
        Text('ВАРИАНТЫ РЕШЕНИЯ', style: AA.label()),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final o in n.options)
            Btn(o, small: true, kind: BtnKind.outline, onPressed: () async {
              final repair = RegExp(r'Снять с ремонта (\S+)').firstMatch(o);
              final exc = RegExp(r'Исключение: (\S+),').firstMatch(o);
              if (repair != null) {
                s.liftRepairAndRerun(repair[1]!);
              } else if (exc != null) {
                final reason = await askReason(context,
                    title: 'Заселить в ${exc[1]} по исключению', hint: 'Причина, попадёт в журнал', ok: 'Заселить');
                if (reason == null || reason.isEmpty) return;
                final err = s.placeByException(n, exc[1]!, reason);
                if (err != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
                }
              } else {
                final reason = await askReason(context, title: o, hint: 'Комментарий для отдела кадров', ok: 'Передать в ОК');
                if (reason == null) return;
                s.log.add(LogEntry(DateTime.now(), kAdminUser, 'Запрос в ОК по ${n.person.name}: $o', reason: reason));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Запрос записан в журнал')));
                }
              }
            }),
        ]),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.open,
    required this.leading,
    required this.title,
    required this.sub,
    required this.body,
    this.onTap,
    this.tag,
    this.border,
  });

  final bool open;
  final Widget leading;
  final String title;
  final String sub;
  final Widget body;
  final Widget? tag;
  final VoidCallback? onTap;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border ?? AA.gray200, width: border == null ? 1 : 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(children: [
              SizedBox(width: 130, child: leading),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(fontSize: 14, color: AA.gray)),
                ]),
              ),
              if (tag != null) ...[tag!, const SizedBox(width: 12)],
              if (onTap != null)
                Row(children: [
                  Text(open ? 'Скрыть' : 'Почему', style: const TextStyle(fontSize: 14, color: AA.darkGray)),
                  Icon(open ? Icons.expand_less : Icons.expand_more, color: AA.darkGray),
                ]),
            ]),
          ),
        ),
        if (open)
          Container(
            padding: const EdgeInsets.fromLTRB(170, 0, 20, 18),
            child: body,
          ),
      ]),
    );
  }
}

class _Why extends StatelessWidget {
  const _Why({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 5), child: Cross(size: 9, color: AA.orange)),
                const SizedBox(width: 10),
                Expanded(child: Text(l, style: const TextStyle(fontSize: 15, height: 1.4, color: AA.darkGray))),
              ]),
            ),
        ],
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Panel(
        child: Row(children: [
          const Icon(Icons.check_circle_outline, color: AA.norma),
          const SizedBox(width: 12),
          Text(text, style: const TextStyle(fontSize: 16)),
        ]),
      );
}
