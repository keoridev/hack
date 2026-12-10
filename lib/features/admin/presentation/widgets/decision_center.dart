import 'dart:typed_data';
import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/domain/decision_engine.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const _good=Color(0xFF006D67);
const _bad=Color(0xFFB42318);
const _warn=Color(0xFF97520B);

class DecisionPage extends StatelessWidget {
  const DecisionPage({this.draftOnly=false,super.key});
  final bool draftOnly;
  @override Widget build(BuildContext context)=>DecisionCenter(store:context.admin,draftOnly:draftOnly);
}

class DecisionCenter extends StatefulWidget {
  const DecisionCenter({required this.store,this.draftOnly=false,super.key});
  final AdminStore store;
  final bool draftOnly;
  @override State<DecisionCenter> createState()=>_DecisionCenterState();
}

class _DecisionCenterState extends State<DecisionCenter>{
  final engine=const DecisionEngine();
  List<DecisionFrame> frames=[];
  List<DecisionOption> options=[];
  final externalBytes=<DateTime,Uint8List>{};
  int selected=0;
  String? error,notice;
  bool loading=false,external=false,onlyRisk=true;
  int? sourceVersion;
  AdminStore get s=>widget.store;
  bool get stale=>sourceVersion!=null&&sourceVersion!=s.version;
  bool _risk(DecisionFrame f)=>f.shortage>0||f.clarification>0||f.unmatchedDepartures>0;
  DecisionFrame? get frame=>frames.isEmpty?null:frames[selected];

