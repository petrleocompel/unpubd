import 'dart:io';

import 'package:test/test.dart';
import 'package:unpubd/src/compose_file.dart';
import 'package:unpubd/src/env_file.dart';

void main() {
  group('EnvFile.merge', () {
    test('writes the variables to an empty file', () {
      expect(EnvFile.merge([], {'A': '1', 'B': '2'}), 'A=1\nB=2\n');
    });

    test('replaces managed lines in place and keeps every other line', () {
      final merged = EnvFile.merge([
        '# my settings',
        'HOST_PORT=4000',
        'UNPUB_UPSTREAM_MODE=proxy',
        '',
        'export UNPUB_SERVER_PUBLIC_URL = http://old',
        '',
      ], {
        'HOST_PORT': '8080',
        'UNPUB_SERVER_PUBLIC_URL': 'https://pub.example.com',
        'MONGO_TAG': '7',
      });

      expect(
          merged,
          '# my settings\n'
          'HOST_PORT=8080\n'
          'UNPUB_UPSTREAM_MODE=proxy\n'
          '\n'
          'UNPUB_SERVER_PUBLIC_URL=https://pub.example.com\n'
          'MONGO_TAG=7\n');
    });

    test('a managed name set twice keeps one line', () {
      expect(EnvFile.merge(['A=1', 'A=2'], {'A': '3'}), 'A=3\n');
    });
  });

  test('the embedded Compose file is docker-compose.yaml', () {
    expect(composeFile, File('docker-compose.yaml').readAsStringSync());
  });
}
