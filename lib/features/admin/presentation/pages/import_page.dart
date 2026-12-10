import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:desktop_drop/desktop_drop.dart';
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
  String? fileSex;
  final _fileSearch = TextEditingController();

  // Filters for the allocation draft.
  String draftQuery = '';
  String? draftCamp;
  String? draftShift;
  String? draftSex;
  final _draftSearch = TextEditingController();
  final _draftKey = GlobalKey();

  bool get _isBusy => _loadingStage != null;

  // After allocation the file check folds away under the draft.
  bool showFile = false;

  @override
  void dispose() {
    _fileSearch.dispose();
    _draftSearch.dispose();
    super.dispose();
  }

  bool _matchesPerson(Person p, String? bedId) {
    if (draftCamp != null && p.camp != draftCamp) return false;
    if (draftShift != null && p.shift != draftShift) return false;
    if (draftSex != null && p.sex != draftSex) return false;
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
    if (fileSex != null && r.sex != fileSex) return false;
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

  Future<void> _importDropped(AdminStore s, List<DropItem> files) async {
    if (_isBusy || files.isEmpty) return;
    final item = files
            .where((f) => f.name.toLowerCase().endsWith('.xlsx'))
            .firstOrNull ??
        files.first;
    if (!item.name.toLowerCase().endsWith('.xlsx')) {
      setState(() {
        error = 'Поддерживаются только файлы Excel (.xlsx). Вы перетащили: ${item.name}';
      });
      return;
    }
    setState(() {
      _loadingStage = 'Читаем и проверяем листы «Заезд» и «Выезд»…';
      _loadingFile = item.name;
      error = null;
    });
    try {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final bytes = await item.readAsBytes();
      if (!mounted) return;
      s.importBytes(bytes, item.name);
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
      showFile = false;
      tab = (s.draft?.noPlace.isNotEmpty ?? false) ? _Tab.none : _Tab.placed;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _draftKey.currentContext;
      if (c != null) {
        Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  void _resetFileFilters() {
    _fileSearch.clear();
    setState(() {
      fileQuery = '';
      fileCamp = null;
      fileShift = null;
      fileSex = null;
    });
  }

  void _resetDraftFilters() {
    _draftSearch.clear();
    setState(() {
      draftQuery = '';
      draftCamp = null;
      draftShift = null;
      draftSex = null;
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
            onPressed: (_isBusy || list.blocked || !list.date.isAfter(s.appliedUntil)) ? null : () => _runAllocation(s),
          ),
        if (draft != null)
          Btn(
            'Подтвердить расселение',
            icon: Icons.check,
            kind: BtnKind.primary,
            onPressed: (_isBusy || !s.canConfirmDraft)
                ? null
                : () {
                    final codes = s.confirmDraft();
                    if (s.imported != null) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Расселение не подтверждено: проверьте данные и пересчитайте.')));
                      return;
                    }
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      duration: const Duration(seconds: 8),
                      content: Text(codes > 0
                          ? 'Расселение подтверждено. Коды доступа подготовлены автоматически: $codes. Карточки на странице «Доступ».'
                          : 'Расселение подтверждено. Вахтовики видят комнату в приложении.'),
                      action: codes > 0 ? SnackBarAction(label: 'Карточки', onPressed: () => context.go('/admin/access')) : null,
                    ));
                    context.go(codes > 0 ? '/admin/access' : '/admin');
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
            onDropFiles: (files) => _importDropped(s, files),
            onDemoTap: (f) => _importDemo(s, f),
          ),
        if (list != null && draft == null) ...[
          _Quality(list: list, draft: draft),
          const SizedBox(height: 36),
          _UploadedRowsSection(
            list: list,
            draft: draft,
            tab: fileTab,
            query: fileQuery,
            camp: fileCamp,
            shift: fileShift,
            sex: fileSex,
            searchController: _fileSearch,
            matchesRow: _matchesRow,
            matchesIssue: _matchesIssue,
            onTabChanged: (t) => setState(() => fileTab = t),
            onQueryChanged: (q) => setState(() => fileQuery = q),
            onCampChanged: (c) => setState(() => fileCamp = c),
            onShiftChanged: (sh) => setState(() => fileShift = sh),
            onSexChanged: (x) => setState(() => fileSex = x),
            onReset: _resetFileFilters,
          ),
        ],
        if (list != null && draft != null) ...[
          const _Steps(step: 2),
          SizedBox(key: _draftKey, height: 24),
          Rule('Черновик расселения ${dmy(draft.date)}'),
          _DraftSummary(draft: draft),
          if(draft.noPlace.isNotEmpty || [...draft.placed,...draft.returned].any((p)=>p.requiresReview)) ...[
            const SizedBox(height:12),
            Align(alignment:Alignment.centerLeft,child:Btn('Рассчитать варианты решения',icon:Icons.insights_outlined,kind:BtnKind.dark,onPressed:()=>context.go('/admin/decisions?mode=draft'))),
          ],
          const SizedBox(height: 20),
          // Problem rows stay in sight after the allocation: where each will live, and
          // a hand-picked bed if needed.
          _Incomplete(list: list),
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
              Segments<String?>(
                values: const [null, 'М', 'Ж'],
                value: draftSex,
                label: _sexLabel,
                onChanged: (v) => setState(() => draftSex = v),
              ),
              if (draftQuery.isNotEmpty || draftCamp != null || draftShift != null || draftSex != null)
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
          const SizedBox(height: 40),
          _FileBar(list: list, open: showFile, onToggle: () => setState(() => showFile = !showFile)),
          if (showFile) ...[
            const SizedBox(height: 24),
            _Quality(list: list, draft: draft, showSteps: false),
            const SizedBox(height: 36),
            _UploadedRowsSection(
              list: list,
              draft: draft,
              tab: fileTab,
              query: fileQuery,
              camp: fileCamp,
              shift: fileShift,
              sex: fileSex,
              searchController: _fileSearch,
              matchesRow: _matchesRow,
              matchesIssue: _matchesIssue,
              onTabChanged: (t) => setState(() => fileTab = t),
              onQueryChanged: (q) => setState(() => fileQuery = q),
              onCampChanged: (c) => setState(() => fileCamp = c),
              onShiftChanged: (sh) => setState(() => fileShift = sh),
              onSexChanged: (x) => setState(() => fileSex = x),
              onReset: _resetFileFilters,
            ),
          ],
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

class _Upload extends StatefulWidget {
  const _Upload({
    required this.busy,
    required this.onPick,
    required this.onDropFiles,
    required this.onDemoTap,
  });

  final bool busy;
  final VoidCallback onPick;
  final ValueChanged<List<DropItem>> onDropFiles;
  final ValueChanged<String> onDemoTap;

  @override
  State<_Upload> createState() => _UploadState();
}

class _UploadState extends State<_Upload> {
  bool _draggingExternal = false;
  bool _draggingInternal = false;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final byFile = {for (final f in s.forecast) f.result.fileName: f.result};

    final dropZone = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Rule('Загрузка файла'),
      DropTarget(
        enable: !widget.busy,
        onDragEntered: (_) => setState(() => _draggingExternal = true),
        onDragExited: (_) => setState(() => _draggingExternal = false),
        onDragDone: (detail) {
          setState(() => _draggingExternal = false);
          widget.onDropFiles(detail.files);
        },
        child: DragTarget<String>(
          onWillAcceptWithDetails: (_) => !widget.busy,
          onMove: (_) {
            if (!_draggingInternal) setState(() => _draggingInternal = true);
          },
          onLeave: (_) => setState(() => _draggingInternal = false),
          onAcceptWithDetails: (details) {
            setState(() => _draggingInternal = false);
            widget.onDemoTap(details.data);
          },
          builder: (context, candidate, _) {
            final active =
                _draggingExternal || _draggingInternal || candidate.isNotEmpty;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              height: 460,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              decoration: BoxDecoration(
                color: active ? const Color(0xFFFFF8E6) : AA.gray100,
                borderRadius: BorderRadius.circular(AA.rCard),
                border: Border.all(
                  color: active ? AA.orange : AA.gray300,
                  width: active ? 2.2 : 1.2,
                ),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(
                  active
                      ? Icons.file_download_outlined
                      : Icons.upload_file_outlined,
                  size: 48,
                  color: active ? AA.orange : AA.darkGray,
                ),
                const SizedBox(height: 16),
                Text(
                  active
                      ? 'Отпустите файл Excel сюда'
                      : 'Перетащите файл Excel сюда',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w400,
                    color: active ? AA.orange : AA.black,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Excel .xlsx · листы «Заезд» и «Выезд» · порядок колонок любой',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: AA.gray),
                ),
                const SizedBox(height: 24),
                Btn(
                  widget.busy ? 'Загрузка…' : 'Выбрать файл Excel',
                  icon: Icons.folder_open_outlined,
                  kind: BtnKind.primary,
                  onPressed: widget.busy ? null : widget.onPick,
                ),
              ]),
            );
          },
        ),
      ),
    ]);

    final checks = [for (final c in AdminStore.checkFiles) if (s.hasCheckFile(c.$1)) c];
    final demoList = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (checks.isNotEmpty) ...[
        const Rule('Проверка на битых файлах · клик'),
        Container(
          decoration: BoxDecoration(border: Border.all(color: AA.gray200), borderRadius: BorderRadius.circular(AA.rCard)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final c in checks)
              _CheckRow(
                fileName: c.$1,
                title: c.$2,
                expect: c.$3,
                ok: c.$1.startsWith('01_'),
                onTap: widget.busy ? () {} : () => widget.onDemoTap(c.$1),
              ),
          ]),
        ),
        const SizedBox(height: 24),
      ],
      const Rule('Списки кейса · клик или перетаскивание'),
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
              onTap: widget.busy ? () {} : () => widget.onDemoTap(f),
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

    final row = InkWell(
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

    return Draggable<String>(
      data: fileName,
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(14),
        color: Colors.white,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AA.orange, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.description_outlined, size: 20, color: AA.orange),
              const SizedBox(width: 10),
              Text(
                fileName,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: AA.black),
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.45, child: row),
      child: row,
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.fileName,
    required this.title,
    required this.expect,
    required this.ok,
    required this.onTap,
  });

  final String fileName;
  final String title;
  final String expect;
  final bool ok;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AA.norma : AA.avariya;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AA.gray200))),
        child: Row(children: [
          Icon(ok ? Icons.check_circle_outline : Icons.report_problem_outlined, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$title · $fileName', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(expect, style: const TextStyle(fontSize: 13, color: AA.gray)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Tag(ok ? 'без ошибок' : 'битый', color: color),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right, size: 20, color: AA.gray),
        ]),
      ),
    );
  }
}

