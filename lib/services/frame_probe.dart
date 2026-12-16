import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Opt-in measurements controlled through the profile VM service.
class FrameProbe {
  /// Whether frame recording is compiled in: profile builds with
  /// `--dart-define=RADICALDEX_FRAME_TRACE=true` only.
  static const enabled =
      kProfileMode && bool.fromEnvironment('RADICALDEX_FRAME_TRACE');

  /// Name of the VM service extension that controls recordings.
  static const extension = 'ext.radicaldex.frames';

  static bool _ready = false;
  static FrameRecording? _recording;

  /// Registers the VM service extension with the `status`, `start` and `stop`
  /// commands.
  static void register() {
    if (!enabled) return;
    developer.registerExtension(extension, (_, args) async {
      switch (args['command']) {
        case 'status':
          return _response({'ready': _ready, 'recording': _recording != null});
        case 'start':
          final label = args['label']?.trim();
          if (!_ready) return _error('The startup catalog is still loading.');
          if (_recording != null) {
            return _error('A recording is already active.');
          }
          if (label == null || label.isEmpty) {
            return _error('A scenario name is required.');
          }
          final recording = FrameRecording(label);
          _recording = recording;
          WidgetsBinding.instance.addTimingsCallback(recording.recordFrames);
          mark('scenario.start', label);
          return _response({'started': true});
        case 'stop':
          final recording = _recording;
          if (recording == null || recording.endUs != null) {
            return _error('No active recording to stop.');
          }
          mark('scenario.stop', recording.label);
          recording.endUs = _now();
          // The engine delivers timing batches asynchronously in profile mode.
          await Future<void>.delayed(const Duration(milliseconds: 500));
          WidgetsBinding.instance.removeTimingsCallback(recording.recordFrames);
          _recording = null;
          return _response(recording.report());
        default:
          return _error('Expected status, start or stop.');
      }
    });
    AppLifecycleListener(
      onStateChange: (state) => mark('lifecycle', state.name),
    );
  }

  /// Allows recordings once the startup catalog is loaded.
  static void startupFinished() {
    if (enabled) _ready = true;
  }

  static developer.ServiceExtensionResponse _response(
    Map<String, Object> data,
  ) => developer.ServiceExtensionResponse.result(jsonEncode(data));

  static developer.ServiceExtensionResponse _error(String message) =>
      developer.ServiceExtensionResponse.error(
        developer.ServiceExtensionResponse.extensionError,
        message,
      );

  /// Records an event of [kind] with [label] in the active recording and the
  /// timeline.
  static void mark(String kind, String label) {
    if (!enabled) return;
    final recording = _recording;
    if (recording == null || recording.endUs != null) return;
    recording.events.add([_now() - recording.startUs, kind, label]);
    developer.Timeline.instantSync(
      'Radical Dex $kind',
      arguments: {'label': label},
    );
  }

  /// Records the start and end of scrolls in the active recording. Always
  /// returns `false` so the notification keeps bubbling.
  static bool trackScroll(ScrollNotification notification) {
    final recording = _recording;
    final context = notification.context;
    if (recording == null || recording.endUs != null || context == null) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      recording.activeScrolls.putIfAbsent(
        context,
        () => (
          timeUs: _now() - recording.startUs,
          axis: notification.metrics.axis.name,
        ),
      );
    } else if (notification is ScrollEndNotification) {
      final started = recording.activeScrolls.remove(context);
      if (started != null) {
        recording.scrolls.add([
          started.timeUs,
          _now() - recording.startUs,
          started.axis,
          true,
        ]);
      }
    }
    return false;
  }
}

int _now() => DateTime.now().microsecondsSinceEpoch;

/// A frame timing recording started from the VM service.
@visibleForTesting
class FrameRecording {
  /// Creates a recording named [label], starting now.
  FrameRecording(this.label);

  /// Maximum number of frames kept. Later frames set [truncated].
  static const maxFrames = 45000;

  /// Scenario name of the recording.
  final String label;

  /// Start time, in microseconds since epoch.
  final int startUs = _now();

  /// End time, in microseconds since epoch, once stopped.
  int? endUs;

  /// Whether frames were dropped after [maxFrames].
  bool truncated = false;

  /// Recorded frame timings, one list of numbers per frame.
  final frames = <List<int>>[];

  /// Recorded events: time, kind and label.
  final events = <List<Object>>[];

  /// Completed scrolls: start, end, axis and whether it ended.
  final scrolls = <List<Object>>[];

  /// Scrolls in progress, keyed by their scrollable context.
  final activeScrolls = <BuildContext, ({int timeUs, String axis})>{};

  /// Display refresh rates seen during the recording.
  final displayHz = <double>{};

  /// Adds [timings] to the recording.
  void recordFrames(List<FrameTiming> timings) {
    final rate = WidgetsBinding
        .instance
        .platformDispatcher
        .implicitView
        ?.display
        .refreshRate;
    final end = endUs;
    for (final timing in timings) {
      final span = timing.totalSpan.inMicroseconds;
      final wallVsync =
          timing.timestampInMicroseconds(FramePhase.rasterFinishWallTime) -
          span;
      if (wallVsync < startUs || (end != null && wallVsync >= end)) continue;
      if (frames.length == maxFrames) {
        truncated = true;
        return;
      }
      if (rate != null && rate.isFinite && rate > 0) displayHz.add(rate);
      frames.add([
        timing.frameNumber,
        wallVsync - startUs,
        timing.timestampInMicroseconds(FramePhase.vsyncStart),
        timing.buildDuration.inMicroseconds,
        timing.rasterDuration.inMicroseconds,
        timing.vsyncOverhead.inMicroseconds,
        span,
      ]);
    }
  }

  /// Returns the recording as a JSON-encodable map.
  Map<String, Object> report() {
    final duration = endUs! - startUs;
    return {
      'label': label,
      'start_epoch_us': startUs,
      'duration_us': duration,
      'truncated': truncated,
      'display_hz': displayHz.toList()..sort(),
      'frames': frames,
      'events': events,
      'scrolls': [
        ...scrolls,
        for (final started in activeScrolls.values)
          [started.timeUs, duration, started.axis, false],
      ],
    };
  }
}

/// Records route pushes, pops and replacements as frame probe events.
class FrameProbeNavigatorObserver extends NavigatorObserver {
  void _route(String action, Route<dynamic> route) => FrameProbe.mark(
    action,
    route.settings.name ?? route.runtimeType.toString(),
  );

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _route('route.push', route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _route('route.pop', route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) _route('route.replace', newRoute);
  }
}
