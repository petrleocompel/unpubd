import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:unpub/unpub.dart';

/// Asks the server of this container for `/readyz`.
///
/// Answers the exit code: 0 when the server is ready, 1 when it is not, 64
/// for wrong usage. The port comes from the same configuration as `serve`.
Future<int> runHealthcheck(
  List<String> args, {
  Map<String, String>? environment,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final parser = ArgParser()
    ..addOption('config',
        abbr: 'c', valueHelp: 'path', help: 'The config file given to serve.')
    ..addOption('port',
        abbr: 'p', valueHelp: 'number', help: 'Overrides server.port.')
    ..addFlag('help', abbr: 'h', negatable: false);
  final ArgResults options;
  try {
    options = parser.parse(args);
  } on FormatException catch (error) {
    stderr
      ..writeln(error.message)
      ..writeln(parser.usage);
    return 64;
  }
  if (options.flag('help')) {
    stdout
      ..writeln('Check that the server in this container is ready.')
      ..writeln()
      ..writeln('Usage: unpub healthcheck [arguments]')
      ..writeln(parser.usage);
    return 0;
  }

  final Config config;
  try {
    config = Config.load(
      path: options.option('config'),
      port: options.option('port'),
      environment: environment,
    );
  } on ConfigException catch (error) {
    stderr.writeln(error);
    return 1;
  }

  final uri = Uri(
    scheme: 'http',
    host: _loopbackFor(config.server.host),
    port: config.server.port,
    path: '/readyz',
  );
  final client = HttpClient()
    ..connectionTimeout = timeout
    // The server is on this machine, whatever HTTP_PROXY says.
    ..findProxy = (_) => 'DIRECT';
  try {
    final request = await client.getUrl(uri).timeout(timeout);
    final response = await request.close().timeout(timeout);
    final body = await utf8.decodeStream(response).timeout(timeout);
    if (response.statusCode == HttpStatus.ok) return 0;
    stderr.writeln('$uri answered ${response.statusCode}: ${body.trim()}');
    return 1;
  } on Exception catch (error) {
    stderr.writeln('$uri: $error');
    return 1;
  } finally {
    client.close(force: true);
  }
}

/// An address that reaches a server listening on [host] from the same machine.
String _loopbackFor(String host) => switch (host) {
      '0.0.0.0' || '' => '127.0.0.1',
      '::' => '::1',
      _ => host,
    };
