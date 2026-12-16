import 'package:material_ui/material_ui.dart';

/// Whether pages are wrapped in [PredictiveBackSnapshot]: on Android, where
/// the back gesture previews the page below.
bool usesPredictiveBackSnapshot(BuildContext context) =>
    Theme.of(context).platform == TargetPlatform.android;

/// Reuses a snapshot of the outgoing Pokémon page during its back gesture.
class PredictiveBackSnapshot extends StatefulWidget {
  /// Creates the snapshot wrapper of [child].
  const PredictiveBackSnapshot({required this.child, super.key});

  /// The page shown.
  final Widget child;

  @override
  State<PredictiveBackSnapshot> createState() => _PredictiveBackSnapshotState();
}

class _PredictiveBackSnapshotState extends State<PredictiveBackSnapshot> {
  final _controller = SnapshotController();
  ModalRoute<dynamic>? _route;
  NavigatorState? _navigator;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final navigator = route?.navigator;
    if (route == _route && navigator == _navigator) return;

    _navigator?.userGestureInProgressNotifier.removeListener(_updateSnapshot);
    _controller.allowSnapshotting = false;
    _route = route;
    _navigator = navigator;
    navigator?.userGestureInProgressNotifier.addListener(_updateSnapshot);
  }

  void _updateSnapshot() {
    // Only the route that is current at the start owns the snapshot.
    _controller.allowSnapshotting =
        _navigator!.userGestureInProgress && _route!.isCurrent;
  }

  @override
  void dispose() {
    _navigator?.userGestureInProgressNotifier.removeListener(_updateSnapshot);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SnapshotWidget(
    controller: _controller,
    mode: SnapshotMode.permissive,
    autoresize: true,
    child: widget.child,
  );
}
