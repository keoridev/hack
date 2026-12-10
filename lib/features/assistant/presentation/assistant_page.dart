import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/assistant/domain/assistant_engine.dart';
import 'package:app_base/features/assistant/data/groq_client.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class _Turn {
  _Turn(this.question, this.report, this.revision);
  final String question;
  final AssistantReport report;
  final int revision;
  String? commentary;
  String? error;
}

class AssistantPage extends StatefulWidget {
  const AssistantPage({super.key});
  @override
  State<AssistantPage> createState() => _AssistantPageState();
}

class _AssistantPageState extends State<AssistantPage> {
  final _question = TextEditingController();
  final _count = TextEditingController(text: '25');
  final _scroll = ScrollController();
  final _turns = <_Turn>[];
  final _groq = GroqClient();
  String? _key;
  String? _profile;
  DateTime? _date;
  bool _busy = false;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _key = null;
    _question.dispose();
    _count.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _bottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _connect() async {
    final result = await showDialog<String>(context: context, builder: (_) => const _KeyDialog());
    if (mounted && result != null) setState(() => _key = result);
  }

  Future<void> _send(String value, {int? scenarioCount}) async {
    final q = value.trim();
    if (_busy || q.isEmpty || q.length > 500) return;
    final store = context.admin;
    final engine = AssistantEngine(store);
    final intent = scenarioCount != null ? AssistantIntent.simulation : classifyQuestion(q);
    final profile = engine.profiles.where((p) => AssistantEngine.profileLabel(p) == _profile).firstOrNull;
    final count = scenarioCount ?? arrivalCount(q);
    AssistantReport report;
    try {
      report = intent == AssistantIntent.simulation && profile != null && count != null
        ? engine.simulate(count: count, profile: profile, afterForecast: _date)
        : engine.report(intent);
    } catch (_) {
      report = AssistantReport(AssistantIntent.unknown, 'Расчёт не выполнен', 'Проверьте исходные данные. Данные лагеря не изменены.', {});
    }
    final turn = _Turn(q, report, store.version);
    final key = _key;
    final cloud = key != null && report.facts.isNotEmpty;
    final generation = ++_generation;
    setState(() {
      _question.clear();
      _turns.add(turn);
      if (_turns.length > 30) _turns.removeAt(0);
      _busy = cloud;
    });
    _bottom();
    if (!cloud || key == null) return;
    try {
      final text = await _groq.explain(report, key);
      if (mounted && generation == _generation) setState(() => turn.commentary = text);
    } on GroqFailure catch (e) {
      if (mounted && generation == _generation) setState(() => turn.error = e.message);
    } catch (_) {
      if (mounted && generation == _generation) setState(() => turn.error = 'Комментарий Groq недоступен.');
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
        _bottom();
      }
    }
  }

  void _clear() => setState(() {
    _generation++;
    _busy = false;
    _turns.clear();
    _question.clear();
    _key = null;
  });

  @override
  Widget build(BuildContext context) {
    final store = context.admin;
    final profiles = AssistantEngine(store).profiles.map(AssistantEngine.profileLabel).toList();
    final dates = store.forecast.map((f) => f.result.date).toSet().toList()..sort();
    return LayoutBuilder(builder: (context, constraints) {
      final inset = constraints.maxWidth >= 800 ? 32.0 : 12.0;
      return SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Column(children: [
          Expanded(child: ListView(controller: _scroll, padding: EdgeInsets.fromLTRB(inset, 24, inset, 16), children: [
            Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('Помощник', style: Theme.of(context).textTheme.headlineMedium),
              const Text('Эксперимент · только чтение', style: TextStyle(color: AA.gray)),
            ]),
            const SizedBox(height: 8),
            const Text('Проверяйте загрузку лагерей, риски пересменок и варианты заезда. Числа рассчитывает движок, ИИ лишь поясняет.',
              style: TextStyle(fontSize: 16, height: 1.45)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : (_key == null ? _connect : () => setState(() => _key = null)),
                icon: Icon(_key == null ? Icons.cloud_off_outlined : Icons.cloud_done_outlined),
                label: Text(_key == null ? 'Локально · подключить Groq' : 'Groq включён · отключить'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48))),
              TextButton.icon(onPressed: _clear, icon: const Icon(Icons.delete_outline),
                label: const Text('Очистить чат и ключ'), style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
            ]),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final q in ['Сколько свободных мест?', 'Прогноз пересменок', 'Объясни черновик', 'Ошибки Excel'])
                OutlinedButton(onPressed: _busy ? null : () => _send(q),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)), child: Text(q)),
            ]),
            const SizedBox(height: 16),
            _surface(ExpansionTile(title: const Text('Что, если: дополнительный заезд'),
              subtitle: const Text('Проверка группы без сохранения'), leading: const Icon(Icons.rule_outlined),
              childrenPadding: const EdgeInsets.all(16), children: [
                DropdownButtonFormField<String>(
                  initialValue: profiles.contains(_profile) ? _profile : null, isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Профиль новых сотрудников'),
                  items: [for (final p in profiles) DropdownMenuItem(value: p,
                    child: Text(p, maxLines: 1, overflow: TextOverflow.ellipsis))],
                  onChanged: _busy ? null : (v) => setState(() => _profile = v)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: dates.contains(_date) ? _date!.toIso8601String() : 'next', isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Базовое расселение'),
                  items: [const DropdownMenuItem(value: 'next', child: Text('Следующий учётный день')),
                    for (final d in dates) DropdownMenuItem(value: d.toIso8601String(), child: Text('После пересменки ' + dmy(d)))],
                  onChanged: _busy ? null : (v) => setState(() => _date = v == null || v == 'next' ? null : DateTime.parse(v))),
                const SizedBox(height: 12),
                TextField(controller: _count, enabled: !_busy, keyboardType: TextInputType.number, maxLength: 3,
                  decoration: const InputDecoration(labelText: 'Количество (1–200)', helperText: 'Одинаковый профиль, 15 дней')),
                FilledButton.icon(onPressed: _busy ? null : () {
                  final n = int.tryParse(_count.text.trim());
                  if (n == null || n < 1 || n > 200 || !profiles.contains(_profile)) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Выберите профиль и количество от 1 до 200.')));
                    return;
                  }
                  _send('Смоделируй заезд $n сотрудников', scenarioCount: n);
                }, icon: const Icon(Icons.calculate_outlined), label: const Text('Рассчитать сценарий'),
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48))),
              ])),
            const SizedBox(height: 20),
            if (_turns.isEmpty) _surface(const Padding(padding: EdgeInsets.all(20),
              child: Text('Выберите готовый вопрос или напишите свой. Не вводите ФИО, табельные номера или ПИН-коды.',
                style: TextStyle(fontSize: 16, height: 1.5)))),
            for (final turn in _turns) ...[
              _TurnCard(turn: turn, stale: turn.revision != store.version),
              const SizedBox(height: 16),
            ],
            if (_busy) Semantics(liveRegion: true, child: const Padding(padding: EdgeInsets.all(8),
              child: Row(children: [SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 12), Expanded(child: Text('Groq готовит пояснение…'))]))),
          ])),
          const Divider(height: 1, color: AA.gray200),
          Padding(padding: EdgeInsets.fromLTRB(inset, 12, inset, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _question, enabled: !_busy, maxLength: 500, textInputAction: TextInputAction.send,
              onSubmitted: (v) => _send(v),
              decoration: InputDecoration(labelText: 'Вопрос о лагере', hintText: 'Когда ожидается нехватка мест?',
                suffixIcon: IconButton(tooltip: 'Отправить вопрос', onPressed: _busy ? null : () => _send(_question.text),
                  icon: const Icon(Icons.arrow_upward)))),
            const Text('Только чтение · текст вопроса остаётся на устройстве', style: TextStyle(color: AA.gray, fontSize: 13)),
          ])),
        ]),
      )));
    });
  }
}