String _rotWord(int n) {
  final m10 = n % 10, m100 = n % 100;
  final w = m10 == 1 && m100 != 11
      ? 'пересменку'
      : (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14))
          ? 'пересменки'
          : 'пересменок';
  return '$n $w';
}

String _sexLabel(String? v) => switch (v) {
      'М' => 'Мужчины',
      'Ж' => 'Женщины',
      _ => 'Все',
    };

int _men(Iterable<RotationRow> rows) => rows.where((r) => r.sex == 'М').length;
int _women(Iterable<RotationRow> rows) => rows.where((r) => r.sex == 'Ж').length;

class _Quality extends StatelessWidget {
  const _Quality({required this.list, required this.draft, this.showSteps = true});

  final RotationList list;
  final AllocationResult? draft;
  final bool showSteps;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final blocks = list.issues.where((i) => i.level == IssueLevel.block).toList();
    final warns = list.issues.where((i) => i.level == IssueLevel.warn).toList();
    final skipped = s.skippedBefore(list.date);
    final totalRows = list.arrivals.length + list.departures.length + list.held.length;
    final badLines = {for (final i in list.issues) '${i.sheet}:${i.line}'}.length;
    final okRows = (totalRows - badLines).clamp(0, totalRows);
    final found = list.columns.values.toSet().length;
    final need = fieldTitles.length;
    final ok = blocks.isEmpty;
    final shortage = (s.isDemoImport ? s.forecast : const <ForecastRow>[])
            .where((f) => f.result.date == list.date)
            .firstOrNull
            ?.result
            .noPlace ??
        const <NoPlace>[];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (showSteps) ...[
        _Steps(step: draft == null ? 1 : 2),
        const SizedBox(height: 20),
      ],
      Panel(
        color: Colors.white,
        border: ok ? AA.norma : AA.avariya,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ok ? Icons.check_circle : Icons.cancel, size: 40, color: ok ? AA.norma : AA.avariya),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                ok ? (warns.isEmpty ? 'Файл прочитан, ошибок нет' : 'Файл прочитан: ${warns.length} замечаний требуют внимания') : 'В файле ${blocks.length} ошибок: расселение закрыто',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: ok ? AA.norma : AA.avariya),
              ),
              const SizedBox(height: 6),
              Text(
                ok
                    ? (draft == null
                        ? 'Нажмите «Запустить расселение» справа вверху. Это только черновик, ничего не сохранится, пока вы не подтвердите.'
                        : (s.canConfirmDraft ? 'Расселение посчитано выше. Проверьте его и подтвердите справа вверху.' : 'Расселение посчитано. Уточните проблемные данные перед подтверждением.'))
                    : 'Исправьте строки из списка ниже в Excel и загрузите файл заново.',
                style: const TextStyle(fontSize: 16, height: 1.45, color: AA.darkGray),
              ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      KpiRow(children: [
        Kpi(
          label: 'Заезжают',
          value: '${list.arrivals.length}',
          note: 'мужчин ${_men(list.arrivals)} · женщин ${_women(list.arrivals)}',
        ),
        Kpi(
          label: 'Уезжают',
          value: '${list.departures.length}',
          note: 'мужчин ${_men(list.departures)} · женщин ${_women(list.departures)}',
        ),
        Kpi(
          label: 'Новые',
          value: '${list.newcomers}',
          note: 'своей кровати ещё нет, подберём',
        ),
        Kpi(
          label: 'Замечания к файлу',
          value: '${list.issues.length}',
          color: blocks.isNotEmpty ? AA.avariya : null,
          note: list.issues.isEmpty
              ? 'всё чисто'
              : 'ошибок ${blocks.length} · предупреждений ${warns.length}',
        ),
      ]),
      const SizedBox(height: 20),
      if (draft == null) _Incomplete(list: list),
      _Checks(list: list, found: found, need: need, okRows: okRows, totalRows: totalRows),
      if (draft == null && ok && shortage.isNotEmpty) ...[
        const SizedBox(height: 20),
        Callout(
          color: AA.avariya,
          icon: Icons.bed_outlined,
          title: 'Файл без ошибок, но кроватей не хватит: ${shortage.length} чел.',
          text: 'Это не ошибка в файле, а нехватка мест в лагере на ${dm(list.date)}: '
              '${shortage.map((n) => '${n.person.name} (${n.person.id}, ${campShort(n.person.camp)}, ${n.person.shift.toLowerCase()} смена)').join(', ')}. '
              'Запустите расселение: покажем причину и варианты решения.',
        ),
      ],
      if (skipped.isNotEmpty) ...[
        const SizedBox(height: 20),
        Callout(
          title: 'Сначала учтём ещё ${_rotWord(skipped.length)}',
          text: '${skipped.map((f) => dm(parseDate(f)!)).join(', ')}: ещё не подтверждены. '
              'Мы посчитаем их заранее, чтобы черновик был на реальное состояние на ${dm(list.date)}.',
        ),
      ],
      if (list.issues.isNotEmpty) ...[
        const SizedBox(height: 20),
        for (final i in list.issues.take(8))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(i.level == IssueLevel.block ? Icons.block : Icons.error_outline,
                  size: 20, color: i.level == IssueLevel.block ? AA.avariya : AA.orange),
              const SizedBox(width: 10),
              Expanded(
                child: Text('${i.sheet}, строка ${i.line}: ${i.text}',
                    style: const TextStyle(fontSize: 15, height: 1.4, color: AA.darkGray)),
              ),
            ]),
          ),
        if (list.issues.length > 8)
          Text('и ещё ${list.issues.length - 8} во вкладке «Замечания»', style: const TextStyle(fontSize: 14, color: AA.gray)),
      ],
    ]);
  }
}

