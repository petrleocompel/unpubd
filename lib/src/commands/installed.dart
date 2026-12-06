import 'dart:io';

import 'package:dcli/dcli.dart';

import '../compose.dart';
import '../unpubd_settings.dart';
import '../util/log.dart';

export '../compose.dart' show compose;

/// Loads the settings, and exits when unpubd is not installed.
UnpubdSettings requireInstalled() {
  if (!exists(UnpubdSettings.pathToSettings)) {
    logerr(red("You must run 'unpubd install' first."));
    exit(1);
  }
  return UnpubdSettings.load();
}

/// Exits when Docker or its Compose plugin is missing.
void requireDocker() {
  if (which('docker').notfound) {
    printerr(red('Please install Docker: https://docs.docker.com/get-docker/'));
    exit(1);
  }
  if (!hasCompose) {
    printerr(red('Please install the Docker Compose plugin (docker compose): '
        'https://docs.docker.com/compose/install/'));
    exit(1);
  }
}

/// Ends the program with the exit code of a failed `docker compose`.
void exitOnFailure(int code) {
  if (code != 0) exit(code);
}
