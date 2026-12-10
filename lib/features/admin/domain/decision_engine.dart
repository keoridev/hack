import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';

/// All scenarios are read-only. No repair flag, stay or directory in the
/// caller is modified. A forecast is conditional on the supplied HR lists.
class ZoneLoad {
  const ZoneLoad(this.camp,this.corpus,this.female,this.total,this.busy,this.repair,this.reservedFree);
  final String camp,corpus;
  final bool female;
  final int total,busy,repair,reservedFree;
  int get free => total-busy-repair;
  int get operational => total-repair;
}

class DecisionFrame {
  const DecisionFrame(this.list,this.result,this.directory,this.zones);
  final RotationList list;
  final AllocationResult result;
  final Map<String,Person> directory;
  final List<ZoneLoad> zones;
  int get shortage => result.noPlace.where((n)=>!n.requiresClarification).length;
  int get clarification => result.noPlace.where((n)=>n.requiresClarification).length+
      [...result.placed,...result.returned].where((p)=>p.requiresReview).length;
  int get unmatchedDepartures => result.departed.where((d)=>d.bedId==null).length;
  int get busy => zones.fold(0,(n,z)=>n+z.busy);
  int get operational => zones.fold(0,(n,z)=>n+z.operational);
  int get free => zones.fold(0,(n,z)=>n+z.free);
  int get reservedFree => zones.fold(0,(n,z)=>n+z.reservedFree);
}

enum DecisionKind { repair, repack, exception }

class DecisionChange {
  const DecisionChange(this.person,this.fromBed,this.toBed);
  final Person person;
  final String? fromBed;
  final String toBed;
}

class DecisionOption {
  const DecisionOption({required this.kind,required this.title,required this.rooms,
    required this.changes,required this.remaining,required this.resolved,
    required this.projected});
  final DecisionKind kind;
  final String title;
  final List<String> rooms;
  final List<DecisionChange> changes;
  final int remaining,resolved;
  final AllocationResult projected;
  int get moves => changes.where((c)=>c.fromBed!=null).length;
  String get identity => '${kind.name}|${rooms.join(',')}|${changes.map((c)=>'${c.person.id}:${c.fromBed??''}>${c.toBed}').join(';')}';
}

class DecisionEngine {
  const DecisionEngine();

  CampModel _copyModel(CampModel m,Set<String> opened) => CampModel(
    rooms:[for(final r in m.rooms) Room(id:r.id,corpus:r.corpus,camp:r.camp,
      floor:r.floor,places:r.places,female:r.female,repair:r.repair&&!opened.contains(r.id))],
    beds:List.of(m.beds),people:Map.of(m.people));

  Map<String,Stay> _copyStays(Map<String,Stay> stays) => {
    for(final e in stays.entries) e.key:Stay(bedId:e.value.bedId,personId:e.value.personId,
      from:e.value.from,to:e.value.to,source:e.value.source,why:List.of(e.value.why))};

  List<ZoneLoad> loads(CampModel m,Map<String,Stay> stays){
    final groups=<String,List<Bed>>{};
    for(final b in m.beds){
      final r=m.roomById[b.roomId]!;
      groups.putIfAbsent('${r.camp}|${r.corpus}|${r.female}',()=>[]).add(b);
    }
    final out=<ZoneLoad>[];
    for(final beds in groups.values){
      final r=m.roomById[beds.first.roomId]!;
      final busy=beds.where((b)=>stays.containsKey(b.id)).length;
      final repair=beds.where((b)=>!stays.containsKey(b.id)&&m.roomById[b.roomId]!.repair).length;
      final reserved=beds.where((b)=>!stays.containsKey(b.id)&&!m.roomById[b.roomId]!.repair&&
        (b.fixedTab!=null||b.partnerTab!=null)).length;
      out.add(ZoneLoad(r.camp,r.corpus,r.female,beds.length,busy,repair,reserved));
    }
    out.sort((a,b)=>'${a.camp}|${a.corpus}|${a.female}'.compareTo('${b.camp}|${b.corpus}|${b.female}'));
    return List.unmodifiable(out);
  }

