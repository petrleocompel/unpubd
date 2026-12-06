import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:dcli/dcli.dart';

import '../unpubd_paths.dart';
import '../unpubd_settings.dart';
import 'installed.dart';

///
class DoctorCommand extends Command<void> {
  ///
  DoctorCommand();

  @override
  String get description => 'Displays the unpubd settings and status.';

  @override
  String get name => 'doctor';

  @override
  Future<void> run() async {
    final s = requireInstalled();
    print('Settings: ${UnpubdPaths().pathToSettingsDir}');
    print('Images: ghcr.io/petrleocompel/unpubd:${s.imageTag}, '
        'mongo:${s.mongoTag}');
    print('Read access: ${s.readAccess}');
    print('');
    await compose(['ps', '--all']);
    print('');

    final ready = await _readiness(s.localUrl);
    print('${s.localUrl}/readyz: ${ready ?? green('ready')}');
    print('Connect to the unpubd web interface via: ${blue(s.publicUrl)}');

    if (Env().exists(UnpubdSettings.pubHostedUrlKey)) {
      print('${UnpubdSettings.pubHostedUrlKey}='
          '${env[UnpubdSettings.pubHostedUrlKey]}');
    } else {
      print(orange(
          'Environment variable ${UnpubdSettings.pubHostedUrlKey} not found!'));
    }
  }

  /// Null when the server is ready, what is wrong otherwise.
  Future<String?> _readiness(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..findProxy = (_) => 'DIRECT';
    try {
      final request = await client.getUrl(Uri.parse('$url/readyz'));
      final response = await request.close();
      await response.drain<void>();
      return response.statusCode == HttpStatus.ok
          ? null
          : red('not ready (${response.statusCode})');
    } on Exception catch (error) {
      return red('not reachable ($error)');
    } finally {
      client.close(force: true);
    }
  }
}
