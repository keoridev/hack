import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

enum _Tab { returned, placed, none, out }

enum _FileTab { arrivals, departures, newcomers, issues }

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  _Tab tab = _Tab.placed;
  _FileTab fileTab = _FileTab.arrivals;
  String? error;

  // Visible Loader state for Windows file picking, parsing, and allocation.
  String? _loadingStage;
  String? _loadingFile;

  // Filters for the uploaded file preview (before/after allocation).
  String fileQuery = '';
  String? fileCamp;
  String? fileShift;
  final _fileSearch = TextEditingController();

  // Filters for the allocation draft.
  String draftQuery = '';
  String? draftCamp;
  String? draftShift;
  final _draftSearch = TextEditingController();

  bool get _isBusy => _loadingStage != null;

  @override
  void dispose() {
    _fileSearch.dispose();
    _draftSearch.dispose();
    super.dispose();
  }

  bool _matchesPerson(Person p, String? bedId) {
    if (draftCamp != null && p.camp != draftCamp) return false;
    if (draftShift != null && p.shift != draftShift) return false;
    final ql = draftQuery.toLowerCase();
    if (ql.isEmpty) return true;
    return p.id.toLowerCase().contains(ql) ||
        p.name.toLowerCase().contains(ql) ||
        p.dept.toLowerCase().contains(ql) ||
        p.shift.toLowerCase().contains(ql) ||
        p.camp.toLowerCase().contains(ql) ||
        (bedId?.toLowerCase().contains(ql) ?? false);
  }

  bool _matchesRow(RotationRow r) {
    if (fileCamp != null && r.camp != fileCamp) return false;
    if (fileShift != null && r.shift != fileShift) return false;
    final ql = fileQuery.toLowerCase();
    if (ql.isEmpty) return true;
    return r.tab.toLowerCase().contains(ql) ||
        r.name.toLowerCase().contains(ql) ||
        r.dept.toLowerCase().contains(ql) ||
        r.position.toLowerCase().contains(ql) ||
        r.shift.toLowerCase().contains(ql) ||
        r.camp.toLowerCase().contains(ql) ||
        r.note.toLowerCase().contains(ql);
  }

  bool _matchesIssue(ImportIssue issue) {
    final ql = fileQuery.toLowerCase();
    if (ql.isEmpty) return true;
    return issue.sheet.toLowerCase().contains(ql) ||
        issue.text.toLowerCase().contains(ql) ||
        issue.line.toString().contains(ql);
  }

  Future<void> _pick(AdminStore s) async {
    if (_isBusy) return;
    setState(() {
      _loadingStage = 'Открываем диалог выбора файла…';
      _loadingFile = null;
      error = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );
      final f = files.firstOrNull;
      if (f == null) {
        if (mounted) setState(() => _loadingStage = null);
        return;
      }
      setState(() {
        _loadingStage = 'Читаем и проверяем листы «Заезд» и «Выезд»…';
        _loadingFile = f.name;
      });
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final bytes = await f.readAsBytes();
      if (!mounted) return;
      s.importBytes(bytes, f.name);
      setState(() {
        _loadingStage = null;
        _loadingFile = null;
        error = null;
        fileTab = _FileTab.arrivals;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStage = null;
        _loadingFile = null;
        error = 'Файл не читается как Excel (.xlsx): $e';
      });
    }
  }

  Future<void> _importDemo(AdminStore s, String fileName) async {
    if (_isBusy) return;
    setState(() {
      _loadingStage = 'Загружаем и проверяем список пересменки…';
      _loadingFile = fileName;
      error = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;
    try {
      s.importDemo(fileName);
      setState(() {
        _loadingStage = null;
        _loadingFile = null;
        fileTab = _FileTab.arrivals;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingStage = null;
        _loadingFile = null;
        error = 'Ошибка при разборе $fileName: $e';
      });
    }
  }

  Future<void> _runAllocation(AdminStore s) async {
    if (_isBusy) return;
    setState(() {
      _loadingStage = 'Рассчитываем расселение по правилам лагеря…';
      _loadingFile = s.imported?.fileName;
    });
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (!mounted) return;
    s.runAllocation();
    setState(() {
      _loadingStage = null;
      _loadingFile = null;
    });
  }

  void _resetFileFilters() {
    _fileSearch.clear();
    setState(() {
      fileQuery = '';
      fileCamp = null;
      fileShift = null;
    });
  }

  void _resetDraftFilters() {
    _draftSearch.clear();
    setState(() {
      draftQuery = '';
      draftCamp = null;
      draftShift = null;
    });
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
        if (list != null)
          Btn(
            'Другой файл',
            kind: BtnKind.ghost,
            icon: Icons.close,
            onPressed: _isBusy ? null : s.clearImport,
          ),
        if (list != null && draft == null)
          Btn(
            'Запустить расселение',
            icon: Icons.play_arrow_outlined,
            kind: BtnKind.primary,
            onPressed: (_isBusy || list.blocked) ? null : () => _runAllocation(s),
          ),
        if (draft != null)
          Btn(
            'Подтвердить расселение',
            icon: Icons.check,
            kind: BtnKind.primary,
            onPressed: _isBusy
                ? null
                : () {
                    s.confirmDraft();
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Расселение подтверждено. Вахтовики видят комнату в приложении.')));
                    context.go('/admin');
                  },
          ),
      ],
      children: [
        if (_loadingStage != null) ...[
          _LoaderBanner(stage: _loadingStage!, fileName: _loadingFile),
          const SizedBox(height: 24),
        ],
        if (error != null) ...[
          Callout(color: AA.avariya, title: 'Ошибка файла', text: error!),
          const SizedBox(height: 24),
        ],
        if (list == null)
          _Upload(
            busy: _isBusy,
            onPick: () => _pick(s),
            onDemoTap: (f) => _importDemo(s, f),
          ),
        if (list != null) ...[
          _Quality(list: list),
          const SizedBox(height: 36),
          _UploadedRowsSection(
            list: list,
            tab: fileTab,
            query: fileQuery,
            camp: fileCamp,
            shift: fileShift,
            searchController: _fileSearch,
            matchesRow: _matchesRow,
            matchesIssue: _matchesIssue,
            onTabChanged: (t) => setState(() => fileTab = t),
            onQueryChanged: (q) => setState(() => fileQuery = q),
            onCampChanged: (c) => setState(() => fileCamp = c),
            onShiftChanged: (sh) => setState(() => fileShift = sh),
            onReset: _resetFileFilters,
          ),
        ],
        if (draft != null) ...[
          const SizedBox(height: 40),
          Rule('Черновик расселения ${dmy(draft.date)}'),
          Wrap(
            spacing: 12,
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
                width: 300,
                child: TextField(
                  controller: _draftSearch,
                  onChanged: (v) => setState(() => draftQuery = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Таб. №, ФИО, отдел или кровать',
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
              Segments<String?>(
                values: const [null, kPioneer, kCamp2700],
                value: draftCamp,
                label: (v) => v == null ? 'Все лагеря' : campShort(v),
                onChanged: (v) => setState(() => draftCamp = v),
              ),
              Segments<String?>(
                values: const [null, 'Дневная', 'Ночная'],
                value: draftShift,
                label: (v) => v ?? 'Все смены',
                onChanged: (v) => setState(() => draftShift = v),
              ),
              if (draftQuery.isNotEmpty || draftCamp != null || draftShift != null)
                Btn(
                  'Сбросить',
                  small: true,
                  kind: BtnKind.ghost,
                  icon: Icons.filter_alt_off_outlined,
                  onPressed: _resetDraftFilters,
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

class _LoaderBanner extends StatelessWidget {
  const _LoaderBanner({required this.stage, this.fileName});

  final String stage;
  final String? fileName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AA.gray100,
        borderRadius: BorderRadius.circular(AA.rCard),
        border: Border.all(color: AA.orange, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: AA.orange),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stage,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AA.black),
                    ),
                    if (fileName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Файл: $fileName',
                        style: const TextStyle(fontSize: 13, color: AA.gray),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: const LinearProgressIndicator(
              minHeight: 5,
              backgroundColor: AA.gray200,
              color: AA.orange,
            ),
          ),
        ],
      ),
    );
  }
}

class _Upload extends StatelessWidget {
  const _Upload({
    required this.busy,
    required this.onPick,
    required this.onDemoTap,
  });

  final bool busy;
  final VoidCallback onPick;
  final ValueChanged<String> onDemoTap;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final byFile = {for (final f in s.forecast) f.result.fileName: f.result};

    final dropZone = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
          Btn(
            busy ? 'Загрузка…' : 'Выбрать файл Excel',
            icon: Icons.folder_open_outlined,
            kind: BtnKind.primary,
            onPressed: busy ? null : onPick,
          ),
        ]),
      ),
    ]);

    final demoList = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
              onTap: busy ? () {} : () => onDemoTap(f),
            ),
        ]),
      ),
    ]);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 920) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              dropZone,
              const SizedBox(height: 28),
              demoList,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: dropZone),
            const SizedBox(width: 24),
            Expanded(flex: 6, child: demoList),
          ],
        );
      },
    );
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
      LayoutBuilder(
        builder: (context, constraints) {
          final colsBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
          ]);

          final checkBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
          ]);

          if (constraints.maxWidth < 860) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                colsBlock,
                const SizedBox(height: 24),
                checkBlock,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: colsBlock),
              const SizedBox(width: 24),
              Expanded(child: checkBlock),
            ],
          );
        },
      ),
    ]);
  }
}