/// Rows with a remark, held back by an error or with empty cells: explain what will
/// happen, let the commandant correct any field and, once the draft exists, show the
/// room and allow choosing another bed. Rows without problems are not editable here.
class _Incomplete extends StatelessWidget {
  const _Incomplete({required this.list});

  final RotationList list;

  static const _titles = {'sex': 'Пол', 'shift': 'Смена', 'camp': 'Лагерь'};
  static const _options = {
    'sex': ['М', 'Ж'],
    'shift': ['Дневная', 'Ночная'],
    'camp': [kPioneer, kCamp2700],
  };

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final rows = s.problemRows;
    if (rows.isEmpty) return const SizedBox.shrink();
    final held = rows.where((r) => r.held).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Panel(
        color: Colors.white,
        border: held > 0 ? AA.avariya : AA.orange,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.edit_note, size: 30, color: held > 0 ? AA.avariya : AA.orange),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Проблемные строки: ${rows.length}${held > 0 ? ' · не попадут в расселение: $held' : ''}',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            s.draft == null
                ? 'Исправьте прямо здесь любое поле: таб. №, ФИО, пол, смену, лагерь, даты. Excel не меняется. '
                    'После «Запустить расселение» у каждой строки появится комната, её можно поменять вручную.'
                : 'Под каждой строкой видно, куда человек попадёт. После правки расселение пересчитывается само. '
                    'Комнату можно выбрать вручную: показываем только кровати, которые не нарушают правила.',
            style: const TextStyle(fontSize: 15, height: 1.45, color: AA.darkGray),
          ),
          const SizedBox(height: 14),
          for (final r in rows.take(15)) _ProblemTile(item: r, titles: _titles, options: _options),
          if (rows.length > 15)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('и ещё ${rows.length - 15}: исправьте эти, затем появятся следующие',
                  style: const TextStyle(fontSize: 14, color: AA.gray)),
            ),
        ]),
      ),
    );
  }
}

