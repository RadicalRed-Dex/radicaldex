import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A measured startup phase or milestone, with times in microseconds.
typedef StartupPhase = ({
  String name,
  String scope,
  int startUs,
  int durationUs,
  bool milestone,
});

/// The result of work done in a background isolate, with the phases it
/// measured.
typedef StartupWorkerResult<T> = ({T value, List<StartupPhase> phases});

/// Opt-in startup timing, enabled with
/// `--dart-define=RADICALDEX_STARTUP_TRACE=true`.
///
/// Phases are printed as `RDX_STARTUP` JSON lines once the first content is
/// shown. Every method does nothing when tracing is disabled.
class StartupTrace {
  /// Whether startup tracing is compiled in.
  static const enabled = bool.fromEnvironment('RADICALDEX_STARTUP_TRACE');
  static const _channel = MethodChannel('com.vadn.radicaldex/startup_trace');
  static final _clock = Stopwatch();
  static final _phases = <StartupPhase>[];
  static bool _published = false;
  static int? _contentFrame;
  static String? _page;
  static ({String page, int start, bool waited})? _switch;
  static bool _firstFrameReceived = false;

  /// Whether phases are still being collected, before the first content is
  /// published.
  static bool get isRecording => enabled && !_published;

  static int _now() {
    if (!_clock.isRunning) _clock.start();
    return _clock.elapsedMicroseconds;
  }

  /// Runs [work] and records its duration under [name].
  static T measure<T>(String name, T Function() work) {
    if (!isRecording) return work();
    final start = _now();
    try {
      return work();
    } finally {
      _span(name, start);
    }
  }

  /// Runs the asynchronous [work] and records its duration under [name].
  static Future<T> measureAsync<T>(String name, Future<T> Function() work) =>
      isRecording ? _measureAsync(name, work) : work();

  static Future<T> _measureAsync<T>(
    String name,
    Future<T> Function() work,
  ) async {
    final start = _now();
    try {
      return await work();
    } finally {
      _span(name, start);
    }
  }

  static Future<StartupWorkerResult<T>> worker<T>(
    String name,
    Future<T> Function() work,
  ) async {
    final value = await measureAsync(name, work);
    return (
      value: value,
      phases: enabled ? List.of(_phases) : const <StartupPhase>[],
    );
  }

  /// Adds the [phases] measured in a background isolate under [scope].
  static void addWorkerPhases(String scope, List<StartupPhase> phases) {
    if (!isRecording) return;
    for (final phase in phases) {
      _phases.add((
        name: phase.name,
        scope: scope,
        startUs: phase.startUs,
        durationUs: phase.durationUs,
        milestone: phase.milestone,
      ));
    }
  }

  /// Records the milestone [name] at the current time.
  static void mark(String name) {
    if (isRecording) _milestone(name);
  }

  /// Records the first frame and the first content frame timings of [binding].
  static void watchFrames(WidgetsBinding binding) {
    if (!enabled) return;
    void recordFrames(List<FrameTiming> timings) {
      if (!_firstFrameReceived && timings.isNotEmpty) {
        _firstFrameReceived = true;
        _frame('flutter.first_frame', timings.first);
      }
      for (final timing in timings) {
        if (timing.frameNumber != _contentFrame) continue;
        _frame('$_page.first_content_frame', timing);
        binding.removeTimingsCallback(recordFrames);
        break;
      }
    }

    binding.addTimingsCallback(recordFrames);
  }

  /// Marks the current frame as the first content of [page], then prints every
  /// phase after it is drawn.
  ///
  /// On Android, also reports to the benchmark receiver, which may ask to
  /// switch to another page through [onBenchmarkSwitch].
  static void firstContent(
    String page, {
    required ValueChanged<String> onBenchmarkSwitch,
  }) {
    if (!isRecording || _contentFrame != null) return;
    final binding = WidgetsBinding.instance;
    _page = page;
    _contentFrame = binding.platformDispatcher.frameData.frameNumber;
    binding.addPostFrameCallback((_) {
      final ready = _now();
      unawaited(
        _reportAndroid(ready, page).then((destination) {
          if (destination != null) onBenchmarkSwitch(destination);
        }),
      );
      _milestone('$page.first_content_submitted');
      _published = true;
      for (final phase in _phases) {
        _emit(phase);
      }
      _phases.clear();
    });
  }

  /// Starts measuring a switch to [page]. [waited] tells whether it had to wait
  /// for the catalog.
  static void beginPageSwitch(String page, {required bool waited}) {
    if (!enabled || !_published || _switch != null) return;
    _switch = (page: page, start: _now(), waited: waited);
  }

  /// Ends the switch to [page] started by [beginPageSwitch].
  static void endPageSwitch(String page) {
    final pending = _switch;
    if (pending == null || pending.page != page) return;
    _switch = null;
    _span('switch.$page', pending.start);
    if (pending.waited) _milestone('switch.$page.waited_for_catalog');
  }

  /// Records the milestone [name] after startup, when tracing is enabled.
  static void event(String name) {
    if (enabled) _milestone(name);
  }

  static Future<String?> _reportAndroid(int readyUs, String page) async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _channel.invokeMethod<String>('contentReady', {
        'dart_elapsed_us': readyUs,
        'page': page,
      });
    } on MissingPluginException {
      // An ordinary launch has no native measurement receiver.
    } on PlatformException catch (error) {
      debugPrintSynchronously(
        'Radical Dex startup marker failed: ${error.code}',
      );
    }
    return null;
  }

  static void _span(String name, int startUs) => _record((
    name: name,
    scope: 'dart',
    startUs: startUs,
    durationUs: _now() - startUs,
    milestone: false,
  ));

  static void _milestone(String name) => _record((
    name: name,
    scope: 'dart',
    startUs: _now(),
    durationUs: 0,
    milestone: true,
  ));

  static void _frame(String name, FrameTiming timing) {
    for (final (suffix, duration) in [
      ('build', timing.buildDuration),
      ('raster', timing.rasterDuration),
      ('total', timing.totalSpan),
    ]) {
      _record((
        name: '$name.$suffix',
        scope: 'frame',
        startUs: 0,
        durationUs: duration.inMicroseconds,
        milestone: false,
      ));
    }
  }

  static void _record(StartupPhase phase) {
    if (_published) {
      _emit(phase);
    } else {
      _phases.add(phase);
    }
  }

  static void _emit(StartupPhase phase) {
    debugPrintSynchronously(
      'RDX_STARTUP ${jsonEncode({'scope': phase.scope, 'name': phase.name, 'start_us': phase.startUs, 'duration_us': phase.durationUs, 'milestone': phase.milestone})}',
    );
  }
}
