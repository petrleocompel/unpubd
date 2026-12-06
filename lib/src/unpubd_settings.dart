import 'dart:math';

import 'package:dcli/dcli.dart';
import 'package:settings_yaml/settings_yaml.dart';

import 'unpubd_paths.dart';

/// The answers `unpubd install` and `unpubd config` keep in `unpubd.yaml`.
class UnpubdSettings {
  UnpubdSettings._(this.settings, {required this.isUpgrade});

  factory UnpubdSettings() => _self!;

  /// Loads the settings, or starts empty ones when the file does not exist.
  factory UnpubdSettings.load() {
    if (_self != null) return _self!;
    final path = pathToSettings;
    final existed = exists(path);
    final settings = SettingsYaml.load(pathToSettings: path);
    return _self = UnpubdSettings._(
      settings,
      // An installation of unpubd 0.2 has a database password and none of
      // the settings this version added.
      isUpgrade: existed &&
          settings.validString('mongo_root_password') &&
          !settings.validString('read_access'),
    );
  }

  /// Forgets the loaded settings, so that a test can load others.
  static void reset() => _self = null;

  static const pubHostedUrlKey = 'PUB_HOSTED_URL';

  static UnpubdSettings? _self;

  final SettingsYaml settings;

  /// Whether these settings were written by unpubd 0.2 or earlier.
  final bool isUpgrade;

  static String get pathToSettings => UnpubdPaths().pathToSettings;

  /// The database unpubd 0.2 used, and this version keeps using.
  String get mongoDatabase =>
      settings.asString('mongo_database', defaultValue: 'unpubd');

  String get mongoRootPassword => settings.asString('mongo_root_password');
  set mongoRootPassword(String value) =>
      settings['mongo_root_password'] = value;

  /// The tag of the `mongo` image. An installation of unpubd 0.2 stays on
  /// the release it ran: MongoDB cannot skip a major release on upgrade.
  String get mongoTag => settings.asString('mongo_tag',
      defaultValue: isUpgrade ? legacyMongoTag : defaultMongoTag);
  static const defaultMongoTag = '7';
  static const legacyMongoTag = '5.0.13';

  /// The tag of the `ghcr.io/petrleocompel/unpubd` image.
  String get imageTag => settings.asString('image_tag', defaultValue: 'latest');

  /// The port of this machine the registry is reached on.
  String get unpubPort => settings.asString('unpub_port', defaultValue: '4000');
  set unpubPort(String value) => settings['unpub_port'] = value;

  /// The address of this machine the port is opened on.
  String get unpubHost =>
      settings.asString('unpub_host', defaultValue: '0.0.0.0');

  /// What clients call the registry, `server.publicUrl` of unpub.
  String get publicUrl =>
      settings.asString('public_url', defaultValue: localUrl);
  set publicUrl(String value) => settings['public_url'] = value;

  /// The registry as seen from this machine.
  String get localUrl => 'http://localhost:$unpubPort';

  /// `public` or `authenticated`, `auth.readAccess` of unpub. unpubd 0.2
  /// asked for a token on every request, so an upgrade stays private.
  String get readAccess => settings.asString('read_access',
      defaultValue: isUpgrade ? 'authenticated' : 'public');
  set readAccess(String value) => settings['read_access'] = value;

  String get adminEmail => settings.asString('admin_email');
  set adminEmail(String value) => settings['admin_email'] = value;

  String get adminPassword => settings.asString('admin_password');
  set adminPassword(String value) => settings['admin_password'] = value;

  /// The variables of unpubd 0.2 a hand-edited `unpubd.yaml` may hold. The
  /// image still understands them, see `legacy_env.dart`.
  Map<String, String> get legacyVariables => {
        for (final MapEntry(key: setting, value: variable) in const {
          'preshared_allowed_tokens': 'PRESHARED_ALLOWED_TOKENS',
          'preshared_upload_email': 'PRESHARED_UPLOAD_EMAIL',
          'preshared_upload_tokens': 'PRESHARED_UPLOAD_TOKENS',
        }.entries)
          if (settings.validString(setting))
            variable: settings.asString(setting),
      };

  Future<void> save() => settings.save();
}

/// A random password of [length] letters and digits.
String generateRandomString(int length) {
  final random = Random.secure();
  const chars =
      'AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuVvWwXxYyZz1234567890';
  return List.generate(length, (_) => chars[random.nextInt(chars.length)])
      .join();
}
