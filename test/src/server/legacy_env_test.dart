import 'package:test/test.dart';
import 'package:unpub/unpub.dart';
import 'package:unpubd/src/server/legacy_env.dart';

void main() {
  test('an environment without legacy variables is left alone', () {
    final result = translateLegacyEnvironment({
      'PATH': '/usr/bin',
      'UNPUB_MONGO_URI': 'mongodb://mongo:27017/dart_pub',
      // Compose passes its own variables on: they are not legacy ones.
      'MONGO_PASSWORD': 'secret',
      'HOST_PORT': '8080',
    });

    expect(result.isEmpty, isTrue);
  });

  test('the compose file of unpubd 0.2 keeps its database and stays private',
      () {
    final result = translateLegacyEnvironment({
      'MONGO_ROOT_USERNAME': 'admin',
      'MONGO_ROOT_PASSWORD': 'p@ss/word',
      'MONGO_DATABASE': 'admin',
      'MONGO_HOST': 'mongodb',
      'MONGO_PORT': '27018',
      'UNPUBD_PORT': '4001',
      'PRESHARED_ALLOWED_TOKENS': 'x, y,b',
      'PRESHARED_UPLOAD_EMAIL': 'info@example.com',
      'PRESHARED_UPLOAD_TOKENS': 'up1,up2',
      'GOOGLE_SECRET_NAME': '',
    });

    expect(result.variables, {
      // unpubd 0.2 ignored MONGO_DATABASE and used `unpubd`.
      'UNPUB_MONGO_URI':
          'mongodb://admin:p%40ss%2Fword@mongodb:27018/unpubd?authSource=admin',
      'UNPUB_SERVER_PORT': '4001',
      'UNPUB_AUTH_BOOTSTRAP_TOKEN': 'up1',
      'UNPUB_AUTH_BOOTSTRAP_EMAIL': 'info@example.com',
      'UNPUB_AUTH_READ_TOKENS': 'x,y,b',
      'UNPUB_AUTH_READ_ACCESS': 'authenticated',
    });
    expect(result.warnings, anyElement(contains('only the first one')));
    expect(result.warnings.join('\n'), isNot(contains('p@ss')));
    expect(result.warnings.join('\n'), isNot(contains('up1')));
  });

  test('unpub accepts the translation', () {
    final result = translateLegacyEnvironment({
      'MONGO_ROOT_USERNAME': 'root',
      'MONGO_ROOT_PASSWORD': 'p@ss word:1',
      'UNPUBD_PORT': '4001',
      'PRESHARED_ALLOWED_TOKENS': 'x,y',
      'PRESHARED_UPLOAD_EMAIL': 'info@example.com',
      'PRESHARED_UPLOAD_TOKENS': 'up1',
    });

    final config = Config.parse(null, environment: result.variables);

    expect(config.mongo.uri,
        'mongodb://root:p%40ss%20word%3A1@mongodb:27017/unpubd?authSource=admin');
    expect(config.server.port, 4001);
    expect(config.auth.readAccess, ReadAccess.authenticated);
    expect(config.auth.readTokens, ['x', 'y']);
    expect(config.auth.bootstrapToken, 'up1');
    expect(config.auth.bootstrapEmail, 'info@example.com');
  });

  test('a setting given as UNPUB_* wins over its legacy variable', () {
    final result = translateLegacyEnvironment({
      'MONGO_HOST': 'mongodb',
      'UNPUB_MONGO_URI': 'mongodb://other:27017/dart_pub',
      'UNPUBD_PORT': '4001',
      // unpub ignores the underscores of a name.
      'UNPUB_SERVERPORT': '5000',
      'PRESHARED_ALLOWED_TOKENS': 'x',
      'UNPUB_AUTH_READ_ACCESS': 'public',
    });

    expect(result.variables, {'UNPUB_AUTH_READ_TOKENS': 'x'});
  });

  test('an empty UNPUB_* variable does not count as set', () {
    final result = translateLegacyEnvironment({
      'MONGO_HOST': 'db',
      'UNPUB_MONGO_URI': '',
    });

    expect(result.variables['UNPUB_MONGO_URI'], 'mongodb://db:27017/unpubd');
  });

  test('Google Secret Manager variables are reported and keep it private', () {
    final result = translateLegacyEnvironment({
      'GOOGLE_SECRET_NAME': '/projects/1/secrets/s/versions/latest',
      'GOOGLE_SERVICE_ACCOUNT_JSON_BASE64': 'e30=',
    });

    expect(result.variables, {'UNPUB_AUTH_READ_ACCESS': 'authenticated'});
    expect(result.warnings, anyElement(contains('Google Secret Manager')));
    expect(result.warnings.join('\n'), isNot(contains('e30=')));
  });
}
