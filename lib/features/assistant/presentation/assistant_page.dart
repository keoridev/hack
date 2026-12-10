import 'dart:async';
import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/assistant/domain/assistant_engine.dart';
import 'package:app_base/features/assistant/domain/assistant_plan.dart';
import 'package:app_base/features/assistant/data/groq_client.dart';
import 'package:app_base/features/assistant/data/groq_key_loader.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:app_base/features/reports/state/reports_store.dart';

class _Turn {
  _Turn(this.question, this.report, this.revision,{this.previous,this.rateLimited=false});
  final AssistantPlan? previous;
  final bool rateLimited;
  final String question;
  final AssistantReport report;
  final int revision;
  String? commentary;
  String? error;
  bool retryQuestion = false;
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
  AssistantPlan? _previousPlan;
  bool _planning = false;
  String? _pendingQuestion;
  bool _keyLoading = true;
  final _scenarioKey=GlobalKey();
  final _scenarioController=ExpansionTileController();
  Timer? _waitTicker;
  DateTime? _retryAt;
  int _waitSeconds=0;
  AssistantPlan? _pendingPrevious;
  int? _pendingRevision;

  void _clearWait(){_waitTicker?.cancel();_waitTicker=null;_retryAt=null;_waitSeconds=0;}
  void _showWait(Duration? delay,int generation){
    if(!mounted||generation!=_generation)return;
    _clearWait();
    if(delay!=null){
      _retryAt=DateTime.now().add(delay);
      _waitSeconds=(delay.inMilliseconds/1000).ceil();
      _waitTicker=Timer.periodic(const Duration(milliseconds:250),(_){
        if(!mounted||generation!=_generation)return;
        final seconds=(_retryAt!.difference(DateTime.now()).inMilliseconds/1000).ceil();
        if(seconds!=_waitSeconds)setState(()=>_waitSeconds=seconds>0?seconds:0);
      });
    }
    setState((){});
  }
  void _openScenario(){
    if(_busy)return;
    _scenarioController.expand();
    final target=_scenarioKey.currentContext;
    if(target!=null)Scrollable.ensureVisible(target,duration:const Duration(milliseconds:250));
  }
  void _localWhileWaiting(AssistantIntent? intent){
    if(!_planning||_pendingQuestion==null)return;
    final q=_pendingQuestion!,previous=_pendingPrevious,revision=_pendingRevision??context.admin.version;
    _stop();
    setState((){
      _turns.add(_Turn(q,AssistantReport(AssistantIntent.unknown,'Помощник временно перегружен','Вопрос сохранён. Можно повторить его позднее или воспользоваться локальным расчётом.',{}),revision,previous:previous,rateLimited:true)..retryQuestion=true);
      if(_turns.length>30)_turns.removeAt(0);
    });
    if(intent==null){_openScenario();return;}
    _send(intent==AssistantIntent.briefing?'Подготовить план работы':'Подобрать решение',directIntent:intent);
  }

  @override
  void initState() {
    super.initState();
    _loadKey();
  }

