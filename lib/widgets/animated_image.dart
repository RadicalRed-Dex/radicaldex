import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// A PNG sprite that fades in once decoded, drawn without smoothing.
class AnimatedImage extends StatefulWidget {
  /// Default duration of the fade-in.
  static const defaultFadeDuration = Duration(milliseconds: 400);

  /// PNG bytes of the sprite.
  final Uint8List spriteData;

  /// Color blended over the sprite, if any.
  final Color? color;

  /// Width and height of the sprite, in logical pixels.
  final double size;

  /// Scale passed to [MemoryImage].
  final double scale;

  /// Duration of the fade-in.
  final Duration fadeDuration;

  /// Whether the first decoded frame is recorded by [StartupTrace].
  final bool measureStartupSprite;

  /// Creates a sprite from [spriteData].
  const AnimatedImage({
    required this.spriteData,
    this.size = 64,
    this.scale = 1,
    this.color,
    this.fadeDuration = defaultFadeDuration,
    this.measureStartupSprite = false,
    super.key,
  });

  /// Frame builder for [Image] that fades the image in when its first frame is
  /// decoded.
  ///
  /// Images loaded synchronously are shown at once. [onEnd] is called when the
  /// fade ends.
  static Widget fadeOnDecode(
    BuildContext context,
    Widget child,
    int? frame,
    bool wasSynchronouslyLoaded, {
    Duration duration = defaultFadeDuration,
    VoidCallback? onEnd,
  }) {
    if (wasSynchronouslyLoaded) return child;
    return AnimatedOpacity(
      opacity: frame == null ? 0 : 1,
      duration: duration,
      onEnd: onEnd,
      child: child,
    );
  }

  /// Decodes [bytes] ahead of time, after the current frame, so that a later
  /// switch to this sprite, such as its shiny version, shows at once.
  ///
  /// [scale] must match the scale of the image that will show it.
  static void precacheSprite(
    BuildContext context,
    Uint8List bytes, {
    double scale = 1,
  }) {
    if (bytes.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      unawaited(precacheImage(MemoryImage(bytes, scale: scale), context));
    });
  }

  @override
  State<AnimatedImage> createState() => _AnimatedImageState();
}

class _AnimatedImageState extends State<AnimatedImage> {
  late bool _startupFadeReady = !widget.measureStartupSprite;
  bool _reportedFrame = false;

  @override
  void initState() {
    super.initState();
    if (_startupFadeReady) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _startupFadeReady = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PixelSnap(
      child: Image(
        image: MemoryImage(widget.spriteData, scale: widget.scale),
        height: widget.size,
        width: widget.size,
        gaplessPlayback: true,
        filterQuality: FilterQuality.none,
        color: widget.color,
        frameBuilder: (context, child, frame, synchronous) {
          final measure = widget.measureStartupSprite;
          if (measure && frame != null && !_reportedFrame) {
            _reportedFrame = true;
            StartupTrace.event('pokedex.first_sprite_decoded');
          }
          return AnimatedImage.fadeOnDecode(
            context,
            child,
            _startupFadeReady ? frame : null,
            synchronous && !measure,
            duration: widget.fadeDuration,
            onEnd: measure
                ? () => StartupTrace.event('pokedex.first_sprite_fade_end')
                : null,
          );
        },
      ),
    );
  }
}
