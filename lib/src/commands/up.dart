import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:dcli/dcli.dart';

import '../env_file.dart';
import 'installed.dart';

///
class UpCommand extends Command<void> {
  ///
  UpCommand() {
    argParser
      ..addFlag('detach',
          abbr: 'd', help: 'Start unpubd as a background daemon')
      ..addFlag('discard-old-container',
          negatable: false,
          help: 'Remove the container of unpubd 0.2, with the package '
              'archives it holds.');
  }

  @override
  String get description => 'Starts the unpubd daemon.';

  @override
  String get name => 'up';

  @override
  Future<void> run() async {
    requireInstalled();
    EnvFile.ensure();

    if (!argResults!.flag('discard-old-container') && _oldContainerExists()) {
      printerr(red('''
The container of unpubd 0.2 still exists, and the package archives are inside
it. Starting this version removes that container.

Save the archives first:
  docker stop unpubd
  docker cp unpubd:/unpub/packages ./unpubd-packages

then run 'unpubd up --discard-old-container' and follow
https://petrleocompel.github.io/unpubd/upgrade'''));
      exit(1);
    }

    print('Starting unpubd');
    exitOnFailure(await compose([
      'up',
      // The services of unpubd 0.2 had other names.
      '--remove-orphans',
      if (argResults!.flag('detach')) '--detach',
    ]));
  }

  /// Whether the server container of unpubd 0.2 is around. Its service was
  /// called `unpubd`, the one of this version is `unpub`.
  bool _oldContainerExists() {
    final result = Process.runSync('docker', [
      'ps',
      '--all',
      '--quiet',
      '--filter',
      'label=com.docker.compose.project=unpubd',
      '--filter',
      'label=com.docker.compose.service=unpubd',
    ]);
    return result.exitCode == 0 && (result.stdout as String).trim().isNotEmpty;
  }
}
