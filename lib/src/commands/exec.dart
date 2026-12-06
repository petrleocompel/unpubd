import 'package:args/args.dart';
import 'package:args/command_runner.dart';

import 'installed.dart';

/// Runs a command of unpub in the running container, such as
/// `unpubd admin create-token --email you@example.com --name laptop`.
class ExecCommand extends Command<void> {
  ///
  ExecCommand(this.name, this.description);

  @override
  final String name;

  @override
  final String description;

  /// Every argument belongs to unpub.
  @override
  final ArgParser argParser = ArgParser.allowAnything();

  @override
  Future<void> run() async {
    requireInstalled();
    exitOnFailure(await compose(
        ['exec', 'unpub', '/app/unpub', name, ...argResults!.rest]));
  }
}
