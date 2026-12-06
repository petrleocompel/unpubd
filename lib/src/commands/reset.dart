import 'package:args/command_runner.dart';
import 'package:dcli/dcli.dart';

import 'installed.dart';

///
class ResetCommand extends Command<void> {
  ///
  ResetCommand();

  @override
  String get description =>
      'Destroys the containers and volumes, deleting all existing packages!';

  @override
  String get name => 'reset';

  @override
  Future<void> run() async {
    requireInstalled();
    print(red('Proceeding will delete the database, with every user and '
        'token, and all existing packages!'));
    if (!confirm(red('Are you sure? '), defaultValue: false)) return;

    exitOnFailure(await compose(['down', '--volumes', '--remove-orphans']));
    print('Containers and volumes deleted. The settings are kept: '
        "'unpubd up' starts an empty registry.");
  }
}
