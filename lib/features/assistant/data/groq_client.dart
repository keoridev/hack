import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/assistant_engine.dart';

class GroqFailure implements Exception {
  const GroqFailure(this.message);
  final String message;
}

/// Demo BYOK. No key persistence or raw chat uploads.
class GroqClient {
  GroqClient({http.Client Function()? clientFactory, this.timeout = const Duration(seconds: 15),
    this.model = 'openai/gpt-oss-20b'}) : _factory = clientFactory ?? http.Client.new;
  final http.Client Function() _factory;
  final Duration timeout;
  final String model;
  static final endpoint = Uri.https('api.groq.com', '/openai/v1/chat/completions');

  Future<String> explain(AssistantReport report, String key) async {
    if (key.trim().isEmpty) throw const GroqFailure('Подключите ключ Groq.');
    if (report.facts.isEmpty || report.intent == AssistantIntent.unknown) throw const GroqFailure('Нет данных для пояснения.');
    final client = _factory();
    try {
      final response = await client.post(endpoint,
        headers: {'Authorization': 'Bearer ' + key.trim(), 'Content-Type': 'application/json'},
        body: jsonEncode({'model': model, 'temperature': 0.2, 'max_completion_tokens': 700,
          'messages': [
            {'role': 'system', 'content': 'Ты помощник коменданта. Ответь по-русски, не более трёх коротких предложений. Используй только агрегированные показатели, не выдумывай факты, не обещай размещение, не повторяй числа. Подскажи, что проверить. Ты не выполняешь действий.'},
            {'role': 'user', 'content': jsonEncode(report.cloudPayload)},
          ]})).timeout(timeout);
      if (response.statusCode == 401 || response.statusCode == 403) throw const GroqFailure('Groq не принял ключ или доступ к модели.');
      if (response.statusCode == 429) throw const GroqFailure('Лимит Groq исчерпан. Локальный расчёт доступен.');
      if (response.statusCode != 200) throw const GroqFailure('Groq недоступен. Локальный расчёт доступен.');
      if (response.bodyBytes.length > 65536) throw const GroqFailure('Ответ Groq слишком большой.');
      final dynamic decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map || decoded['choices'] is! List) throw const GroqFailure('Некорректный ответ Groq.');
      final choices = decoded['choices'] as List;
      final first = choices.isEmpty ? null : choices.first;
      final message = first is Map ? first['message'] : null;
      final content = message is Map ? message['content'] : null;
      if (content is! String || content.trim().isEmpty || content.length > 1500) throw const GroqFailure('Groq не вернул подходящее пояснение.');
      return content.trim();
    } on GroqFailure { rethrow; }
    on TimeoutException { throw const GroqFailure('Groq не ответил вовремя. Повторите запрос.'); }
    catch (_) { throw const GroqFailure('Не удалось подключиться к Groq. Локальный расчёт доступен.'); }
    finally { client.close(); }
  }
}
