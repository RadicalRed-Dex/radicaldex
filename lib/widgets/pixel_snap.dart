import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Paints [child] on whole screen pixels.
///
/// Sprites are drawn without smoothing ([FilterQuality.none]). When a sprite
/// sits at a fraction of a screen pixel, as it does during a slow scroll, the
/// rounding of each sprite pixel to screen pixels changes from frame to frame
/// and the sprite flickers. This widget moves its child by less than one
/// screen pixel so that its top-left corner always falls on a whole screen
/// pixel. It repaints when an enclosing [Scrollable] scrolls.
class PixelSnap extends SingleChildRenderObjectWidget {
  /// Creates a widget that paints [child] on whole screen pixels.
  const PixelSnap({super.key, super.child});

  @override
  RenderPixelSnap createRenderObject(BuildContext context) {
    return RenderPixelSnap(
      devicePixelRatio: MediaQuery.maybeDevicePixelRatioOf(context) ?? 1,
      scrollPositions: _scrollPositions(context),
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderPixelSnap renderObject) {
    renderObject
      ..devicePixelRatio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1
      ..scrollPositions = _scrollPositions(context);
  }

  /// The positions of every [Scrollable] that encloses [context].
  static List<ScrollPosition> _scrollPositions(BuildContext context) {
    final positions = <ScrollPosition>[];
    var scrollable = Scrollable.maybeOf(context);
    while (scrollable != null) {
      positions.add(scrollable.position);
      scrollable = Scrollable.maybeOf(scrollable.context);
    }
    return positions;
  }
}

/// The move, in logical pixels, that puts [origin], a point in logical
/// pixels, on a whole screen pixel.
Offset pixelSnapDelta(Offset origin, double devicePixelRatio) {
  double snap(double value) {
    final physical = value * devicePixelRatio;
    return (physical.roundToDouble() - physical) / devicePixelRatio;
  }

  return Offset(snap(origin.dx), snap(origin.dy));
}

/// Render object of [PixelSnap].
///
/// It is a repaint boundary, so that a scroll repaints only the sprite and not
/// the whole tile around it.
class RenderPixelSnap extends RenderProxyBox {
  /// Creates the render object of [PixelSnap].
  RenderPixelSnap({
    required this._devicePixelRatio,
    this._scrollPositions = const [],
  });

  /// Screen pixels per logical pixel.
  double get devicePixelRatio => _devicePixelRatio;
  double _devicePixelRatio;
  set devicePixelRatio(double value) {
    if (value == _devicePixelRatio) return;
    _devicePixelRatio = value;
    markNeedsPaint();
  }

  /// Positions of the enclosing scrollables; a change of one repaints.
  List<ScrollPosition> get scrollPositions => _scrollPositions;
  List<ScrollPosition> _scrollPositions;
  set scrollPositions(List<ScrollPosition> value) {
    if (listEquals(value, _scrollPositions)) return;
    if (attached) _unlisten();
    _scrollPositions = value;
    if (attached) _listen();
    markNeedsPaint();
  }

  void _listen() {
    for (final position in _scrollPositions) {
      position.addListener(markNeedsPaint);
    }
  }

  void _unlisten() {
    for (final position in _scrollPositions) {
      position.removeListener(markNeedsPaint);
    }
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
  }

  @override
  void detach() {
    _unlisten();
    super.detach();
  }

  /// Top-left corner, in global logical pixels, without any snap applied.
  Offset _rawOrigin() =>
      MatrixUtils.transformPoint(getTransformTo(null), Offset.zero);

  /// The move this render object applies to its child.
  ///
  /// Enclosing [RenderPixelSnap]s move this one too, but their moves are not
  /// in [getTransformTo]. They are worked out here from the outermost one in,
  /// so that a sprite in a snapped tile keeps the same place in the tile.
  /// Each one works this out by itself, whatever order they repaint in.
  Offset _snapDelta() {
    final snaps = <RenderPixelSnap>[this];
    for (var node = parent; node != null; node = node.parent) {
      if (node is RenderPixelSnap) snaps.add(node);
    }
    var moved = Offset.zero;
    var delta = Offset.zero;
    for (final snap in snaps.reversed) {
      delta = pixelSnapDelta(snap._rawOrigin() + moved, _devicePixelRatio);
      moved += delta;
    }
    return delta;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    context.paintChild(child, offset + _snapDelta());
  }
}
