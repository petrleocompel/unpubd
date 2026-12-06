import 'package:dcli/dcli.dart';
import '../global_args.dart';

void log(String message) {
  final text = Ansi.strip(message);
  _logout(green(text));
}

void loginfo(String message) {
  final text = Ansi.strip(message);
  _logout(blue(text));
}

void logwarn(String message) {
  final text = Ansi.strip(message);
  _logerr(orange(text));
}

void logerr(String message) {
  final text = Ansi.strip(message);
  _logerr(red(text));
}

void _logout(String message) {
  final args = ParsedArgs();

  var text = message;
  if (args.colour == false) {
    text = Ansi.strip(message);
  }

  if (args.useLogfile) {
    args.logfile.append(text);
  } else {
    print(text);
  }
}

void _logerr(String message) {
  final args = ParsedArgs();

  var text = message;
  if (args.colour == false) {
    text = Ansi.strip(message);
  }

  if (args.useLogfile) {
    args.logfile.append(text);
  } else {
    printerr(text);
  }
}

void overwriteLine(String message) {
  final args = ParsedArgs();
  if (!args.quiet) {
    if (args.useLogfile) {
      log(message);
    } else {
      Terminal().overwriteLine(message);
    }
  }
}
