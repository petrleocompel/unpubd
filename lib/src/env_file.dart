import 'dart:io';

import 'unpubd_paths.dart';
import 'unpubd_settings.dart';

/// The `.env` next to the Compose file: what Compose fills the file with, and
/// the `UNPUB_*` settings of the server.
// ignore: avoid_classes_with_only_static_members
class EnvFile {
  /// The variables `unpubd` owns, from the settings.
  static Map<String, String> managed(UnpubdSettings s) => {
        'UNPUBD_TAG': s.imageTag,
        'MONGO_TAG': s.mongoTag,
        'MONGO_PASSWORD': s.mongoRootPassword,
        'HOST_ADDRESS': s.unpubHost,
        'HOST_PORT': s.unpubPort,
        'UNPUB_MONGO_URI': 'mongodb://root:${s.mongoRootPassword}'
            '@mongo:27017/${s.mongoDatabase}?authSource=admin',
        'UNPUB_SERVER_PUBLIC_URL': s.publicUrl,
        'UNPUB_AUTH_READ_ACCESS': s.readAccess,
        if (s.adminEmail.isNotEmpty) 'UNPUB_AUTH_ADMIN_EMAIL': s.adminEmail,
        if (s.adminPassword.isNotEmpty)
          'UNPUB_AUTH_ADMIN_PASSWORD': s.adminPassword,
        ...s.legacyVariables,
      };

  /// Writes the managed variables, keeping every other line of the file, so
  /// that further `UNPUB_*` settings can be added to it by hand.
  static void write() {
    final file = File(UnpubdPaths().pathToDotEnv);
    final existing = file.existsSync() ? file.readAsLinesSync() : <String>[];
    file.writeAsStringSync(merge(existing, managed(UnpubdSettings())));
  }

  /// Writes the file unless it exists.
  static void ensure() {
    if (!File(UnpubdPaths().pathToDotEnv).existsSync()) write();
  }

  /// [existing] with the [variables] set: in place where a line already sets
  /// one, at the end otherwise.
  static String merge(List<String> existing, Map<String, String> variables) {
    final pending = {...variables};
    final lines = <String>[];
    for (final line in existing) {
      final name = _nameOf(line);
      if (name != null && variables.containsKey(name)) {
        // A name set twice keeps its first line only.
        if (pending.containsKey(name)) {
          lines.add('$name=${pending.remove(name)}');
        }
      } else {
        lines.add(line);
      }
    }
    while (lines.isNotEmpty && lines.last.trim().isEmpty) {
      lines.removeLast();
    }
    for (final MapEntry(key: name, :value) in pending.entries) {
      lines.add('$name=$value');
    }
    return '${lines.join('\n')}\n';
  }

  static String? _nameOf(String line) {
    final match = RegExp(r'^\s*(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=')
        .firstMatch(line);
    return match?.group(1);
  }
}