  /// All lists must be valid, strictly after the confirmed state and unique
  /// by date. Never merge independent external files with bundled demo lists.
  List<DecisionFrame> forecast(CampModel model,Map<String,Stay> initial,
      Map<String,Person> extra,DateTime after,Iterable<RotationList> lists){
    final sorted=lists.toList()..sort((a,b)=>a.date.compareTo(b.date));
    var previous=after;
    for(final l in sorted){
      if(l.blocked||!l.date.isAfter(previous)){
        throw FormatException('Неверная или повторная дата пересменки: ${l.fileName}');
      }
      previous=l.date;
    }
    final m=_copyModel(model,{});
    var state=_copyStays(initial);
    final ex=Map<String,Person>.of(extra);
    final out=<DecisionFrame>[];
    for(final l in sorted){
      final r=Allocator(m,state,extra:ex).run(l);
      ex.addAll(r.newPeople);
      final directory={...m.people,...ex};
      if(Allocator(m,r.stays,extra:directory).audit().isNotEmpty){
        throw StateError('Нарушение правил в прогнозе: ${l.fileName}');
      }
      out.add(DecisionFrame(l,r,Map.unmodifiable(directory),loads(m,r.stays)));
      state=r.stays;
    }
    return List.unmodifiable(out);
  }

  DecisionFrame frame(CampModel m,RotationList list,AllocationResult result,Map<String,Person> directory)
    => DecisionFrame(list,result,Map.unmodifiable({...m.people,...directory,...result.newPeople}),loads(m,result.stays));

