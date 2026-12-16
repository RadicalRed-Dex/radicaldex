import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/router/router.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/asset_licenses.dart';
import 'package:radicaldex/services/crash_reports.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/widgets/load_failure.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:radicaldex/services/settings.dart';

/// Starts the app: initializes the binding, installs the error widget and runs
/// [StartupApp]. Crash reporting starts once the local storage is open; errors
/// raised before are kept and sent then.
void main() {
  StartupTrace.mark('main');
  final binding = StartupTrace.measure(
    'flutter.binding',
    SentryWidgetsFlutterBinding.ensureInitialized,
  );
  CrashReports.captureEarlyErrors();
  AssetLicenses.register();
  StartupTrace.watchFrames(binding);
  FrameProbe.register();
  // Debug and profile builds keep Flutter's error screen, with its message.
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => const Center(
      child: Text(
        'This view could not be displayed.',
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        style: TextStyle(color: Colors.white70, fontSize: 14),
      ),
    );
  }
  StartupTrace.measure(
    'flutter.run_app',
    () => runApp(
      SentryWidget(
        child: StartupApp(
          initialize: () async {
            await CatalogStore().open(
              useStartupPage: const [
                '/',
                '/pokemons',
              ].contains(binding.platformDispatcher.defaultRouteName),
            );
            _scheduleCatalogCheck();
          },
        ),
      ),
    ),
  );
  binding.addPostFrameCallback((_) {
    StartupTrace.mark('flutter.initial_frame_submitted');
  });
}

Timer? _catalogCheck;

/// Looks for a newer published catalog once per launch, a few seconds after
/// the local storage opens so that the first screen is not slowed down.
void _scheduleCatalogCheck() {
  _catalogCheck ??= Timer(const Duration(seconds: 5), () {
    Api().checkForUpdate().ignore();
  });
}

/// Starts crash reporting once the settings can be read, so that the user's
/// choice is respected. Errors captured before that are sent afterwards.
Future<void> _startCrashReports() => StartupTrace.measureAsync(
  'sentry.setup',
  () => CrashReports.start(enabled: Settings.crashReportsEnabled),
);

/// Root widget shown while the local Hive storage opens.
///
/// Displays a progress indicator, then [MainApp] once [initialize] completes,
/// or a retry screen if opening the storage fails or takes more than 20
/// seconds.
class StartupApp extends StatefulWidget {
  /// Creates the startup widget that runs [initialize] after the first frame.
  const StartupApp({required this.initialize, super.key});

  /// Opens the local storage. Called again when the user taps Retry.
  final Future<void> Function() initialize;

  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  late Future<void> _startup;
  Future<void>? _openingStorage;

  @override
  void initState() {
    super.initState();
    _startup = WidgetsBinding.instance.endOfFrame.then((_) => _openStorage());
  }

  Future<void> _openStorage() async {
    // A timed-out attempt can still complete. Retry waits on that same attempt
    // so two operations never open or recover the same files concurrently.
    final opening = _openingStorage ??= Future<void>.sync(widget.initialize)
        .whenComplete(() {
          _openingStorage = null;
          unawaited(_startCrashReports());
        });
    try {
      await StartupTrace.measureAsync(
        'storage.total',
        () => opening.timeout(const Duration(seconds: 20)),
      );
    } catch (error, stack) {
      debugPrint('Unable to open local storage: $error');
      CrashReports.capture(error, stack);
      // A stalled storage may never complete. Reports start only if the
      // settings could be read and the user turned them on.
      unawaited(_startCrashReports());
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _startup,
      builder: (context, snapshot) {
        final done = snapshot.connectionState == ConnectionState.done;
        if (done && !snapshot.hasError) {
          StartupTrace.mark('storage.ready');
          return const MainApp();
        }

        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Radical Dex',
          theme: CustomThemeData.data,
          home: Scaffold(
            body: SafeArea(
              child: done
                  ? LoadFailure(
                      message: 'Could not open local data.',
                      onRetry: () => setState(() {
                        _startup = _openStorage();
                      }),
                    )
                  : const Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: 'Opening local data',
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// The main application: builds the routed [MaterialApp] around the router
/// of [AppRouter].
class MainApp extends StatefulWidget {
  /// Creates the main application widget.
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final _router = AppRouter().router;

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      builder: FrameProbe.enabled
          ? (context, child) => Listener(
              onPointerDown: (_) => FrameProbe.mark('input', 'down'),
              onPointerUp: (_) => FrameProbe.mark('input', 'up'),
              child: NotificationListener<ScrollNotification>(
                onNotification: FrameProbe.trackScroll,
                child: child!,
              ),
            )
          : null,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
      title: 'Radical Dex',
      theme: CustomThemeData.data,
    );
  }
}