class _ProblemTile extends StatelessWidget {
  const _ProblemTile({required this.item, required this.titles, required this.options});

  final ProblemRow item;
  final Map<String, String> titles;
  final Map<String, List<String>> options;

  @override
  Widget build(BuildContext context) {
    final s = context.admin;
    final r = item.row;
    final blocks = item.issues.where((i) => i.level == IssueLevel.block).toList();
    final bed = s.draftBedOf(r.tab);
    final noPlace = s.draftNoPlace(r.tab);
    final manual = s.manualBeds[r.tab] == bed && bed != null;
    final canPlace = s.draft != null && !item.held && !item.isOut && s.draftPerson(r.tab) != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: AA.gray100,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: blocks.isNotEmpty ? AA.avariya : AA.gray200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              '${r.name.isEmpty ? 'Без ФИО' : r.name} · ${r.tab.isEmpty ? 'нет таб. №' : r.tab}'
              '${item.isOut ? ' · выезд' : ''} · строка ${r.line}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          if (item.held) const Tag('Не попадёт в расселение', color: AA.avariya, filled: true),
          const SizedBox(width: 8),
          Btn('Изменить', icon: Icons.edit_outlined, small: true, onPressed: () => _edit(context, s)),
        ]),
        for (final i in item.issues.take(3))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('• ${i.text}',
                style: TextStyle(fontSize: 14, height: 1.35, color: i.level == IssueLevel.block ? AA.avariya : AA.darkGray)),
          ),
        if (item.missing.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 16, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final f in item.missing)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${titles[f]}: ', style: const TextStyle(fontSize: 15, color: AA.gray)),
                for (final o in options[f]!)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Btn(
                      f == 'camp' ? campShort(o) : o,
                      kind: BtnKind.ghost,
                      small: true,
                      onPressed: () => switch (f) {
                        'sex' => s.fillRow(r.tab, sex: o),
                        'shift' => s.fillRow(r.tab, shift: o),
                        _ => s.fillRow(r.tab, camp: o),
                      },
                    ),
                  ),
              ]),
          ]),
        ],
        if (!item.isOut && !item.held) ...[
          const SizedBox(height: 8),
          Row(children: [
            Icon(
              s.draft == null ? Icons.schedule : (bed != null ? Icons.bed_outlined : Icons.report_outlined),
              size: 20,
              color: s.draft == null ? AA.gray : (bed != null ? AA.norma : AA.avariya),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                s.draft == null
                    ? 'Комната станет видна после «Запустить расселение»'
                    : bed != null
                        ? 'Попадёт: ${AdminStore.bedLabel(bed)}${manual ? ' (выбрано вручную)' : ''}'
                        : 'Без места: ${noPlace?.reason ?? 'нет подходящей кровати'}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: s.draft == null ? AA.gray : (bed != null ? AA.norma : AA.avariya),
                ),
              ),
            ),
            if (canPlace)
              Btn(bed == null ? 'Выбрать кровать' : 'Другая кровать', icon: Icons.swap_horiz, small: true,
                  onPressed: () => _pickBed(context, s)),
          ]),
        ],
      ]),
    );
  }

  Future<void> _edit(BuildContext context, AdminStore s) async {
    final updated = await showDialog<RotationRow>(
      context: context,
      builder: (_) => _EditRowDialog(row: item.row, isOut: item.isOut),
    );
    if (updated == null) return;
    final err = s.editRow(item.row, updated, isOut: item.isOut);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Строка всё ещё с ошибкой: $err')));
    }
  }

  Future<void> _pickBed(BuildContext context, AdminStore s) async {
    final p = s.draftPerson(item.row.tab);
    if (p == null) return;
    final beds = s.freeBedsFor(p);
    final best = s.model.corpusFor(p);
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Кровать для ${p.name}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
        content: SizedBox(
          width: 560,
          height: 460,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '${p.female ? 'Женские' : 'Мужские'} комнаты, ${campShort(p.camp)}, без жильцов другой смены (${p.shift.toLowerCase()}). '
              'По правилам подходит корпус $best, он сверху.',
              style: const TextStyle(fontSize: 14, height: 1.4, color: AA.gray),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: beds.isEmpty
                  ? const Center(child: Text('Свободных кроватей по правилам нет', style: TextStyle(fontSize: 16, color: AA.avariya)))
                  : ListView.separated(
                      itemCount: beds.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final b = beds[i];
                        final room = s.model.roomById[b.roomId]!;
                        return ListTile(
                          leading: Icon(Icons.bed_outlined, color: room.corpus == best ? AA.norma : AA.gray),
                          title: Text(AdminStore.bedLabel(b.id), style: const TextStyle(fontSize: 16)),
                          subtitle: Text('Корпус ${room.corpus}, ${room.floor} этаж${room.corpus == best ? ' · по правилам' : ''}'),
                          onTap: () => Navigator.pop(ctx, b.id),
                        );
                      },
                    ),
            ),
          ]),
        ),
        actions: [Btn('Отмена', kind: BtnKind.ghost, onPressed: () => Navigator.pop(ctx))],
      ),
    );
    if (chosen != null) s.chooseBed(item.row.tab, chosen);
  }
}

