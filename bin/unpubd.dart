#! /usr/bin/env dcli

import 'package:dcli/dcli.dart';
import 'package:unpubd/src/entry_point.dart';
import 'package:unpubd/src/version/version.g.dart';

Future<void> main(List<String> arguments) async {
  print(green('unpubd version: $packageVersion'));
  await entrypoint(arguments);
}
