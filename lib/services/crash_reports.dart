import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Crash and error reporting through Sentry, without personal data.
///
/// Reporting is off unless the build sets the DSN with
/// `--dart-define=SENTRY_DSN=<dsn>` and the user turned it on in the
/// settings (it is off by default). Errors captured before Sentry starts are kept, up to
/// [maxPendingErrors], and sent once it starts.
class CrashReports {
  CrashReports._();

  /// Sentry DSN, injected at build time. Empty when reporting is not built in.
  static const dsn = String.fromEnvironment('SENTRY_DSN');

  /// Maximum number of errors kept while Sentry is not started.
  static const maxPendingErrors = 10;

  static bool _started = false;

  /// The latest choice of [start] or [stop], which wins when they overlap.
  static bool _wanted = false;

  /// Whether the user turned reports off: errors are then no longer kept.
  static bool _declined = false;
  static Future<void>? _starting;
  static final _pending = <(Object, StackTrace?)>[];

  /// Starts Sentry when [enabled] and a [dsn] is set, then sends the errors
  /// captured so far. Does nothing when it is already started.
  ///
  /// When [enabled] is false, pending errors are dropped.
  static Future<void> start({required bool enabled}) {
    _wanted = enabled;
    _declined = !enabled;
    if (!enabled || dsn.isEmpty) {
      _pending.clear();
      return Future.value();
    }
    if (_started) return Future.value();
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  static Future<void> _start() async {
    try {
      await SentryFlutter.init((options) {
        options.dsn = dsn;
        // No IP address, user or request headers in the reports.
        options.sendDefaultPii = false;
        options.environment = kReleaseMode ? 'production' : 'development';
      });
      _started = true;
      for (final (error, stack) in _pending) {
        Sentry.captureException(error, stackTrace: stack).ignore();
      }
    } catch (error, stack) {
      debugPrint('Unable to initialize Sentry: $error');
      debugPrintStack(stackTrace: stack);
    } finally {
      _pending.clear();
    }
  }

  /// Stops Sentry, for example when the user disables crash reports.
  ///
  /// When Sentry is still starting, waits for it to start, then stops it.
  static Future<void> stop() async {
    _wanted = false;
    _declined = true;
    _pending.clear();
    await _starting;
    if (!_started || _wanted) return;
    _started = false;
    await Sentry.close();
  }

  /// Reports [error], or keeps it until [start] when Sentry is not started.
  static void capture(Object error, [StackTrace? stack]) {
    if (_started) {
      Sentry.captureException(error, stackTrace: stack).ignore();
    } else if (dsn.isNotEmpty &&
        !_declined &&
        _pending.length < maxPendingErrors) {
      _pending.add((error, stack));
    }
  }

  /// Keeps the Flutter and platform errors raised before Sentry starts, so
  /// that [start] sends them. Once Sentry runs, its own handlers report them.
  static void captureEarlyErrors() {
    if (dsn.isEmpty) return;
    final flutterHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!_started) capture(details.exception, details.stack);
      flutterHandler?.call(details);
    };
    final platformHandler = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      if (!_started) capture(error, stack);
      return platformHandler?.call(error, stack) ?? false;
    };
  }
}
