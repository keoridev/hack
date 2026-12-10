import 'package:app_base/core/theme/aa.dart';
import 'package:app_base/features/admin/data/parsers.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/domain/decision_engine.dart';
import 'package:app_base/features/admin/presentation/admin_ui.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// The planning workspace intentionally has no write access to occupancy.
Future<void> showDecisionCenter(BuildContext context,AdminStore store,{bool draftOnly=false}) =>
  showDialog<void>(context:context,builder:(_)=>Dialog(
    backgroundColor:Colors.white,
    child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:1050,maxHeight:850),
      child:DecisionCenter(store:store,draftOnly:draftOnly))));

class DecisionCenter extends StatefulWidget{
  const DecisionCenter({required this.store,this.draftOnly=false,super.key});
  final AdminStore store;
  final bool draftOnly;
  @override State<DecisionCenter> createState()=>_DecisionCenterState();
}

class _DecisionCenterState extends State<DecisionCenter>{
  final engine=const DecisionEngine();
  List<DecisionFrame> frames=[];
  List<DecisionOption> options=[];
  int selected=0;
  String? error;
  bool loading=false,external=false;
  int? sourceVersion;
  AdminStore get s=>widget.store;

  @override void initState(){super.initState();_demo();s.addListener(_storeChanged);}
  @override void dispose(){s.removeListener(_storeChanged);super.dispose();}
  void _storeChanged(){if(mounted)setState((){});}
  void _setFrames(List<DecisionFrame> value){
    frames=value;
    selected=frames.indexWhere((f)=>f.shortage>0||f.clarification>0);
    if(selected<0)selected=0;
    options=frames.isEmpty?[]:engine.alternatives(s.model,frames[selected]);
    sourceVersion=s.version;
  }
  void _demo(){
    error=null;external=false;
    try{
      if(widget.draftOnly){
        final l=s.imported,d=s.draft;
        _setFrames(l==null||d==null?[]:[engine.frame(s.model,l,d,s.people)]);
      }else{
        _setFrames(engine.forecast(s.model,s.stays,s.extra,s.appliedUntil,s.demoPlanningLists));
      }
    }catch(e){frames=[];options=[];error='$e';}
  }

  Future<void> _pick()async{
    if(loading)return;
    setState(()=>loading=true);
    try{
      final files=await FilePicker.pickFiles(type:FileType.custom,allowedExtensions:['xlsx'],allowMultiple:true);
      if(files.isEmpty)return;
      if(files.length>64)throw const FormatException('Не более 64 списков за один прогноз');
      final lists=<RotationList>[];
      for(final file in files){
        final bytes=await file.readAsBytes();
        if(!mounted)return;
        final l=parseRotationXlsx(bytes,file.name,directory:s.people);
        if(l.blocked)throw FormatException('${file.name}: ${l.issues.firstWhere((i)=>i.level==IssueLevel.block).text}');
        lists.add(l);
      }
      if(!mounted)return;
      final calculated=engine.forecast(s.model,s.stays,s.extra,s.appliedUntil,lists);
      setState((){external=true;error=null;_setFrames(calculated);});
    }catch(e){
      if(mounted)setState(()=>error='Прогноз не обновлён: $e');
    }finally{if(mounted)setState(()=>loading=false);}
  }

  void _select(int n)=>setState((){selected=n;options=engine.alternatives(s.model,frames[n]);});
  Future<void> _apply(DecisionOption option)async{
    final version=sourceVersion;
    if(version==null)return;
    final reason=await askReason(context,title:'Внести решение в черновик',hint:'Основание и согласование',ok:'Внести в черновик');
    if(!mounted||reason==null||reason.isEmpty)return;
    final problem=s.applyDecisionOption(option,expectedVersion:version,reason:reason);
    if(!mounted)return;
    setState((){if(problem==null){_demo();}else{error=problem;}});
  }
  String _label(DecisionFrame f)=>f.shortage>0?'Дефицит ${f.shortage}':f.clarification>0?'Уточнить ${f.clarification}':f.unmatchedDepartures>0?'Выезды: уточнить':'Без дефицита';

