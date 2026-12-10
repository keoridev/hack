import 'dart:io';

import 'package:app_base/features/assistant/data/groq_key_loader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;
  late File file;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('assistant-config-');
    file = File(directory.path + Platform.pathSeparator + 'groq_key.txt');
  });
  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('missing file keeps local mode', () async {
    expect(await loadGroqKey(directory: directory.path), isNull);
  });

  test('single test token with whitespace and CRLF', () async {
    await file.writeAsString('  gsk_fixture_token_1234\r\n');
    expect(await loadGroqKey(directory: directory.path), 'gsk_fixture_token_1234');
  });

  test('rejects empty, malformed, multiline and oversized values', () async {
    for (final value in ['', 'not_a_key', 'gsk_short', 'gsk_fixture_token_1234\nsecond',
      'gsk_fixture token_1234', 'gsk_' + List.filled(5000, 'a').join()]) {
      await file.writeAsString(value);
      expect(await loadGroqKey(directory: directory.path), isNull);
    }
  });

  test('rejects invalid UTF-8', () async {
    await file.writeAsBytes([255, 254, 0]);
    expect(await loadGroqKey(directory: directory.path), isNull);
  });

  test('rejects a directory instead of a key file', () async {
    await Directory(file.path).create();
    expect(await loadGroqKey(directory: directory.path), isNull);
  });

  test('rejects symbolic link', () async {
    final target = File(directory.path + Platform.pathSeparator + 'fixture.txt');
    await target.writeAsString('gsk_fixture_token_1234');
    await Link(file.path).create(target.path);
    expect(await loadGroqKey(directory: directory.path), isNull);
  }, skip: Platform.isWindows);
}
