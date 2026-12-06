import 'global_args.dart';

Future<void> entrypoint(List<String> args) => ParsedArgs.withArgs(args).run();