/// Every field of one row. Returns the corrected row; the file is not changed.
class _EditRowDialog extends StatefulWidget {
  const _EditRowDialog({required this.row, required this.isOut});

  final RotationRow row;
  final bool isOut;

  @override
  State<_EditRowDialog> createState() => _EditRowDialogState();
}

class _EditRowDialogState extends State<_EditRowDialog> {
  late final _tab = TextEditingController(text: widget.row.tab);
  late final _name = TextEditingController(text: widget.row.name);
  late final _dept = TextEditingController(text: widget.row.dept);
  late final _position = TextEditingController(text: widget.row.position);
  late String sex = widget.row.sex;
  late String shift = widget.row.shift;
  late String camp = widget.row.camp;
  late DateTime? from = widget.row.from;
  late DateTime? to = widget.row.to;
  late bool isNew = widget.row.isNew;

  @override
  void dispose() {
    _tab.dispose();
    _name.dispose();
    _dept.dispose();
    _position.dispose();
    super.dispose();
  }

  Widget _choice(String title, List<String> values, String value, ValueChanged<String> set, [String Function(String)? label]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        SizedBox(width: 130, child: Text(title, style: const TextStyle(fontSize: 15, color: AA.gray))),
        for (final v in values)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Btn(label?.call(v) ?? v, small: true, kind: v == value ? BtnKind.dark : BtnKind.outline, onPressed: () => setState(() => set(v))),
          ),
        if (value.isEmpty) const Text('не указано', style: TextStyle(fontSize: 14, color: AA.avariya)),
      ]),
    );
  }

  Widget _date(String title, DateTime? value, ValueChanged<DateTime> set) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        SizedBox(width: 130, child: Text(title, style: const TextStyle(fontSize: 15, color: AA.gray))),
        Btn(
          value == null ? 'Выбрать дату' : '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}',
          icon: Icons.event,
          small: true,
          onPressed: () async {
            final d = await showDatePicker(
              context: context,
              initialDate: value ?? DateTime(2027, 1, 19),
              firstDate: DateTime(2024),
              lastDate: DateTime(2030),
            );
            if (d != null) setState(() => set(d));
          },
        ),
      ]),
    );
  }

  Widget _text(String title, TextEditingController c) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          SizedBox(width: 130, child: Text(title, style: const TextStyle(fontSize: 15, color: AA.gray))),
          Expanded(child: TextField(controller: c, style: const TextStyle(fontSize: 16))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text('Исправить строку ${widget.row.line}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500)),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: Text('Файл Excel не меняется. Изменения видны в журнале.', style: TextStyle(fontSize: 14, color: AA.gray)),
            ),
            _text('Таб. №', _tab),
            _text('ФИО', _name),
            if (!widget.isOut) ...[
              _choice('Пол', const ['М', 'Ж'], sex, (v) => sex = v),
              _choice('Смена', const ['Дневная', 'Ночная'], shift, (v) => shift = v),
              _choice('Лагерь', const [kPioneer, kCamp2700], camp, (v) => camp = v, campShort),
              _date('Заезд', from, (d) => from = d),
            ],
            _date('Выезд', to, (d) => to = d),
            if (!widget.isOut) ...[
              _text('Подразделение', _dept),
              _text('Должность', _position),
              Row(children: [
                const SizedBox(width: 130, child: Text('Новый', style: TextStyle(fontSize: 15, color: AA.gray))),
                Switch(value: isNew, onChanged: (v) => setState(() => isNew = v)),
                const Text('своей кровати ещё нет', style: TextStyle(fontSize: 14, color: AA.gray)),
              ]),
            ],
          ]),
        ),
      ),
      actions: [
        Btn('Отмена', kind: BtnKind.ghost, onPressed: () => Navigator.pop(context)),
        Btn('Сохранить', icon: Icons.check, kind: BtnKind.primary, onPressed: () {
          final note = isNew
              ? (widget.row.isNew ? widget.row.note : 'новый')
              : (widget.row.isNew ? '' : widget.row.note);
          Navigator.pop(
            context,
            widget.row.copyWith(
              tab: _tab.text.replaceAll(RegExp(r'\s'), ''),
              name: _name.text.trim(),
              sex: sex,
              shift: shift,
              camp: camp,
              from: from,
              to: to,
              dept: _dept.text.trim(),
              position: _position.text.trim(),
              note: note,
            ),
          );
        }),
      ],
    );
  }
}