  @override void initState(){super.initState();_demo();s.addListener(_storeChanged);}
  @override void dispose(){s.removeListener(_storeChanged);super.dispose();}
  void _storeChanged(){if(mounted)setState((){});}
  void _setFrames(List<DecisionFrame> value,{DateTime? date}){
    frames=value;
    selected=date==null?-1:frames.indexWhere((f)=>f.result.date==date);
    if(selected<0)selected=frames.indexWhere(_risk);
    if(selected<0)selected=0;
    options=frames.isEmpty?[]:engine.alternatives(s.model,frames[selected]);
    sourceVersion=s.version;
  }
  void _demo(){
    error=null;external=false;externalBytes.clear();
    try{
      if(widget.draftOnly){
        final l=s.imported,d=s.draft;
        _setFrames(l==null||d==null?[]:[engine.frame(s.model,l,d,s.people)]);
      }else{
        _setFrames(engine.forecast(s.model,s.stays,s.extra,s.appliedUntil,s.demoPlanningLists));
      }
    }catch(e){frames=[];options=[];error='Не удалось рассчитать прогноз: $e';}
  }
  Future<void> _pick()async{
    if(loading)return;
    setState(()=>loading=true);
    final version=s.version;
    try{
      final files=await FilePicker.pickFiles(type:FileType.custom,allowedExtensions:['xlsx']);
      if(files.isEmpty)return;
      if(files.length>64)throw const FormatException('Не более 64 списков за один прогноз');
      final lists=<RotationList>[], bytesByDate=<DateTime,Uint8List>{};
      for(final file in files){
        final bytes=await file.readAsBytes();
        if(!mounted)return;
        final l=parseRotationXlsx(bytes,file.name,directory:s.people);
        if(l.blocked)throw FormatException('${file.name}: ${l.issues.firstWhere((i)=>i.level==IssueLevel.block).text}');
        lists.add(l);bytesByDate[l.date]=bytes;
      }
      if(!mounted)return;
      if(version!=s.version)throw const FormatException('Состояние изменилось. Выберите файлы заново.');
      final calculated=engine.forecast(s.model,s.stays,s.extra,s.appliedUntil,lists);
      setState((){external=true;error=null;notice=null;externalBytes..clear()..addAll(bytesByDate);_setFrames(calculated);});
    }catch(e){if(mounted)setState(()=>error='Прогноз не обновлён: $e');}
    finally{if(mounted)setState(()=>loading=false);}
  }
  void _select(int n){
    if(stale||loading)return;
    setState((){selected=n;options=engine.alternatives(s.model,frames[n]);error=null;notice=null;});
  }
  Future<void> _apply(DecisionOption option)async{
    final v=sourceVersion;if(v==null||stale)return;
    final reason=await askReason(context,title:'Внести решение в черновик',hint:'Основание и согласование',ok:'Внести в черновик');
    if(!mounted||reason==null)return;
    if(reason.trim().isEmpty){setState(()=>error='Укажите основание решения и повторите действие.');return;}
    final problem=s.applyDecisionOption(option,expectedVersion:v,reason:reason);
    if(!mounted)return;
    setState((){if(problem==null){_demo();notice='Решение внесено в черновик. Дополнительно расселены: ${option.resolved}. Подтверждённое проживание не изменено.';}else{error=problem;}});
  }
  void _undo(){
    final problem=s.undoDecisionOption();
    setState((){if(problem==null){_demo();notice='Последнее решение отменено. Предыдущий черновик восстановлен.';}else{error=problem;}});
  }
  Future<void> _openDraft()async{
    final f=frame,v=sourceVersion;if(f==null||v==null||stale||loading)return;
    if(external&&selected!=0){_select(0);setState(()=>notice='Сначала обработайте ближайший внешний список. Следующие зависят от его результата.');return;}
    final skipped=external?0:frames.take(selected).length;
    final confirm=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Подготовить черновик?'),
      content:Text('Список: ${f.result.fileName}. '
        '${s.imported!=null?'Текущий незавершённый импорт будет заменён. ':''}'
        '${skipped>0?'В демонстрационном режиме расчёт учтёт $skipped предыдущих списков. ':''}'
        'Фактическое расселение не изменится до подтверждения.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Подготовить'))]));
    if(!mounted||confirm!=true)return;
    if(s.version!=v){setState(()=>error='Состояние изменилось. Обновите прогноз.');return;}
    try{
      if(external){s.importBytes(externalBytes[f.result.date]!,f.result.fileName);}
      else{s.importDemo(f.result.fileName);}
      s.runAllocation();
      if(s.draft==null){setState(()=>error='Черновик не подготовлен. Проверьте импорт.');return;}
      if(mounted)context.go('/admin/decisions?mode=draft');
    }catch(e){if(mounted)setState(()=>error='Не удалось подготовить черновик: $e');}
  }
  String _status(DecisionFrame f){
    final parts=<String>[
      if(f.shortage>0)'Без места: ${f.shortage}',
      if(f.clarification>0)'Уточнить: ${f.clarification}',
      if(f.unmatchedDepartures>0)'Выезды: ${f.unmatchedDepartures}',
    ];
    return parts.isEmpty?'Без выявленных проблем':parts.join(' · ');
  }
  String _condition(DecisionOption o)=>switch(o.kind){
    DecisionKind.repair=>'Требуется фактическое завершение ремонта и разрешение ответственного. Комнаты: ${o.rooms.join(', ')}.',
    DecisionKind.exception=>'Требуется согласовать профиль корпуса. Лагерь, пол, смена и закрепление соблюдены.',
    DecisionKind.repack=>'Изменяются только новые назначения текущей пересменки, не фактически проживающие.',
  };

  Widget _message(String title,String text,Color color,IconData icon)=>Semantics(liveRegion:true,child:Panel(
    child:Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Icon(icon,color:color),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(title,style:TextStyle(color:color,fontWeight:FontWeight.w600)),const SizedBox(height:4),Text(text),
      ])),
    ])));
  Widget _metric(String label,String value,{Color color=AA.ink})=>Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(label,style:const TextStyle(color:AA.gray,fontSize:14)),
    const SizedBox(height:8),Text(value,style:TextStyle(fontSize:28,fontWeight:FontWeight.w600,color:color,fontFeatures:AA.tnum)),
  ]));
  Widget _metrics(List<Widget> children)=>LayoutBuilder(builder:(_,c)=>c.maxWidth<560
    ?Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[for(final child in children)...[child,const SizedBox(height:8)]])
    :Row(crossAxisAlignment:CrossAxisAlignment.start,children:[for(var j=0;j<children.length;j++)...[if(j>0)const SizedBox(width:12),Expanded(child:children[j])]]));
  Widget _button(String label,VoidCallback? action,{bool primary=false,IconData? icon})=>primary
    ?FilledButton.icon(onPressed:action,style:FilledButton.styleFrom(backgroundColor:AA.yellow,foregroundColor:AA.ink,minimumSize:const Size(48,48)),
      icon:Icon(icon??Icons.arrow_forward),label:Text(label))
    :OutlinedButton.icon(onPressed:action,style:OutlinedButton.styleFrom(foregroundColor:AA.ink,minimumSize:const Size(48,48)),
      icon:Icon(icon??Icons.arrow_forward),label:Text(label));
  Widget _option(DecisionFrame f,DecisionOption o,{required bool first})=>Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    if(first)const Text('Лучший из рассчитанных по числу расселённых',style:TextStyle(color:_good,fontWeight:FontWeight.w600)),
    const SizedBox(height:4),
    Text(o.title,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w600)),
    const SizedBox(height:8),
    Text('Без места: ${f.shortage} → ${o.remaining}',style:const TextStyle(fontSize:25,fontWeight:FontWeight.w600,color:_good,fontFeatures:AA.tnum)),
    Text('Дополнительно: ${o.resolved} · переносы новых назначений: ${o.moves}'),
    const SizedBox(height:8),Text(_condition(o),style:const TextStyle(color:AA.darkGray)),
    Material(color:Colors.transparent,child:ExpansionTile(tilePadding:EdgeInsets.zero,title:Text('Назначения (${o.changes.length})'),children:[
      for(final c in o.changes)ListTile(contentPadding:EdgeInsets.zero,title:Text('${c.person.name} · ${c.person.id}'),subtitle:Text('${c.fromBed??'Без места'} → ${c.toBed}')),
    ])),
    if(widget.draftOnly&&o.kind!=DecisionKind.repair)
      _button('Внести в черновик',stale||loading?null:()=>_apply(o),primary:first,icon:Icons.check),
    if(widget.draftOnly&&o.kind==DecisionKind.repair)
      _button('К операциям с комнатами',stale?null:()=>context.go('/admin/import'),icon:Icons.build_outlined),
  ]));
  Widget _dateList(){
    final indices=[for(var j=0;j<frames.length;j++)if(!onlyRisk||_risk(frames[j])||j==selected)j];
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const Expanded(child:Text('Пересменки',style:TextStyle(fontSize:20,fontWeight:FontWeight.w600))),
        FilterChip(label:const Text('Только риски'),selected:onlyRisk,onSelected:loading?null:(v)=>setState(()=>onlyRisk=v))]),
      const SizedBox(height:8),
      for(final j in indices)
        Semantics(selected:j==selected,button:true,child:Card(
          color:j==selected?AA.yellowSoft:AA.gray100,elevation:0,
          child:ListTile(onTap:stale||loading?null:()=>_select(j),
            leading:Icon(_risk(frames[j])?Icons.warning_amber_rounded:Icons.check_circle_outline,color:_risk(frames[j])?_bad:_good),
            title:Text(dmy(frames[j].result.date),style:const TextStyle(fontWeight:FontWeight.w600)),
            subtitle:Text(_status(frames[j])),trailing:j==selected?const Icon(Icons.check):null))),
    ]);
  }
  Widget _details(DecisionFrame f)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    ExpansionTile(title:Text('Сотрудники и причины (${f.result.noPlace.length+f.clarification+f.unmatchedDepartures})'),children:[
      for(final n in f.result.noPlace)ListTile(title:Text('${n.person.name} · ${n.person.id}'),subtitle:Text(n.reason)),
      for(final p in [...f.result.placed,...f.result.returned].where((p)=>p.requiresReview))ListTile(title:Text('${p.person.name} · ${p.person.id}'),subtitle:Text(p.why.join('\n'))),
      if(f.unmatchedDepartures>0)ListTile(title:Text('Не найдены места проживания для ${f.unmatchedDepartures} выезжающих'),subtitle:const Text('Проверьте фактические выезды и данные ОК.')),
    ]),
    ExpansionTile(title:const Text('Загрузка корпусов и доступность'),children:[
      for(final z in f.zones)ListTile(title:Text('${z.corpus}${z.female?' · женский':''} · ${campShort(z.camp)}'),
        subtitle:Text('Занято ${z.busy} из ${z.operational} · свободно ${z.free} · закреплено ${z.reservedFree} · ремонт ${z.repair}')),
    ]),
    Text('Физически свободные места не обязательно подходят конкретному сотруднику. Прогноз учитывает только выбранные списки и текущий номерной фонд.',style:const TextStyle(color:AA.gray)),
  ]);
  @override Widget build(BuildContext context){
    final f=frame,risks=frames.where(_risk).toList();
    return LayoutBuilder(builder:(context,c){
      final wide=c.maxWidth>=960;
      final body=<Widget>[
        Text(widget.draftOnly?'Текущий черновик':external?'Прогноз по выбранным Excel':'Прогноз по исходным спискам ОК',style:const TextStyle(color:AA.gray,fontSize:16)),
        const SizedBox(height:8),Text('Центр решений',style:TextStyle(fontSize:wide?38:30,fontWeight:FontWeight.w500)),
        const SizedBox(height:12),
        Wrap(spacing:8,runSpacing:8,children:[
          if(!widget.draftOnly)_button('Загрузить будущие Excel',loading?null:_pick,icon:Icons.upload_file_outlined),
          _button(widget.draftOnly?'Обновить расчёт':'Исходные списки',loading?null:()=>setState((){notice=null;_demo();}),icon:Icons.refresh),
          if(widget.draftOnly)_button('К пересменке',()=>context.go('/admin/import'),icon:Icons.arrow_back),
        ]),
        if(loading)const Padding(padding:EdgeInsets.symmetric(vertical:12),child:LinearProgressIndicator()),
        if(error!=null)_message('Проверьте данные',error!,_bad,Icons.error_outline),
        if(stale)_message('Прогноз устарел','Обновите расчёт. Выбор и применение решений заблокированы.',_warn,Icons.info_outline),
        if(notice!=null)_message('Результат',notice!,_good,Icons.check_circle_outline),
        if(s.canUndoDecision&&widget.draftOnly)_button('Отменить последнее решение',_undo,icon:Icons.undo),
        const SizedBox(height:16),
        if(f==null)const Text('Нет будущих пересменок или доступного черновика. Загрузите список либо вернитесь к пересменке.'),
        if(f!=null)...[
          if(!widget.draftOnly)...[
            _metrics([_metric('Пересменок','${frames.length}'),_metric('Дней с риском','${risks.length}',color:risks.isEmpty?_good:_bad),
              _metric('ПЕРВЫЙ РИСК',risks.isEmpty?'—':dmy(risks.first.result.date),color:risks.isEmpty?_good:_bad)]),
            const SizedBox(height:16),
          ],
          Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('Состояние на ${dmy(f.result.date)}',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w600)),
            const SizedBox(height:8),Text(_status(f),style:TextStyle(color:_risk(f)?_bad:_good,fontSize:19,fontWeight:FontWeight.w600)),
            if(!widget.draftOnly)Text('От подтверждённого состояния: ${f.result.date.difference(s.appliedUntil).inDays} дн.'),
            if(f.result.noPlace.isNotEmpty)...[
              const SizedBox(height:8),
              Text(f.result.noPlace.first.reason),
              if(f.result.noPlace.length>1)Text('Ещё ${f.result.noPlace.length-1} записей — в подробностях ниже.'),
            ],
            const SizedBox(height:8),
            Text('Занято ${f.busy} из ${f.operational} · свободно физически ${f.free} · закреплено из них ${f.reservedFree}'),
          ])),
          const SizedBox(height:20),
          const Text('Что можно сделать',style:TextStyle(fontSize:24,fontWeight:FontWeight.w600)),
          const SizedBox(height:8),
          if(f.clarification>0)_message('Уточнить данные ОК','Ошибки полей и пересечения сменщиков нельзя устранить дополнительными кроватями.',_warn,Icons.info_outline),
          if(f.shortage>0&&options.isEmpty)_message('Безопасное решение не найдено','Нужны дополнительные места или согласование с ОК. Проверены ограниченные сценарии.',_warn,Icons.warning_amber_rounded),
          if(!_risk(f))const Text('Нет выявленного дефицита или конфликтов в выбранной пересменке.'),
          if(options.isNotEmpty)...[
            _option(f,options.first,first:true),
            if(options.length>1)ExpansionTile(title:Text('Другие рассчитанные варианты (${options.length-1})'),children:[for(final o in options.skip(1))Padding(padding:const EdgeInsets.only(top:8),child:_option(f,o,first:false))]),
          ],
          if(!widget.draftOnly)...[
            const SizedBox(height:12),
            Align(alignment:Alignment.centerLeft,child:_button(external&&selected!=0?'Перейти к ближайшему списку':'Подготовить черновик',stale||loading?null:_openDraft,primary:true)),
            const SizedBox(height:4),const Text('Подтверждение расселения выполняется отдельно.',style:TextStyle(color:AA.gray)),
          ],
          const SizedBox(height:16),
          _details(f),
          if(!widget.draftOnly&&!wide)...[const SizedBox(height:20),_dateList()],
        ],
        const SizedBox(height:20),
        const Text('Расчётные сценарии не меняют фактическое заселение и не снимают комнаты с ремонта. Все изменения черновика требуют отдельного подтверждения.',style:TextStyle(color:AA.gray)),
      ];
      return ListView(padding:EdgeInsets.all(wide?32:16),children:wide&&!widget.draftOnly&&f!=null
        ?[Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(flex:3,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:body)),const SizedBox(width:24),Expanded(flex:2,child:_dateList())])]
        :body);
    });
  }
}
