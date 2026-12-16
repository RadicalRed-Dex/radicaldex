import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Records the offset it is painted at.
class _Recorder extends LeafRenderObjectWidget {
  const _Recorder(this.offsets);

  final List<Offset> offsets;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRecorder(offsets);
}

class _RenderRecorder extends RenderBox {
  _RenderRecorder(this.offsets);

  final List<Offset> offsets;

  @override
  void performLayout() => size = constraints.constrain(const Size(64, 64));

  @override
  void paint(PaintingContext context, Offset offset) => offsets.add(offset);
}

bool _onWholePixel(double logical, double ratio) {
  final physical = logical * ratio;
  return (physical - physical.roundToDouble()).abs() < 1e-6;
}

void main() {
  test('pixelSnapDelta moves a point onto a whole screen pixel', () {
    const ratio = 2.625;
    for (final origin in const [
      Offset(10.2, 5),
      Offset(0.1, 0.38),
      Offset(123.456, 789.01),
    ]) {
      final delta = pixelSnapDelta(origin, ratio);
      expect(delta.dx.abs() * ratio, lessThanOrEqualTo(0.5));
      expect(delta.dy.abs() * ratio, lessThanOrEqualTo(0.5));
      final snapped = origin + delta;
      expect(_onWholePixel(snapped.dx, ratio), isTrue);
      expect(_onWholePixel(snapped.dy, ratio), isTrue);
    }
  });

  testWidgets('a sprite stays on whole screen pixels during a slow scroll', (
    tester,
  ) async {
    const ratio = 2.625;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.resetDevicePixelRatio);
    final offsets = <Offset>[];
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(devicePixelRatio: ratio),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            controller: controller,
            children: [
              for (var i = 0; i < 20; i++)
                SizedBox(
                  height: 80.3,
                  child: Center(child: PixelSnap(child: _Recorder(offsets))),
                ),
            ],
          ),
        ),
      ),
    );

    final snap = tester.renderObject<RenderPixelSnap>(
      find.byType(PixelSnap).first,
    );
    for (final scroll in const [null, 0.1, 0.17, 0.33, 1.05]) {
      if (scroll != null) {
        offsets.clear();
        controller.jumpTo(scroll);
        await tester.pump();
      }
      // The first sprite was repainted for this scroll position.
      expect(offsets, isNotEmpty, reason: 'scroll $scroll');
      final layerOrigin = MatrixUtils.transformPoint(
        snap.getTransformTo(null),
        Offset.zero,
      );
      final painted = layerOrigin + offsets.first;
      expect(_onWholePixel(painted.dx, ratio), isTrue, reason: '$painted');
      expect(_onWholePixel(painted.dy, ratio), isTrue, reason: '$painted');
    }
  });

  testWidgets('a sprite keeps its place in its snapped tile during a scroll', (
    tester,
  ) async {
    const ratio = 2.625;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.resetDevicePixelRatio);
    final tileOffsets = <Offset>[];
    final spriteOffsets = <Offset>[];
    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(devicePixelRatio: ratio),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            controller: controller,
            children: [
              for (var i = 0; i < 20; i++)
                SizedBox(
                  height: 80.3,
                  child: PixelSnap(
                    child: Stack(
                      children: [
                        _Recorder(tileOffsets),
                        Positioned(
                          left: 9.1,
                          top: 7.3,
                          child: PixelSnap(child: _Recorder(spriteOffsets)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final snaps = tester
        .renderObjectList<RenderPixelSnap>(find.byType(PixelSnap))
        .toList();
    final tile = snaps[0];
    final sprite = snaps[1];
    Offset? gap;
    for (final scroll in const [null, 0.1, 0.17, 0.2, 0.33, 0.5, 1.05]) {
      if (scroll != null) {
        tileOffsets.clear();
        spriteOffsets.clear();
        controller.jumpTo(scroll);
        await tester.pump();
      }
      Offset painted(RenderPixelSnap snap, Offset offset) =>
          MatrixUtils.transformPoint(snap.getTransformTo(null), Offset.zero) +
          offset;
      final tileAt = painted(tile, tileOffsets.first);
      // The tile's move shifts the sprite's layer too, and it is not in
      // getTransformTo.
      final spriteAt = painted(sprite, spriteOffsets.first) + tileOffsets.first;
      expect(_onWholePixel(spriteAt.dy, ratio), isTrue, reason: '$spriteAt');
      expect(_onWholePixel(tileAt.dy, ratio), isTrue, reason: '$tileAt');
      final now = (spriteAt - tileAt) * ratio;
      gap ??= now;
      expect((now - gap).distance, lessThan(1e-6), reason: 'scroll $scroll');
    }
  });
}
