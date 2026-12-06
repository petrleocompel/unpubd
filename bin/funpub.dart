#! /usr/bin/env dcli

import 'dart:io';

import 'package:dcli/dcli.dart';
import 'package:unpubd/src/unpubd_settings.dart';

/// `flutter pub` against the registry `unpubd install` set up.
void main(List<String> arguments) {
  if (!exists(UnpubdSettings.pathToSettings)) {
    printerr(red("You must run 'unpubd install' first."));
    exit(1);
  }
  final settings = UnpubdSettings.load();

  env[UnpubdSettings.pubHostedUrlKey] = settings.localUrl;
  final result = startFromArgs(
    'flutter',
    ['pub', ...arguments],
    nothrow: true,
    terminal: true,
  );
  exit(result.exitCode ?? 1);
}
