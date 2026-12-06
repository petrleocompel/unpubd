import 'package:args/command_runner.dart';
import 'package:dcli/dcli.dart';

import '../unpubd_paths.dart';
import '../unpubd_settings.dart';
import '../version/version.g.dart';
import 'config.dart';
import 'installed.dart';
import 'pull.dart';

///
class InstallCommand extends Command<void> {
  ///
  InstallCommand();

  @override
  String get description => 'Installs unpubd.';

  @override
  String get name => 'install';

  @override
  Future<void> run() async {
    print(orange('Installing unpubd version: $packageVersion.'));
    requireDocker();

    if (!exists(UnpubdPaths().pathToSettingsDir)) {
      createDir(UnpubdPaths().pathToSettingsDir, recursive: true);
    }
    final s = UnpubdSettings.load();

    await ConfigCommand().config();
    await PullCommand.pull();

    print(blue('''

To start the registry:
  - Run 'unpubd up' to start it in the foreground.
  - Run 'unpubd up --detach' to start it in the background.

Then log in on ${s.publicUrl} as ${s.adminEmail}, or create a token for
'dart pub' and 'flutter pub':
  unpubd admin create-token --email ${s.adminEmail} --name laptop
  dart pub token add ${s.publicUrl}

Use 'unpub' or 'funpub' in place of 'dart pub' and 'flutter pub' to resolve
through the registry, or set the PUB_HOSTED_URL environment variable.
'''));
    print(green('Install of unpubd complete.'));
  }
}
