/// The variables of unpubd 0.2 and earlier, translated to the `UNPUB_*`
/// settings of unpub 3 so that an existing deployment starts on the new image.
library;

/// What [translateLegacyEnvironment] found.
class LegacyEnvironment {
  const LegacyEnvironment(this.variables, this.warnings);

  /// `UNPUB_*` variables to add to the environment. Never one that is
  /// already set.
  final Map<String, String> variables;

  /// What the operator should know, one line each. Never holds a secret.
  final List<String> warnings;

  bool get isEmpty => variables.isEmpty && warnings.isEmpty;
}

/// The database unpubd 0.2 used, whatever `MONGO_DATABASE` said.
const legacyDatabase = 'unpubd';

/// Translates the variables of unpubd 0.2 found in [environment].
///
/// A setting given through its `UNPUB_*` variable always wins: the legacy
/// variable is then ignored. Empty variables count as not set, as unpub
/// itself treats them.
LegacyEnvironment translateLegacyEnvironment(Map<String, String> environment) {
  final variables = <String, String>{};
  final warnings = <String>[];

  String? legacy(String name) {
    final value = environment[name]?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  // unpub matches UNPUB_* names ignoring underscores.
  final present = {
    for (final entry in environment.entries)
      if (entry.key.startsWith('UNPUB_') && entry.value.isNotEmpty)
        entry.key.replaceAll('_', ''),
  };
  bool isSet(String name) => present.contains(name.replaceAll('_', ''));

  void map(String name, String value, String from) {
    if (isSet(name)) return;
    variables[name] = value;
    warnings.add('$from: deprecated, use $name');
  }

  final user = legacy('MONGO_ROOT_USERNAME');
  final password = legacy('MONGO_ROOT_PASSWORD');
  final host = legacy('MONGO_HOST');
  if (user != null || password != null || host != null) {
    final credentials = user == null
        ? ''
        : password == null
            ? '${Uri.encodeComponent(user)}@'
            : '${Uri.encodeComponent(user)}:${Uri.encodeComponent(password)}@';
    final authSource = user == null ? '' : '?authSource=admin';
    map(
      'UNPUB_MONGO_URI',
      'mongodb://$credentials${host ?? 'mongodb'}:'
          '${legacy('MONGO_PORT') ?? '27017'}/$legacyDatabase$authSource',
      'MONGO_ROOT_USERNAME, MONGO_ROOT_PASSWORD, MONGO_HOST and MONGO_PORT',
    );
  }

  final port = legacy('UNPUBD_PORT');
  if (port != null) map('UNPUB_SERVER_PORT', port, 'UNPUBD_PORT');
  final listen = legacy('UNPUBD_HOST');
  if (listen != null) map('UNPUB_SERVER_HOST', listen, 'UNPUBD_HOST');

  final uploadTokens = _list(legacy('PRESHARED_UPLOAD_TOKENS'));
  if (uploadTokens.isNotEmpty) {
    map('UNPUB_AUTH_BOOTSTRAP_TOKEN', uploadTokens.first,
        'PRESHARED_UPLOAD_TOKENS');
    if (uploadTokens.length > 1 &&
        variables.containsKey('UNPUB_AUTH_BOOTSTRAP_TOKEN')) {
      warnings.add(
        'PRESHARED_UPLOAD_TOKENS has ${uploadTokens.length} tokens, only the '
        'first one can still publish: create a personal token for each of '
        'the others with "unpub admin create-token"',
      );
    }
  }
  final uploadEmail = legacy('PRESHARED_UPLOAD_EMAIL');
  if (uploadEmail != null) {
    map('UNPUB_AUTH_BOOTSTRAP_EMAIL', uploadEmail, 'PRESHARED_UPLOAD_EMAIL');
  }
  final readTokens = _list(legacy('PRESHARED_ALLOWED_TOKENS'));
  if (readTokens.isNotEmpty) {
    map('UNPUB_AUTH_READ_TOKENS', readTokens.join(','),
        'PRESHARED_ALLOWED_TOKENS');
  }

  final google = [
    'GOOGLE_SECRET_NAME',
    'GOOGLE_SECRET_REFRESH_TOKEN',
    'GOOGLE_SERVICE_ACCOUNT_JSON_BASE64',
  ].where((name) => legacy(name) != null).toList();
  if (google.isNotEmpty) {
    warnings.add(
      '${google.join(', ')} ${google.length == 1 ? 'is' : 'are'} ignored: '
      'tokens are no longer read from Google Secret Manager, create '
      'personal tokens with "unpub admin create-token" instead',
    );
  }

  // unpubd 0.2 asked for a token on every request. unpub 3 is readable by
  // anyone unless told otherwise, so a registry that comes from 0.2 stays
  // private until its operator decides.
  final isLegacy = user != null ||
      password != null ||
      host != null ||
      uploadTokens.isNotEmpty ||
      uploadEmail != null ||
      readTokens.isNotEmpty ||
      google.isNotEmpty;
  if (isLegacy && !isSet('UNPUB_AUTH_READ_ACCESS')) {
    variables['UNPUB_AUTH_READ_ACCESS'] = 'authenticated';
    warnings.add(
      'UNPUB_AUTH_READ_ACCESS is not set: keeping the registry private '
      '(authenticated), as unpubd 0.2 was. Set it to public or '
      'authenticated to choose',
    );
  }

  return LegacyEnvironment(variables, warnings);
}

List<String> _list(String? value) => value == null
    ? const []
    : [
        for (final item in value.split(','))
          if (item.trim().isNotEmpty) item.trim(),
      ];
