import 'dart:io';

import 'unpubd_paths.dart';

/// Runs `docker compose` with [args] in the settings directory, on this
/// terminal, and answers its exit code.
Future<int> compose(List<String> args) async {
  final process = await Process.start(
    'docker',
    ['compose', ...args],
    workingDirectory: UnpubdPaths().pathToSettingsDir,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}

/// Whether `docker compose`, the plugin, is installed.
bool get hasCompose {
  try {
    return Process.runSync('docker', ['compose', 'version']).exitCode == 0;
  } on ProcessException {
    return false;
  }
}