class _Checks extends StatelessWidget {
  const _Checks({required this.list, required this.found, required this.need, required this.okRows, required this.totalRows});

  final RotationList list;
  final int found;
  final int need;
  final int okRows;
  final int totalRows;

  @override
  Widget build(BuildContext context) {
    final checks = <(IssueCode, String, String)>[
      (IssueCode.columns, 'Колонки найдены', '$found из $need'),
      (IssueCode.tab, 'Табельные номера без пропусков', 'верно'),
      (IssueCode.fields, 'Пол, смена и лагерь распознаны', 'верно'),
      (IssueCode.directory, 'Совпадают со справочником сотрудников', 'верно'),
      (IssueCode.interval, 'Дата выезда позже даты заезда', 'верно'),
      (IssueCode.date, 'В файле одна пересменка', dm(list.date)),
    ];
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('ЧТО МЫ ПРОВЕРИЛИ В ФАЙЛЕ', style: AA.label()),
          Text('$okRows из $totalRows строк без замечаний', style: const TextStyle(fontSize: 15, color: AA.gray)),
          _ColumnsToggle(list: list),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, c) => Wrap(spacing: 32, runSpacing: 14, children: [
            for (final (code, title, okText) in checks)
              SizedBox(
                width: c.maxWidth < 420 ? c.maxWidth : 420,
                child: _CheckLine(list: list, code: code, title: title, okText: okText),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _CheckLine extends StatelessWidget {
  const _CheckLine({required this.list, required this.code, required this.title, required this.okText});

  final RotationList list;
  final IssueCode code;
  final String title;
  final String okText;

  @override
  Widget build(BuildContext context) {
    final mine = list.issues.where((i) => i.code == code).toList();
    final block = mine.any((i) => i.level == IssueLevel.block);
    final color = mine.isEmpty ? AA.norma : (block ? AA.avariya : AA.orange);
    return Row(children: [
        Icon(mine.isEmpty ? Icons.check_circle : (block ? Icons.cancel : Icons.error), size: 22, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
        Text(
          mine.isEmpty ? okText : '${mine.length} ${block ? 'ошибок' : 'замечаний'}',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: mine.isEmpty ? AA.black : color),
        ),
      ]);
  }
}

class _ColumnsToggle extends StatefulWidget {
  const _ColumnsToggle({required this.list});

  final RotationList list;

  @override
  State<_ColumnsToggle> createState() => _ColumnsToggleState();
}

class _ColumnsToggleState extends State<_ColumnsToggle> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Btn(
        open ? 'Скрыть колонки' : 'Какие колонки нашли',
        small: true,
        kind: BtnKind.ghost,
        icon: open ? Icons.expand_less : Icons.expand_more,
        onPressed: () => setState(() => open = !open),
      ),
      if (open)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in widget.list.columns.entries)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  e.key == (fieldTitles[e.value] ?? e.value) ? e.key : '${e.key} → ${fieldTitles[e.value] ?? e.value}',
                  style: const TextStyle(fontSize: 14),
                ),
              ),
          ]),
        ),
    ]);
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step});

  /// 1 = file checked, press run. 2 = draft ready, press confirm.
  final int step;

  @override
  Widget build(BuildContext context) {
    const names = ['Файл загружен', 'Расселение', 'Подтверждение'];
    final current = step; // index of the active step
    return Row(children: [
      for (var i = 0; i < names.length; i++) ...[
        if (i > 0) const Expanded(child: Divider(height: 1, color: AA.gray300)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: i == current ? AA.orange : (i < current ? AA.gray100 : Colors.transparent),
            borderRadius: BorderRadius.circular(999),
            border: i > current ? Border.all(color: AA.gray300) : null,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (i < current)
              const Icon(Icons.check, size: 16, color: AA.norma)
            else
              Text('${i + 1}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: i == current ? Colors.white : AA.gray)),
            const SizedBox(width: 8),
            Text(names[i],
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: i == current ? Colors.white : AA.darkGray)),
          ]),
        ),
      ],
    ]);
  }
}

