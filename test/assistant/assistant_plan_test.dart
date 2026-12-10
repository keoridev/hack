import 'dart:convert';
import 'package:app_base/features/admin/domain/allocator.dart';
import 'package:app_base/features/admin/domain/camp_models.dart';
import 'package:app_base/features/admin/state/admin_store.dart';
import 'package:app_base/features/assistant/domain/assistant_engine.dart';
import 'package:app_base/features/assistant/domain/assistant_plan.dart';
import 'package:app_base/features/assistant/data/groq_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  Map<String,Object?> jsonPlan(AssistantIntent intent) => AssistantPlan(intent: intent).toJson();

  test('closed typed schema rejects extra keys, writes, malformed arguments', () {
    expect(AssistantPlan.fromJson(jsonPlan(AssistantIntent.forecast)).intent, AssistantIntent.forecast);
    for (final value in [
      {...jsonPlan(AssistantIntent.forecast), 'write': true},
      {...jsonPlan(AssistantIntent.forecast), 'intent': 'confirm'},
      {...jsonPlan(AssistantIntent.forecast), 'count': 20},
      {...jsonPlan(AssistantIntent.simulation), 'count': 201},
      {...jsonPlan(AssistantIntent.simulation), 'count': 1.5},
      {...jsonPlan(AssistantIntent.simulation), 'date': 'tomorrow'},
      {...jsonPlan(AssistantIntent.simulation), 'camp': 'unknown'},
      {'intent':'occupancy'},
    ]) {
      expect(() => AssistantPlan.fromJson(value), throwsFormatException);
    }
  });

  test('120B requests strict schema and carries only typed follow-up context', () async {
    final previous = AssistantPlan(intent: AssistantIntent.simulation, count: 25, date: 'next');
    final c = GroqClient(clientFactory: () => MockClient((r) async {
      final data = jsonDecode(r.body) as Map;
      expect(data['model'], 'openai/gpt-oss-120b');
      expect(data['reasoning_effort'], 'low');
      expect(data['response_format']['json_schema']['strict'], true);
      final input = jsonDecode(data['messages'][1]['content']) as Map;
      expect(input['question'], 'А если сорок?');
      expect(input['previous_plan']['count'], 25);
      expect(input['forecast_dates'], ['2026-12-12']);
      final result = AssistantPlan(intent: AssistantIntent.simulation, count: 40, date: 'next');
      return http.Response(jsonEncode({'choices':[{'message':{'content':jsonEncode(result.toJson())}}]}),200);
    }));
    final result = await c.planQuestion('А если сорок?', 'test-key',
      accountingDate: DateTime(2026,12,10), forecastDates: [DateTime(2026,12,12)], previous: previous);
    expect(result.count,40);
    expect(result.date,'next');
  });

  test('malicious or broken planner response is not dispatched', () async {
    final c = GroqClient(clientFactory: () => MockClient((_) async =>
      http.Response(jsonEncode({'choices':[{'message':{'content':'{"intent":"confirm"}'}}]}),200)));
    await expectLater(c.planQuestion('подтверди', 'test-key', accountingDate: DateTime(2026), forecastDates: []),
      throwsA(isA<GroqFailure>()));
  });

  test('simulation requires explicit date and unique local profile', () {
    final p = Person(id:'private-id',name:'private-name',sex:'М',dept:'Транспорт',
      position:'Водитель',category:'Рабочий',camp:kPioneer,shift:'Дневная');
    final s = AdminStore()..loading = false..model = CampModel(
      rooms:[Room(id:'P3-101',corpus:'П3',camp:kPioneer,floor:1,places:2,female:false,repair:false)],
      beds:[const Bed(id:'b1',roomId:'P3-101',fixedTab:'private-id'),const Bed(id:'b2',roomId:'P3-101')],
      people:{p.id:p});
    final engine = AssistantEngine(s);
    AssistantPlan plan(String? date, {String? position = 'Водитель'}) =>
      AssistantPlan(intent:AssistantIntent.simulation,count:3,date:date,camp:kPioneer,
        sex:'М',shift:'Дневная',department:'Транспорт',position:position);
    expect(executeAssistantPlan(engine, plan(null)).facts,isEmpty);
    expect(executeAssistantPlan(engine, plan('2030-01-01')).facts,isEmpty);
    expect(executeAssistantPlan(engine, plan('next', position:'Неизвестно')).facts,isEmpty);
    final report = executeAssistantPlan(engine, plan('next'));
    expect(report.facts['Дополнительно заезжают'],3);
    expect(report.facts['Подобраны места']! + report.facts['Без места']!,3);
    expect(s.stays,isEmpty);
    expect(s.extra,isEmpty);
    expect(s.draft,isNull);
    s.dispose();
  });
}
