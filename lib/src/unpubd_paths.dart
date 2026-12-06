import 'package:dcli/dcli.dart';
import 'package:path/path.dart';

/// Where `unpubd` keeps the files of an installation.
class UnpubdPaths {
  factory UnpubdPaths() => _self;

  factory UnpubdPaths.forTest(String settingsRoot) =>
      _self = UnpubdPaths._internal(settingsRoot);

  UnpubdPaths._internal(this._settingsRoot);
  static UnpubdPaths _self = UnpubdPaths._internal(HOME);

  final String _settingsRoot;

  /// The settings directory, `~/.unpubd` unless `UNPUBD_PATH` names another.
  ///
  /// `UPUBD_PATH` is the misspelt name earlier versions read.
  late final String pathToSettingsDir =
      env['UNPUBD_PATH'] ?? env['UPUBD_PATH'] ?? join(_settingsRoot, '.unpubd');

  late final String pathToSettings = join(pathToSettingsDir, 'unpubd.yaml');

  late final String pathToDockerCompose =
      join(pathToSettingsDir, 'docker-compose.yaml');

  late final String pathToDotEnv = join(pathToSettingsDir, '.env');
}
