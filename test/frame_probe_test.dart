import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/services/frame_probe.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('batched frames are assigned by vsync, within the capture window', () {
    final capture = FrameRecording('scroll');
    final start = capture.startUs;
    capture.endUs = start + 100000;

    FrameTiming timing(int number, int vsyncOffset, int wallOffset) =>
        FrameTiming(
          frameNumber: number,
          vsyncStart: vsyncOffset,
          buildStart: vsyncOffset + 1000,
          buildFinish: vsyncOffset + 6000,
          rasterStart: vsyncOffset + 7000,
          rasterFinish: vsyncOffset + 9000,
          rasterFinishWallTime: start + wallOffset + 9000,
        );

    // The before-start frame finishes during capture. The last valid frame
    // finishes after stop, in the engine's final batch.
    capture.recordFrames([
      timing(10, 40000, -4000),
      timing(11, 44000, 0),
      timing(12, 142000, 98000),
      timing(13, 144000, 100000),
    ]);
    expect(capture.report()['frames'], [
      [11, 0, 44000, 5000, 2000, 1000, 9000],
      [12, 98000, 142000, 5000, 2000, 1000, 9000],
    ]);
  });
}
