import 'package:args/command_runner.dart';

import '../env_file.dart';
import 'installed.dart';

///
class PullCommand extends Command<void> {
  ///
  PullCommand();

  @override
  String get description => 'Pulls the latest docker images.';

  @override
  String get name => 'pull';

  @override
  Future<void> run() async {
    requireInstalled();
    await pull();
  }

  static Future<void> pull() async {
    EnvFile.ensure();
    print('Pulling the latest docker images');
    exitOnFailure(await compose(['pull']));
  }
}
