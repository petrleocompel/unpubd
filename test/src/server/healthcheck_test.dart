import 'dart:io';

import 'package:test/test.dart';
import 'package:unpubd/src/server/healthcheck.dart';

void main() {
  late HttpServer server;
  var status = HttpStatus.ok;
  final paths = <String>[];

  setUp(() async {
    status = HttpStatus.ok;
    paths.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      paths.add(request.uri.path);
      request.response.statusCode = status;
      request.response.write('{"status":"x"}');
      await request.response.close();
    });
  });

  tearDown(() => server.close(force: true));

  Map<String, String> environment() => {
        'UNPUB_SERVER_HOST': '0.0.0.0',
        'UNPUB_SERVER_PORT': '${server.port}',
      };

  test('a ready server is healthy', () async {
    expect(await runHealthcheck([], environment: environment()), 0);
    expect(paths, ['/readyz']);
  });

  test('a server that is not ready is unhealthy', () async {
    status = HttpStatus.serviceUnavailable;

    expect(await runHealthcheck([], environment: environment()), 1);
  });

  test('no server is unhealthy', () async {
    final port = server.port;
    await server.close(force: true);

    expect(
      await runHealthcheck([],
          environment: {'UNPUB_SERVER_PORT': '$port'},
          timeout: const Duration(seconds: 1)),
      1,
    );
  });

  test('--port overrides the configuration', () async {
    expect(
      await runHealthcheck(['--port', '${server.port}'],
          environment: {'UNPUB_SERVER_PORT': '1'}),
      0,
    );
  });

  test('an unknown option is a usage error', () async {
    expect(await runHealthcheck(['--nope'], environment: environment()), 64);
  });
}