Widget _surface(Widget child) => DecoratedBox(
  decoration: BoxDecoration(color: AA.gray100, borderRadius: BorderRadius.circular(AA.rCard)), child: child);

class _TurnCard extends StatelessWidget {
  const _TurnCard({required this.turn, required this.stale});
  final _Turn turn;
  final bool stale;
  @override
  Widget build(BuildContext context) {
    final r = turn.report;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(alignment: Alignment.centerRight, child: Container(padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AA.yellowSoft, borderRadius: BorderRadius.circular(AA.rInput)),
        child: Text(turn.question, style: const TextStyle(fontSize: 16)))),
      const SizedBox(height: 12),
      _surface(Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('РАСЧЁТ · ДАННЫЕ ПРИЛОЖЕНИЯ', style: TextStyle(color: AA.gray, fontSize: 12, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Text(r.title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (stale) const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Данные изменились. Повторите запрос.', style: TextStyle(fontWeight: FontWeight.w600))),
        if (r.facts.isNotEmpty) ...[
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final e in r.facts.entries) Container(width: 156, constraints: const BoxConstraints(minHeight: 90),
              padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.value.toString(), style: AA.number(26)), const SizedBox(height: 5),
                Text(e.key, style: const TextStyle(color: AA.darkGray, fontSize: 13))])),
          ]),
          const SizedBox(height: 12),
        ],
        SelectableText(r.detail, style: const TextStyle(fontSize: 15, height: 1.5)),
        if (turn.commentary != null) ...[
          const Divider(height: 28),
          const Text('КОММЕНТАРИЙ GROQ · НЕ РАСЧЁТ', style: TextStyle(color: AA.gray, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          SelectableText(turn.commentary!, style: const TextStyle(fontSize: 15, height: 1.5)),
          const Text('Модель может ошибаться. Используйте проверенные показатели выше.', style: TextStyle(color: AA.gray, fontSize: 13)),
        ],
        if (turn.error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(turn.error!)),
        if (r.intent == AssistantIntent.draft || r.intent == AssistantIntent.import || r.intent == AssistantIntent.forecast)
          TextButton.icon(onPressed: () => context.go('/admin/import'), icon: const Icon(Icons.arrow_forward),
            label: const Text('Перейти в «Пересменка»'), style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
        if (r.intent == AssistantIntent.draft || r.intent == AssistantIntent.forecast || r.intent == AssistantIntent.simulation)
          TextButton.icon(onPressed: () => context.go('/admin/decisions'), icon: const Icon(Icons.insights_outlined),
            label: const Text('Открыть центр решений'), style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
      ]))),
    ]);
  }
}

class _KeyDialog extends StatefulWidget {
  const _KeyDialog();
  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final _controller = TextEditingController();
  bool _consent = false;
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Подключить Groq'),
    content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Эксперимент. В Groq отправляются только тип запроса и агрегированные числа, без текста вопроса, имён и табельных номеров. Используйте собственный тестовый ключ. Он хранится только в памяти этого экрана.'),
        const SizedBox(height: 16),
        TextField(controller: _controller, obscureText: true, autocorrect: false, enableSuggestions: false,
          onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'API-ключ Groq')),
        const SizedBox(height: 12),
        CheckboxListTile(contentPadding: EdgeInsets.zero, value: _consent, onChanged: (v) => setState(() => _consent = v == true),
          title: const Text('Разрешаю отправлять агрегаты в Groq')),
      ]))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
      FilledButton(onPressed: !_consent || _controller.text.trim().isEmpty ? null :
        () => Navigator.pop(context, _controller.text.trim()), child: const Text('Подключить')),
    ]);
}
