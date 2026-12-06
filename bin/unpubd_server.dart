/// The program of the Docker image, installed there as `/app/unpub`.
///
/// It is the command line of unpub (`serve`, `migrate`, `admin`, `version`)
/// with two additions:
///
/// - the variables of unpubd 0.2 (`MONGO_HOST`, `PRESHARED_UPLOAD_TOKENS`, ...)
///   are translated to the `UNPUB_*` settings of unpub 3, with a warning for
///   each, so that an existing deployment starts on this image;
/// - `healthcheck` asks the running server for `/readyz`, because the image
///   has no shell and no curl to do it with.
library;

import 'dart:async';
import 'dart:io';

// The command line of unpub is not part of its public library.
// ignore: implementation_imports
import 'package:unpub/src/cli/cli.dart';
import 'package:unpubd/src/server/healthcheck.dart';
import 'package:unpubd/src/server/legacy_env.dart';

/// Set for the process that runs with the translated variables.
const _translated = 'UNPUBD_LEGACY_ENV_TRANSLATED';

Future<void> main(List<String> args) async {
  final environment = Platform.environment;
  final legacy = environment.containsKey(_translated)
      ? const LegacyEnvironment({}, [])
      : translateLegacyEnvironment(environment);

  final isHealthcheck = args.isNotEmpty && args.first == 'healthcheck';
  if (!isHealthcheck) {
    for (final warning in legacy.warnings) {
      stderr.writeln('unpubd: $warning');
    }
    if (legacy.warnings.isNotEmpty) {
      stderr.writeln(
          'unpubd: see https://petrleocompel.github.io/unpubd/upgrade');
    }
  }

  final int code;
  if (legacy.variables.isNotEmpty) {
    // unpub reads its settings from the environment of the process, which
    // cannot be changed from inside it.
    code = await _runAgain(args, legacy.variables);
  } else if (isHealthcheck) {
    code = await runHealthcheck(args.skip(1).toList());
  } else {
    code = await runCli(args);
  }
  await Future.wait([stdout.flush(), stderr.flush()]);
  exit(code);
}

/// Runs this program again with [variables] added, and waits for it.
Future<int> _runAgain(List<String> args, Map<String, String> variables) async {
  final script = Platform.script.toFilePath();
  final compiled = !script.endsWith('.dart') &&
      !script.endsWith('.dill') &&
      !script.endsWith('.snapshot');
  final process = await Process.start(
    Platform.resolvedExecutable,
    [
      if (!compiled) ...[...Platform.executableArguments, script],
      ...args,
    ],
    environment: {...variables, _translated: '1'},
    mode: ProcessStartMode.inheritStdio,
  );

  // `docker stop` signals this process only. A terminal signals both itself,
  // and unpub exits at once on a second signal, so Ctrl-C is not passed on.
  final signals = [
    ProcessSignal.sigterm.watch().listen(process.kill),
    ProcessSignal.sigint.watch().listen((signal) {
      if (!stdin.hasTerminal) process.kill(signal);
    }),
  ];
  final code = await process.exitCode;
  for (final signal in signals) {
    await signal.cancel();
  }
  // A negative code is the signal that ended the process.
  return code < 0 ? 128 - code : code;
}
