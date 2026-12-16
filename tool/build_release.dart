// Builds a release of the app with obfuscated Dart code.
//
// Run from the app folder:
//
//   dart run tool/build_release.dart <appbundle|apk|ipa> [flutter build options]
//
// The class and function names of the Dart code are replaced in the build,
// which makes the app harder to read once decompiled. The symbols needed to
// read its stack traces are written to `build/symbols/<version>/`: keep this
// folder for each published version, and decode a stack trace with
//
//   flutter symbolize -i <stack-trace-file> -d build/symbols/<version>/<file>.symbols
//
// The crash reports sent to Sentry are obfuscated too, until these symbols
// are uploaded to Sentry.
import 'dart:io';

Future<void> main(List<String> args) async {
  const targets = {'appbundle', 'apk', 'ipa'};
  if (args.isEmpty || !targets.contains(args.first)) {
    stderr.writeln(
      'Usage: dart run tool/build_release.dart <appbundle|apk|ipa> '
      '[flutter build options]',
    );
    exitCode = 64;
    return;
  }
  final version = _version(File('pubspec.yaml').readAsLinesSync());
  final symbols = 'build/symbols/$version';
  final process = await Process.start(
    'flutter',
    [
      'build',
      args.first,
      '--release',
      '--obfuscate',
      '--split-debug-info=$symbols',
      ...args.skip(1),
    ],
    mode: ProcessStartMode.inheritStdio,
    runInShell: Platform.isWindows,
  );
  exitCode = await process.exitCode;
  if (exitCode == 0) stdout.writeln('Symbols of $version: $symbols');
}

/// The `version` of pubspec.yaml, such as `1.1.4`.
String _version(List<String> pubspec) {
  for (final line in pubspec) {
    if (line.startsWith('version:')) {
      return line.substring('version:'.length).trim();
    }
  }
  throw const FormatException('pubspec.yaml has no version.');
}