class _FileBar extends StatelessWidget {
  const _FileBar({required this.list, required this.open, required this.onToggle});

  final RotationList list;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final blocks = list.issues.where((i) => i.level == IssueLevel.block).length;
    return InkWell(
      onTap: onToggle,
      borderRadius: BorderRadius.circular(AA.rCard),
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        child: Row(children: [
          Icon(blocks == 0 ? Icons.check_circle : Icons.cancel, color: blocks == 0 ? AA.norma : AA.avariya),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              '${list.fileName}: ${blocks == 0 ? 'прочитан без ошибок' : '$blocks ошибок'} · '
              'заезд ${list.arrivals.length} · выезд ${list.departures.length} · новых ${list.newcomers}',
              style: const TextStyle(fontSize: 16),
            ),
          ),
          Text(open ? 'Скрыть проверку файла' : 'Показать проверку файла',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
          Icon(open ? Icons.expand_less : Icons.expand_more, color: AA.darkGray),
        ]),
      ),
    );
  }
}

class _DraftSummary extends StatelessWidget {
  const _DraftSummary({required this.draft});

  final AllocationResult draft;

  @override
  Widget build(BuildContext context) {
    final none = draft.noPlace.length;
    final clarify = draft.noPlace.where((n)=>n.requiresClarification).length;
    final conflicts = [...draft.returned,...draft.placed].where((p)=>p.requiresReview).length;
    final actualDepartures = draft.departed.where((d)=>d.bedId!=null).length;
    final canConfirm = context.admin.canConfirmDraft;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      KpiRow(children: [
        Kpi(label: 'На свою кровать', value: '${draft.returned.length}', note: 'вернулись на прежнее место'),
        Kpi(label: 'Подобрали', value: '${draft.placed.length}', note: 'новые и переселяемые'),
        Kpi(
          label: 'Без места',
          value: '$none',
          color: none > 0 ? AA.avariya : AA.norma,
          note: none > 0 ? 'дефицит ${none-clarify} · уточнить $clarify' : 'места хватило всем',
        ),
        Kpi(label: 'Освобождают', value: '$actualDepartures', note: '${draft.departed.length-actualDepartures} не числились в лагере'),
      ]),
      const SizedBox(height: 16),
      if (conflicts > 0)
        Callout(color: AA.avariya,
          title: 'Требуется уточнение: $conflicts уже проживающих',
          text: 'Данные ОК отличаются от текущего проживания. Подтверждение недоступно до исправления строки или согласования с ОК.')
      else Callout(
        color: none > 0 || !canConfirm ? AA.orange : AA.norma,
        icon: none > 0 || !canConfirm ? Icons.report_problem_outlined : Icons.check_circle_outline,
        title: !canConfirm ? 'Нет операций, которые можно подтвердить' : none > 0 ? 'Это черновик. Сначала решите вопрос с $none без места' : 'Это черновик, всё готово к подтверждению',
        text: 'Нажмите на любого человека в списке ниже: увидите, почему ему выбрана именно эта комната. '
            'Пока вы не нажали «Подтвердить расселение», вахтовики ничего не видят.',
      ),
    ]);
  }
}

