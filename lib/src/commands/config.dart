import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:dcli/dcli.dart';

import '../compose_file.dart';
import '../env_file.dart';
import '../unpubd_paths.dart';
import '../unpubd_settings.dart';
import 'installed.dart';

///
class ConfigCommand extends Command<void> {
  ///
  ConfigCommand();

  @override
  String get description => 'Configures unpubd.';

  @override
  String get name => 'config';

  @override
  Future<void> run() async {
    requireInstalled();
    await config();
  }

  /// Asks for the settings, then writes the Compose file and its `.env`.
  Future<void> config() async {
    print('Configure unpubd');
    final s = UnpubdSettings();
    if (s.isUpgrade) {
      print(orange('''
This is an installation of unpubd 0.2. It keeps its database, on MongoDB
${s.mongoTag}, and stays private: every request needs a token.

The package archives are inside the old container and are not moved for you.
Read the upgrade guide before you start this version:
https://petrleocompel.github.io/unpubd/upgrade
'''));
    }
    await promptForConfig(s);
    writeDockerFiles();
  }

  Future<void> promptForConfig(UnpubdSettings s) async {
    if (stdin.hasTerminal) _prompt(s);

    // The database is created with this password and keeps it.
    if (s.mongoRootPassword.isEmpty) {
      s.mongoRootPassword = generateRandomString(32);
    }
    // Recorded, so that a later default never moves the database to another
    // MongoDB release.
    s.settings['mongo_tag'] = s.mongoTag;
    await s.save();

    if (s.adminEmail.isEmpty) {
      print(orange('No administrator was set. Once the registry runs, create '
          'one with: unpubd admin create-user --email <address> --role admin '
          '--password-stdin'));
    }
  }

  void _prompt(UnpubdSettings s) {
    s
      ..unpubPort = ask('Port on this machine:',
          validator: Ask.all([Ask.integer, Ask.valueRange(1, 65535)]),
          defaultValue: s.unpubPort)
      ..publicUrl = ask('Public URL (what clients call the registry):',
          validator: Ask.url(protocols: ['http', 'https']),
          defaultValue:
              s.settings.validString('public_url') ? s.publicUrl : s.localUrl)
      ..readAccess = ask('Who may read packages (public or authenticated):',
          validator: Ask.inList(['public', 'authenticated']),
          defaultValue: s.readAccess);

    // unpub only reads the administrator while it has no users.
    if (s.adminEmail.isEmpty) {
      s
        ..adminEmail =
            ask('Email of the first administrator:', validator: Ask.email)
        ..adminPassword = ask('Password of the first administrator:',
            hidden: true, validator: Ask.lengthMin(8));
    }
  }

  void writeDockerFiles() {
    File(UnpubdPaths().pathToDockerCompose).writeAsStringSync(composeFile);
    EnvFile.write();
  }
}
