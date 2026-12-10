import 'dart:convert';
import 'dart:io';

const _name = 'groq_key.txt';
const _limit = 4096;

/// The optional directory makes file behavior independently testable.
/// No secrets or filesystem errors are ever printed.
Future<String?> loadGroqKey({String? directory}) async {
  if (!Platform.isWindows && !Platform.isLinux && !Platform.isMacOS) {
    return null;
  }
  try {
    final directories = directory == null
        ? {File(Platform.resolvedExecutable).parent.path, Directory.current.path}
        : {directory};
    for (final dir in directories) {
      final file = File(dir + Platform.pathSeparator + _name);
      final type = await FileSystemEntity.type(file.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      // Fail closed for an explicitly present but invalid configuration.
      if (type != FileSystemEntityType.file) return null;
      final handle = await file.open();
      try {
        final bytes = await handle.read(_limit + 1);
        if (bytes.isEmpty || bytes.length > _limit) return null;
        final key = utf8.decode(bytes).trim();
        if (key.length < 12 || key.length > 512 ||
            !RegExp(r'^gsk_[A-Za-z0-9_-]+$').hasMatch(key) ||
            key.contains('\n') || key.contains('\r')) return null;
        return key;
      } finally {
        await handle.close();
      }
    }
  } catch (_) {
    // Missing/invalid permissions or invalid UTF-8: local mode.
  }
  return null;
}