  /// Simulate on the exact already computed draft, never displace a resident
  /// or sacrifice someone placed by baseline. Only useful audited options
  /// appear. Repacking may move algorithm-assigned, unpinned newcomers in
  /// this rotation, not confirmed occupants or manual assignments.
  List<DecisionOption> alternatives(CampModel model,DecisionFrame f){
    if(f.shortage==0||f.result.placed.any((p)=>p.requiresReview)||
      f.result.returned.any((p)=>p.requiresReview)) return const [];
    final result=f.result;
    final pending=result.noPlace.where((n)=>!n.requiresClarification).toList()
      ..sort((a,b)=>a.person.id.compareTo(b.person.id));
    final dates={for(final r in f.list.arrivals) r.tab:r.to};
    final arrivalIds=f.list.arrivals.map((r)=>r.tab).toSet();
    final before={for(final st in result.stays.values) st.personId:st.bedId};
    final options=<DecisionOption>[];
    void evaluate(DecisionKind kind,String title,Set<String> opened){
      final m=_copyModel(model,opened);
      final a=Allocator(m,_copyStays(result.stays),extra:f.directory);
      final placed=List<Placement>.of(result.placed);
      final left=List<NoPlace>.of(result.noPlace);
      final why=['Модель решения: $title','Правила 1–7 проверены'];
      List<Bed> bedsFor(Person p,String corpus){
        final list=a.candidates(p,corpus);
        list.sort((b,c){
          final x=a.busyIn(c.roomId).compareTo(a.busyIn(b.roomId));
          return x!=0?x:b.id.compareTo(c.id);
        });
        return list;
      }
      void settle(NoPlace n,Bed b){
        a.put(Stay(bedId:b.id,personId:n.person.id,from:result.date,
          to:dates[n.person.id]??result.date.add(const Duration(days:15)),
          source:StaySource.manual,why:why));
        left.remove(n);placed.add(Placement(person:n.person,bedId:b.id,why:why));
      }
      for(final n in pending){
        final p=n.person;
        if(!a.validPerson(p)||a.partnerPresent(p)||a.bedOf.containsKey(p.id))continue;
        var candidates=bedsFor(p,n.corpus);
        if(kind==DecisionKind.exception&&candidates.isEmpty){
          final corpora=(m.roomsByCamp[p.camp]??const <Room>[]).map((r)=>r.corpus).toSet().toList()..sort();
          candidates=[for(final c in corpora) if(c!=n.corpus&&c!='П4') ...bedsFor(p,c)];
        }
        if(kind==DecisionKind.repack&&candidates.isEmpty){
          // Free a room occupied only by movable new arrivals of another
          // shift, with each move to a lawful same-profile bed elsewhere.
          for(final room in m.zone(p.camp,n.corpus)){
            if(room.repair||room.female!=p.female||a.busyIn(room.id)==0)continue;
            final occupants=a.stays.values.where((st)=>m.bedById[st.bedId]?.roomId==room.id).toList();
            if(occupants.isEmpty||occupants.any((st)=>!arrivalIds.contains(st.personId)||
              st.source!=StaySource.algorithm||st.from!=result.date||m.pinnedBed.containsKey(st.personId)||
              !(a.people[st.personId]?.isNew??false)))continue;
            final trial=Allocator(m,_copyStays(a.stays),extra:f.directory);
            final moves=<Stay>[];
            var possible=true;
            for(final st in occupants){
              final resident=trial.people[st.personId]!;
              final targets=trial.candidates(resident,m.corpusFor(resident))
                .where((b)=>b.roomId!=room.id&&trial.roomShift(b.roomId)==resident.shift).toList()
                ..sort((b,c)=>b.id.compareTo(c.id));
              if(targets.isEmpty){possible=false;break;}
              final moved=Stay(bedId:targets.first.id,personId:st.personId,from:st.from,to:st.to,
                source:StaySource.manual,why:why);
              trial.put(moved);moves.add(moved);
            }
            if(!possible||trial.candidates(p,n.corpus).where((b)=>b.roomId==room.id).isEmpty||
                trial.audit().isNotEmpty)continue;
            for(final moved in moves){
              a.put(moved);
              final idx=placed.indexWhere((x)=>x.person.id==moved.personId);
              if(idx>=0)placed[idx]=Placement(person:a.people[moved.personId]!,bedId:moved.bedId,why:why);
            }
            candidates=bedsFor(p,n.corpus);break;
          }
        }
        if(candidates.isNotEmpty)settle(n,candidates.first);
      }
      final remaining=left.where((n)=>!n.requiresClarification).length;
      final resolved=f.shortage-remaining;
      if(resolved<=0||a.audit().isNotEmpty)return;
      if(before.keys.any((id)=>!a.bedOf.containsKey(id)))return;
      final changes=<DecisionChange>[
        for(final st in a.stays.values) if(before[st.personId]!=st.bedId)
          DecisionChange(a.people[st.personId]!,before[st.personId],st.bedId)
      ]..sort((a,b)=>a.person.id.compareTo(b.person.id));
      if(kind==DecisionKind.repair&&!changes.any((c)=>opened.contains(m.bedById[c.toBed]?.roomId)))return;
      if(kind==DecisionKind.exception&&!changes.any((c)=>m.roomOf(c.toBed).corpus!=m.corpusFor(c.person)))return;
      final projection=AllocationResult(date:result.date,fileName:result.fileName,
        returned:List.of(result.returned),placed:placed,noPlace:left,departed:List.of(result.departed),
        stays:a.stays,newPeople:Map.of(result.newPeople));
      options.add(DecisionOption(kind:kind,title:title,rooms:List.unmodifiable(opened.toList()..sort()),
        changes:List.unmodifiable(changes),remaining:remaining,resolved:resolved,projected:projection));
    }
    final repairs=model.rooms.where((r)=>r.repair&&pending.any((n)=>n.person.camp==r.camp&&
      n.corpus==r.corpus&&n.person.female==r.female)).map((r)=>r.id).toList()..sort();
    for(final id in repairs.take(20)){evaluate(DecisionKind.repair,'Завершить ремонт $id',{id});}
    if(repairs.length>1)evaluate(DecisionKind.repair,'Завершить ремонт подходящих комнат',repairs.toSet());
    evaluate(DecisionKind.repack,'Перераспределить новых сотрудников', {});
    evaluate(DecisionKind.exception,'Согласовать другой корпус того же лагеря',{});
    options.sort((a,b){
      final n=b.resolved.compareTo(a.resolved);if(n!=0)return n;
      final moves=a.moves.compareTo(b.moves);if(moves!=0)return moves;
      final k=a.kind.index.compareTo(b.kind.index);if(k!=0)return k;
      final r=a.rooms.length.compareTo(b.rooms.length);return r!=0?r:a.title.compareTo(b.title);
    });
    return List.unmodifiable(options);
  }
}
