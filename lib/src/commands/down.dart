import 'package:args/command_runner.dart';

import 'installed.dart';

///
class DownCommand extends Command<void> {
  ///
  DownCommand();

  @override
  String get description => 'Stops the unpubd daemon.';

  @override
  String get name => 'down';

  @override
  Future<void> run() async {
    requireInstalled();
    print('Stopping unpubd');
    exitOnFailure(await compose(['down', '--remove-orphans']));
  }
}