  @override Widget build(BuildContext context){
    final f=frames.isEmpty?null:frames[selected];
    final risk=frames.where((x)=>x.shortage>0||x.clarification>0||x.unmatchedDepartures>0).toList();
    final stale=sourceVersion!=null&&sourceVersion!=s.version;
    return Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        const Expanded(child:Text('Центр решений',style:TextStyle(fontSize:30))),
        IconButton(tooltip:'Закрыть',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close)),
      ]),
      Text(widget.draftOnly?'Текущий черновик • расчёт альтернатив':
        external?'Планирование по выбранным Excel • без встроенных списков':'Демонстрационный прогноз • оставшиеся исходные списки ОК',
        style:const TextStyle(fontSize:15,color:AA.gray)),
      const SizedBox(height:12),
      Wrap(spacing:12,runSpacing:8,children:[
        if(!widget.draftOnly) Btn('Загрузить будущие Excel',small:true,icon:Icons.upload_file_outlined,kind:BtnKind.dark,onPressed:loading?null:_pick),
        Btn(widget.draftOnly?'Обновить расчёт':'Встроенные списки',small:true,kind:BtnKind.outline,onPressed:loading?null:()=>setState(_demo)),
      ]),
      if(loading)const LinearProgressIndicator(),
      const SizedBox(height:12),
      Expanded(child:ListView(children:[
        if(error!=null)Callout(title:'Ошибка данных',text:error!,color:AA.avariya),
        if(stale)const Callout(title:'Состояние изменилось',text:'Откройте центр заново или обновите прогноз. Результаты ниже относятся к прежнему состоянию.',color:AA.orange),
        if(f==null)const Text('Нет будущих пересменок или доступного черновика.'),
        if(f!=null)...[
          if(!widget.draftOnly)...[
            KpiRow(children:[
              Kpi(label:'Пересменок',value:'${frames.length}',note:'после ${dmy(s.appliedUntil)}'),
              Kpi(label:'Дней с риском',value:'${risk.length}',color:risk.isEmpty?AA.norma:AA.avariya,note:'дефицит или данные ОК'),
              Kpi(label:'Первый риск',value:risk.isEmpty?'—':dm(risk.first.result.date),note:risk.isEmpty?'нет в пределах списков':'через ${risk.first.result.date.difference(s.appliedUntil).inDays} дн. от состояния'),
            ]),
            const SizedBox(height:12),
            const Text('Каждая строка — прогноз после пересменки. Свободные кровати могут быть закреплены за сменщиками или не подходить по смене. Прогноз условный, только по выбранным спискам.',style:TextStyle(color:AA.gray)),
            const SizedBox(height:12),
            SizedBox(height:138,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:frames.length,
              separatorBuilder:(_,_)=>const SizedBox(width:8),
              itemBuilder:(context,index){
                final x=frames[index];
                final danger=x.shortage>0||x.clarification>0||x.unmatchedDepartures>0;
                return InkWell(onTap:()=>_select(index),child:Container(width:134,padding:const EdgeInsets.all(10),
                  decoration:BoxDecoration(color:index==selected?AA.gray100:Colors.white,
                    border:Border.all(color:index==selected?AA.orange:AA.gray200),borderRadius:BorderRadius.circular(10)),
                  child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                    Text(dm(x.result.date),style:AA.number(20)),
                    Text('${x.busy}/${x.operational}',style:const TextStyle(fontSize:13)),
                    const SizedBox(height:6),
                    LinearProgressIndicator(value:x.operational==0?0:(x.busy/x.operational).clamp(0.0,1.0).toDouble(),color:danger?AA.avariya:AA.norma,backgroundColor:AA.gray200),
                    const SizedBox(height:8),
                    Text(_label(x),style:TextStyle(fontSize:12,color:danger?AA.avariya:AA.norma)),
                  ])));
              })),
            const SizedBox(height:20),
          ],
          Rule('Состояние на ${dmy(f.result.date)}'),
          KpiRow(children:[
            Kpi(label:'Свободно физически',value:'${f.free}',note:'закреплено из них: ${f.reservedFree}'),
            Kpi(label:'Без места',value:'${f.shortage}',color:f.shortage==0?AA.norma:AA.avariya,note:'дефицит по правилам'),
            Kpi(label:'Уточнить',value:'${f.clarification}',note:'данные и пары сменщиков'),
          ]),
          if(f.unmatchedDepartures>0)Text('Выезды без найденного проживания: ${f.unmatchedDepartures}',style:const TextStyle(color:AA.orange)),
          const SizedBox(height:12),
          SimpleTable(columns:const ['Зона','Занято / доступно','Свободно','Закреплено','Ремонт'],flex:const [4,3,2,2,2],
            rows:[for(final z in f.zones)[Cell('${z.corpus}${z.female?' · женский':''}',sub:campShort(z.camp)),Cell('${z.busy}/${z.operational}',number:true),Cell('${z.free}',number:true),Cell('${z.reservedFree}',number:true),Cell('${z.repair}',number:true)]]),
          const SizedBox(height:20),
          const Rule('Варианты решения'),
          if(f.result.noPlace.isEmpty&&f.clarification==0)const Text('На этой пересменке дефицита нет.'),
          for(final n in f.result.noPlace)Padding(padding:const EdgeInsets.only(bottom:8),child:Text('${n.person.name} · ${n.person.id}: ${n.reason}',style:const TextStyle(color:AA.darkGray))),
          if(f.clarification>0)const Callout(title:'Сначала уточнить данные ОК',text:'Неизвестные поля и пересечение сменщиков не устраняются дополнительными кроватями.'),
          if(f.shortage>0&&options.isEmpty)const Callout(title:'Безопасное решение не найдено',text:'Нельзя заселить наугад. Нужны дополнительные места или согласование с ОК. Проверенные варианты не покрывают все возможные управленческие решения.'),
          for(final option in options)...[
            const SizedBox(height:10),
            Panel(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(option.title,style:const TextStyle(fontSize:19,fontWeight:FontWeight.w500)),
              Text('Без места: ${f.shortage} → ${option.remaining} · дополнительно ${option.resolved} · переносов в черновике ${option.moves}',style:const TextStyle(color:AA.norma,fontSize:16)),
              const SizedBox(height:6),
              Text(switch(option.kind){
                DecisionKind.repair=>'Только после фактического завершения ремонта и разрешения ответственного. Комнаты: ${option.rooms.join(', ')}.',
                DecisionKind.exception=>'Требуется согласование профиля корпуса; лагерь, смена, пол и закрепление соблюдены.',
                DecisionKind.repack=>'Только новые назначения в этой пересменке; не переселяет фактически проживающих.',
              },style:const TextStyle(color:AA.gray)),
              for(final c in option.changes.take(20))Text('${c.person.id} · ${c.person.name}: ${c.fromBed??'без места'} → ${c.toBed}'),
              if(option.changes.length>20)Text('Ещё ${option.changes.length-20} назначений'),
              if(widget.draftOnly&&option.kind!=DecisionKind.repair)...[
                const SizedBox(height:10),
                Btn('Внести в черновик',small:true,kind:BtnKind.dark,onPressed:stale?null:()=>_apply(option)),
              ],
            ])),
          ],
          const SizedBox(height:12),
          const Text('Результаты — расчётные сценарии, не распоряжение. Внесение варианта меняет только черновик после проверки и указания причины. Ремонт требует отдельного подтверждения готовности. Фактическое заселение, QR-коды и исходные Excel не меняются.',style:TextStyle(color:AA.gray)),
        ],
      ])),
    ]));
  }
}