  String? _profile;
  String? _closeCorpus;
  DateTime? _date;
  bool _busy = false;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _clearWait();
    _groq.cancelAll();
    _key = null;
    _question.dispose();
    _count.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _bottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients)
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _loadKey() async {
    if (!_keyLoading) setState(() => _keyLoading = true);
    final key = await loadGroqKey();
    if (!mounted) return;
    setState(() {
      _key = key;
      _keyLoading = false;
    });
  }

  Future<void> _send(
    String value, {
    AssistantIntent? directIntent,
    int? scenarioCount,
    String? closeCorpus,
    _Turn? retryTurn,
  }) async {
    final q = value.trim();
    if (_busy || q.isEmpty || q.length > 500) return;
    final store = context.admin;
    final reports = context.getInheritedWidgetOfExactType<ReportsScope>()?.notifier;
    final engine = AssistantEngine(store,reports:reports);
    final key = _key;
    final generation = ++_generation;
    final initialRevision = store.version;
    var failedPlan = false,rateLimited=false;
    final previous=retryTurn!=null?retryTurn.previous:_previousPlan;
    if(retryTurn!=null&&retryTurn.revision!=initialRevision)return;
    setState(() {
      _question.clear();
      _busy = true;
      _planning = directIntent == null && scenarioCount == null && key != null;
      _pendingQuestion = _planning ? q : null;
      _pendingPrevious=_planning?previous:null;
      _pendingRevision=_planning?initialRevision:null;
    });
    if (_planning) _bottom();
    AssistantReport report;
    try {
      if (scenarioCount != null) {
        _previousPlan = null;
        final profile = engine.profiles
            .where((p) => AssistantEngine.profileLabel(p) == _profile)
            .firstOrNull;
        report = closeCorpus!=null ? engine.compound(corpus:closeCorpus,count:scenarioCount,profile:profile,afterForecast:_date) : profile == null
            ? engine.report(AssistantIntent.simulation)
            : engine.simulate(
                count: scenarioCount,
                profile: profile,
                afterForecast: _date,
              );
      } else if (directIntent != null) {
        _previousPlan = null;
        report = engine.report(directIntent);
      } else if (key == null) {
        report = AssistantReport(
          AssistantIntent.unknown,
          'Локальный режим',
          'Для понимания свободного текста подключите Groq. Готовые вопросы и форма «Что, если» работают без интернета.',
          {},
        );
      } else {
        final plan = await _groq.planQuestion(
          q,
          key,
          accountingDate: store.appliedUntil,
          forecastDates: store.forecast.map((f) => f.result.date).toList(),
          previous: previous,
          onRateLimitWait:(delay)=>_showWait(delay,generation),
        );
        if (!mounted || generation != _generation) return;
        if (store.version != initialRevision) {
          _previousPlan = null;
          report = AssistantReport(
            AssistantIntent.unknown,
            'Данные изменились',
            'Повторите вопрос, чтобы использовать актуальное состояние.',
            {},
          );
        } else {
          _previousPlan = [AssistantIntent.simulation,AssistantIntent.scenario].contains(plan.intent) ? plan : null;
          report = executeAssistantPlan(engine, plan);
        }
      }
    } on GroqFailure catch (e) {
      if (!mounted || generation != _generation) return;
      failedPlan = _planning;
      rateLimited=e.rateLimited;
      report = AssistantReport(
        AssistantIntent.unknown,
        rateLimited?'Помощник временно перегружен':'Запрос не распознан',
        rateLimited?'Вопрос сохранён. Повторите его позднее или воспользуйтесь локальным расчётом.':e.message + ' Готовые действия доступны без ИИ.',
        {},
      );
    } catch (_) {
      if (!mounted || generation != _generation) return;
      report = AssistantReport(
        AssistantIntent.unknown,
        'Расчёт не выполнен',
        'Проверьте исходные данные. Данные лагеря не изменены.',
        {},
      );
    }
    if (!mounted || generation != _generation) return;
    final turn = _Turn(q, report, initialRevision,previous:previous,rateLimited:rateLimited)..retryQuestion = failedPlan;
    final cloud = key != null && _groq.cooldownRemaining==Duration.zero && report.facts.isNotEmpty && ![AssistantIntent.briefing,AssistantIntent.decisions,AssistantIntent.scenario,AssistantIntent.reports].contains(report.intent);
    setState(() {
      _clearWait();
      _planning = false;
      _pendingQuestion = null;
      _pendingPrevious=null;
      _pendingRevision=null;
      _turns.add(turn);
      if (_turns.length > 30) _turns.removeAt(0);
      _busy = cloud;
    });
    _bottom();
    if (!cloud || key == null) return;
    try {
      final text = await _groq.explain(report, key);
      if (mounted && generation == _generation)
        setState(() => turn.commentary = text);
    } on GroqFailure catch (e) {
      if (mounted && generation == _generation)
        setState(() => turn.error = e.rateLimited?'Дополнительное пояснение временно недоступно. Расчёт уже выполнен.':e.message);
    } catch (_) {
      if (mounted && generation == _generation)
        setState(() => turn.error = 'Комментарий Groq недоступен.');
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
        _bottom();
      }
    }
  }

  void _stop() {
    final pending = _pendingQuestion;
    _generation++;
    _groq.cancelAll();
    setState(() {
      _clearWait();
      _busy = false;
      _planning = false;
      _pendingQuestion = null;
      _pendingPrevious=null;
      _pendingRevision=null;
      if (pending != null) _question.text = pending;
    });
  }

  void _clear() => setState(() {
    _generation++;
    _groq.cancelAll();
    _pendingQuestion = null;
    _pendingPrevious=null;
    _pendingRevision=null;
    _clearWait();
    _busy = false;
    _planning = false;
    _previousPlan = null;
    _turns.clear();
    _question.clear();
  });

  @override
  Widget build(BuildContext context) {
    final store = context.admin;
    final profiles = AssistantEngine(
      store,
    ).profiles.map(AssistantEngine.profileLabel).toList();
    final dates = store.forecast.map((f) => f.result.date).toSet().toList()
      ..sort();
    final corpora = store.loading || store.loadError!=null ? <String>[] : (store.model.rooms.map((r)=>r.corpus).toSet().toList()..sort());
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = constraints.maxWidth >= 800 ? 32.0 : 12.0;
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      padding: EdgeInsets.fromLTRB(inset, 24, inset, 16),
                      children: [
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Помощник',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const Text(
                              'Эксперимент · только чтение',
                              style: TextStyle(color: AA.gray),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Подготовьте план работы, сравните решения и проверьте сценарии без изменения расселения.',
                          style: TextStyle(fontSize: 16, height: 1.45),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _busy || _keyLoading
                                  ? null
                                  : (_key == null
                                        ? _loadKey
                                        : () => setState(() {
                                            _key = null;
                                            _previousPlan = null;
                                          })),
                              icon: Icon(
                                _key == null
                                    ? Icons.cloud_off_outlined
                                    : Icons.cloud_outlined,
                              ),
                              label: Text(
                                _keyLoading
                                    ? 'Подключение…'
                                    : _key == null
                                    ? 'Подключить ИИ'
                                    : 'Отключить ИИ',
                              ),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _clear,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Очистить чат'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                          ],
                        ),
                      
           
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in const {
                              'Что требует внимания?': AssistantIntent.briefing,
                              'Подобрать решение': AssistantIntent.decisions,
                              'Разобрать заявки': AssistantIntent.reports,
                              'Сколько свободных мест?':
                                  AssistantIntent.occupancy,
                              'Прогноз пересменок': AssistantIntent.forecast,
                              'Объясни черновик': AssistantIntent.draft,
                              'Ошибки Excel': AssistantIntent.import,
                            }.entries)
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _send(
                                        entry.key,
                                        directIntent: entry.value,
                                      ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                ),
                                child: Text(entry.key),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _surface(
                          ExpansionTile(
                            key:_scenarioKey,
                            controller:_scenarioController,
                            title: const Text(
                              'Что, если: заезд и закрытие корпуса',
                            ),
                            subtitle: const Text(
                              'Сравнение сценариев без сохранения',
                            ),
                            leading: const Icon(Icons.rule_outlined),
                            childrenPadding: const EdgeInsets.all(16),
                            children: [
                              DropdownButtonFormField<String>(
                                initialValue: corpora.contains(_closeCorpus)?_closeCorpus:'none',
                                decoration: const InputDecoration(labelText:'Закрытие корпуса (необязательно)'),
                                items:[const DropdownMenuItem(value:'none',child:Text('Без закрытия')),for(final c in corpora)DropdownMenuItem(value:c,child:Text(c))],
                                onChanged:_busy?null:(v)=>setState(()=>_closeCorpus=v=='none'?null:v),
                              ),
                              const SizedBox(height:12),
                              DropdownButtonFormField<String>(
                                initialValue: profiles.contains(_profile)
                                    ? _profile
                                    : null,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Профиль новых сотрудников',
                                ),
                                items: [
                                  for (final p in profiles)
                                    DropdownMenuItem(
                                      value: p,
                                      child: Text(
                                        p,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(() => _profile = v),
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                initialValue: dates.contains(_date)
                                    ? _date!.toIso8601String()
                                    : 'next',
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Базовое расселение',
                                ),
                                items: [
                                  const DropdownMenuItem(
                                    value: 'next',
                                    child: Text('Следующий учётный день'),
                                  ),
                                  for (final d in dates)
                                    DropdownMenuItem(
                                      value: d.toIso8601String(),
                                      child: Text('После пересменки ' + dmy(d)),
                                    ),
                                ],
                                onChanged: _busy
                                    ? null
                                    : (v) => setState(
                                        () => _date = v == null || v == 'next'
                                            ? null
                                            : DateTime.parse(v),
                                      ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _count,
                                enabled: !_busy,
                                keyboardType: TextInputType.number,
                                maxLength: 3,
                                decoration: const InputDecoration(
                                  labelText: 'Количество (0–200)',
                                  helperText: '0 — только закрытие корпуса; иначе группа на 15 дней',
                                ),
                              ),
                              FilledButton.icon(
                                onPressed: _busy
                                    ? null
                                    : () {
                                        final n = int.tryParse(
                                          _count.text.trim(),
                                        );
                                        if (n == null ||
                                            n < (_closeCorpus==null?1:0) ||
                                            n > 200 ||
                                            (n>0&&!profiles.contains(_profile)) ||
                                            (_closeCorpus!=null&&!corpora.contains(_closeCorpus))) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Выберите профиль и количество 1–200 или 0 при закрытии корпуса.',
                                              ),
                                            ),
                                          );
                                          return;
                                        }
                                        _send(
                                          _closeCorpus==null?'Смоделируй заезд $n сотрудников':'Закрытие $_closeCorpus и заезд $n сотрудников',
                                          scenarioCount: n,
                                          closeCorpus: _closeCorpus,
                                        );
                                      },
                                icon: const Icon(Icons.calculate_outlined),
                                label: const Text('Рассчитать сценарий'),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_turns.isEmpty)
                          _surface(
                            const Padding(
                              padding: EdgeInsets.all(20),
                              child: Text(
                                'Выберите готовый вопрос или напишите свой.',
                                style: TextStyle(fontSize: 16, height: 1.5),
                              ),
                            ),
                          ),
                        for (final turn in _turns) ...[
                          _TurnCard(
                            turn: turn,
                            stale: turn.revision != store.version,
                            retry: turn.retryQuestion && !_busy && _key != null && turn.revision==store.version
                                ? () => _send(turn.question,retryTurn:turn)
                                : null,
                            localAction:turn.rateLimited&&!_busy?(intent)=>_send(intent==AssistantIntent.briefing?'Подготовить план работы':'Подобрать решение',directIntent:intent):null,
                            openScenario:turn.rateLimited&&!_busy?_openScenario:null,
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (_pendingQuestion != null)
                          Align(
                            alignment: Alignment.centerRight,
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AA.yellowSoft,
                                borderRadius: BorderRadius.circular(AA.rInput),
                              ),
                              child: Text(_pendingQuestion!),
                            ),
                          ),
                        if (_busy)
                          Semantics(
                            liveRegion: true,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _retryAt!=null?'Помощник временно перегружен. Повтор через $_waitSeconds с.':_planning
                                          ? 'Обрабатываю вопрос…'
                                          : 'Готовлю ответ…',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if(_retryAt!=null&&_planning) _LocalActions(onAction:_localWhileWaiting,onScenario:()=>_localWhileWaiting(null)),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AA.gray200),
                  Padding(
                    padding: EdgeInsets.fromLTRB(inset, 12, inset, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_busy)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: _stop,
                              icon: const Icon(Icons.stop_circle_outlined),
                              label: const Text('Остановить'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                            ),
                          ),
                        TextField(
                          controller: _question,
                          enabled: !_busy && !_keyLoading,
                          maxLength: 500,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (v) => _send(v),
                          decoration: InputDecoration(
                            labelText: 'Вопрос о лагере',
                            hintText: 'Подготовь лагерь к следующей пересменке',
                            suffixIcon: IconButton(
                              tooltip: 'Отправить',
                              onPressed: _busy || _keyLoading
                                  ? null
                                  : () => _send(_question.text),
                              icon: const Icon(Icons.arrow_upward),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Widget _surface(Widget child) => DecoratedBox(
  decoration: BoxDecoration(
    color: AA.gray100,
    borderRadius: BorderRadius.circular(AA.rCard),
  ),
  child: child,
);

class _TurnCard extends StatelessWidget {
  const _TurnCard({required this.turn, required this.stale, this.retry,this.localAction,this.openScenario});
  final void Function(AssistantIntent)? localAction;
  final VoidCallback? openScenario;
  final _Turn turn;
  final bool stale;
  final VoidCallback? retry;
  @override
  Widget build(BuildContext context) {
    final r = turn.report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AA.yellowSoft,
              borderRadius: BorderRadius.circular(AA.rInput),
            ),
            child: Text(turn.question, style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        _surface(
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'РАСЧЁТ · ДАННЫЕ ПРИЛОЖЕНИЯ',
                  style: TextStyle(
                    color: AA.gray,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(r.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (stale)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Данные изменились. Повторите запрос.',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                if (r.facts.isNotEmpty) ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final e in r.facts.entries)
                        Container(
                          width: 156,
                          constraints: const BoxConstraints(minHeight: 90),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.value.toString(), style: AA.number(26)),
                              const SizedBox(height: 5),
                              Text(
                                e.key,
                                style: const TextStyle(
                                  color: AA.darkGray,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                SelectableText(
                  r.detail,
                  style: const TextStyle(fontSize: 15, height: 1.5),
                ),
                if (turn.commentary != null) ...[
                  const Divider(height: 28),
                  SelectableText(
                    turn.commentary!,
                    style: const TextStyle(fontSize: 15, height: 1.5),
                  ),
                ],
                if (turn.error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(turn.error!),
                  ),
                if(turn.rateLimited&&localAction!=null&&openScenario!=null)_LocalActions(onAction:localAction!,onScenario:openScenario!),
                if (retry != null)
                  TextButton.icon(
                    onPressed: retry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Повторить вопрос'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                if (r.intent == AssistantIntent.draft ||
                    r.intent == AssistantIntent.import ||
                    r.intent == AssistantIntent.forecast)
                  TextButton.icon(
                    onPressed: () => context.go('/admin/import'),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Перейти в «Пересменка»'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
                if ([AssistantIntent.briefing,AssistantIntent.reports].contains(r.intent)) ...[
                  TextButton.icon(onPressed:()=>context.go('/admin/reports'),icon:const Icon(Icons.build_outlined),label:const Text('Открыть заявки')),
                  if(r.intent==AssistantIntent.briefing)TextButton.icon(onPressed:()=>context.go('/admin/access'),icon:const Icon(Icons.person_outline),label:const Text('Проверить доступ')),
                ],
                if (r.intent == AssistantIntent.draft ||
                    r.intent == AssistantIntent.forecast ||
                    r.intent == AssistantIntent.simulation || r.intent==AssistantIntent.scenario || r.intent==AssistantIntent.briefing || r.intent==AssistantIntent.decisions)
                  TextButton.icon(
                    onPressed: () => context.go('/admin/decisions'),
                    icon: const Icon(Icons.insights_outlined),
                    label: const Text('Открыть центр решений'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LocalActions extends StatelessWidget {
  const _LocalActions({required this.onAction,required this.onScenario});
  final void Function(AssistantIntent) onAction;
  final VoidCallback onScenario;
  @override
  Widget build(BuildContext context)=>Padding(
    padding:const EdgeInsets.only(top:12),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Пока можно выполнить локальный расчёт',style:TextStyle(fontWeight:FontWeight.w600)),
      const SizedBox(height:8),
      Wrap(spacing:8,runSpacing:8,children:[
        OutlinedButton(onPressed:()=>onAction(AssistantIntent.briefing),child:const Text('Подготовить план работы')),
        OutlinedButton(onPressed:()=>onAction(AssistantIntent.decisions),child:const Text('Подобрать решение')),
        OutlinedButton(onPressed:onScenario,child:const Text('Рассчитать сценарий')),
      ]),
    ]),
  );
}