class _UploadedRowsSection extends StatelessWidget {
  const _UploadedRowsSection({
    required this.list,
    required this.tab,
    required this.query,
    required this.camp,
    required this.shift,
    required this.searchController,
    required this.matchesRow,
    required this.matchesIssue,
    required this.onTabChanged,
    required this.onQueryChanged,
    required this.onCampChanged,
    required this.onShiftChanged,
    required this.onReset,
  });

  final RotationList list;
  final _FileTab tab;
  final String query;
  final String? camp;
  final String? shift;
  final TextEditingController searchController;
  final bool Function(RotationRow) matchesRow;
  final bool Function(ImportIssue) matchesIssue;
  final ValueChanged<_FileTab> onTabChanged;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String?> onCampChanged;
  final ValueChanged<String?> onShiftChanged;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final newcomersList = list.arrivals.where((r) => r.isNew).toList();
    final filteredRows = switch (tab) {
      _FileTab.arrivals => list.arrivals.where(matchesRow).toList(),
      _FileTab.departures => list.departures.where(matchesRow).toList(),
      _FileTab.newcomers => newcomersList.where(matchesRow).toList(),
      _FileTab.issues => const <RotationRow>[],
    };
    final filteredIssues = tab == _FileTab.issues
        ? list.issues.where(matchesIssue).toList()
        : const <ImportIssue>[];
    final hasFilters = query.isNotEmpty || camp != null || shift != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Rule(
          'Содержимое загруженного файла',
          trailing: Text(
            tab == _FileTab.issues
                ? 'Показано ${filteredIssues.length} из ${list.issues.length}'
                : 'Показано ${filteredRows.length}',
            style: const TextStyle(fontSize: 13, color: AA.gray, fontFeatures: AA.tnum),
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Segments<_FileTab>(
              values: _FileTab.values,
              value: tab,
              label: (t) => switch (t) {
                _FileTab.arrivals => 'Заезд · ${list.arrivals.length}',
                _FileTab.departures => 'Выезд · ${list.departures.length}',
                _FileTab.newcomers => 'Новые · ${newcomersList.length}',
                _FileTab.issues => 'Замечания · ${list.issues.length}',
              },
              onChanged: onTabChanged,
            ),
            SizedBox(
              width: 300,
              child: TextField(
                controller: searchController,
                onChanged: (v) => onQueryChanged(v.trim()),
                decoration: InputDecoration(
                  hintText: tab == _FileTab.issues
                      ? 'Поиск по листу, строке или тексту'
                      : 'Таб. №, ФИО, отдел или примечание',
                  prefixIcon: const Icon(Icons.search, color: AA.gray),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            searchController.clear();
                            onQueryChanged('');
                          },
                          icon: const Icon(Icons.close, size: 18, color: AA.gray),
                        ),
                ),
              ),
            ),
            if (tab != _FileTab.issues) ...[
              Segments<String?>(
                values: const [null, kPioneer, kCamp2700],
                value: camp,
                label: (v) => v == null ? 'Все лагеря' : campShort(v),
                onChanged: onCampChanged,
              ),
              Segments<String?>(
                values: const [null, 'Дневная', 'Ночная'],
                value: shift,
                label: (v) => v ?? 'Все смены',
                onChanged: onShiftChanged,
              ),
            ],
            if (hasFilters)
              Btn(
                'Сбросить',
                small: true,
                kind: BtnKind.ghost,
                icon: Icons.filter_alt_off_outlined,
                onPressed: onReset,
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (tab == _FileTab.issues)
          filteredIssues.isEmpty
              ? const _Empty('Замечаний по фильтру не найдено')
              : SimpleTable(
                  columns: const ['Уровень', 'Лист', 'Строка', 'Описание'],
                  flex: const [2, 2, 1, 6],
                  rows: [
                    for (final i in filteredIssues.take(50))
                      [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Tag(
                            i.level == IssueLevel.block ? 'Ошибка' : 'Предупреждение',
                            color: i.level == IssueLevel.block ? AA.avariya : AA.orange,
                            filled: i.level == IssueLevel.block,
                          ),
                        ),
                        Cell(i.sheet),
                        Cell('${i.line}', number: true),
                        Cell(i.text),
                      ],
                  ],
                )
        else if (filteredRows.isEmpty)
          const Panel(
            child: Text(
              'По выбранным фильтрам записей нет.',
              style: TextStyle(fontSize: 15, color: AA.gray),
            ),
          )
        else ...[
          SimpleTable(
            columns: const ['Таб. №', 'ФИО', 'Подразделение', 'Смена', 'Лагерь', 'Примечание'],
            flex: const [1, 3, 3, 2, 2, 2],
            rows: [
              for (final r in filteredRows.take(50))
                [
                  Cell(r.tab, number: true),
                  Cell(r.name, strong: true, sub: r.isNew ? 'новый' : null),
                  Cell(r.dept, sub: r.position.isEmpty ? null : r.position),
                  Cell(r.shift),
                  Cell(campShort(r.camp)),
                  Cell(r.note.isEmpty ? '—' : r.note, color: r.note.isEmpty ? AA.gray : AA.black),
                ],
            ],
          ),
          if (filteredRows.length > 50)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Показаны первые 50 записей из ${filteredRows.length}. Уточните фильтр для быстрого поиска.',
                style: const TextStyle(fontSize: 13, color: AA.gray),
              ),
            ),
        ],
      ],
    );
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