class _NewcomersExplain extends StatelessWidget {
  const _NewcomersExplain({required this.count, required this.planned});

  final int count;
  final bool planned;

  @override
  Widget build(BuildContext context) => Callout(
        title: 'Новые сотрудники: $count',
        text: 'В списке отдела кадров у них стоит пометка «новый». Своей кровати за ними ещё нет, поэтому вернуть на прежнее место нельзя. '
            'Комнату подбираем по порядку: 1) лагерь, где человек работает; 2) его смена, чтобы не будить ночных днём; '
            '3) женщин только на женский этаж; 4) пустые комнаты бережём, сначала уплотняем занятые. '
            '${planned ? 'Ниже у каждого написано, куда он попал и почему.' : 'После запуска расселения здесь появится, куда попал каждый и почему.'}',
      );
}

class _NewcomerCard extends StatelessWidget {
  const _NewcomerCard({required this.row, required this.draft});

  final RotationRow row;
  final AllocationResult draft;

  @override
  Widget build(BuildContext context) {
    for (final p in [...draft.placed, ...draft.returned]) {
      if (p.person.id == row.tab) return _PlacementTile(p: p, open: true);
    }
    for (final n in draft.noPlace) {
      if (n.person.id == row.tab) return _NoPlaceTile(n: n);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        child: Text('${row.name} (${row.tab}): в расселении не участвует', style: const TextStyle(fontSize: 15, color: AA.gray)),
      ),
    );
  }
}

class _UploadedRowsSection extends StatelessWidget {
  const _UploadedRowsSection({
    required this.list,
    required this.draft,
    required this.tab,
    required this.query,
    required this.camp,
    required this.shift,
    required this.sex,
    required this.searchController,
    required this.matchesRow,
    required this.matchesIssue,
    required this.onTabChanged,
    required this.onQueryChanged,
    required this.onCampChanged,
    required this.onShiftChanged,
    required this.onSexChanged,
    required this.onReset,
  });

  final RotationList list;
  final AllocationResult? draft;
  final _FileTab tab;
  final String query;
  final String? camp;
  final String? shift;
  final String? sex;
  final TextEditingController searchController;
  final bool Function(RotationRow) matchesRow;
  final bool Function(ImportIssue) matchesIssue;
  final ValueChanged<_FileTab> onTabChanged;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String?> onCampChanged;
  final ValueChanged<String?> onShiftChanged;
  final ValueChanged<String?> onSexChanged;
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
    final hasFilters = query.isNotEmpty || camp != null || shift != null || sex != null;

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
              Segments<String?>(
                values: const [null, 'М', 'Ж'],
                value: sex,
                label: _sexLabel,
                onChanged: onSexChanged,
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
        if (tab == _FileTab.newcomers && newcomersList.isNotEmpty) ...[
          _NewcomersExplain(count: newcomersList.length, planned: draft != null),
          const SizedBox(height: 16),
        ],
        if (tab == _FileTab.newcomers && draft != null && filteredRows.isNotEmpty)
          ...[
            for (final r in filteredRows)
              _NewcomerCard(row: r, draft: draft!),
          ]
        else if (tab == _FileTab.issues)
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
                  Cell(r.name, strong: true, sub: '${r.sex == 'Ж' ? 'женщина' : r.sex == 'М' ? 'мужчина' : 'пол не указан'}${r.isNew ? ' · новый' : ''}'),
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
      tag: p.requiresReview ? const Tag('Уточнить данные', color: AA.avariya) : p.why.first.startsWith('Исключение')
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
      tag: Tag(n.requiresClarification ? 'Уточнить данные' : 'Без места', color: AA.avariya, filled: true),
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
