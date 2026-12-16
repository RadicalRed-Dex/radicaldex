import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// Called with the new size of a [MeasureSize] child.
typedef OnWidgetSizeChange = void Function(Size size);

/// Render object of [MeasureSize]: reports size changes of its child after
/// layout.
class MeasureSizeRenderObject extends RenderProxyBox {
  /// The last size reported.
  Size? oldSize;

  /// Called after a frame when the child size changes.
  OnWidgetSizeChange onChange;

  /// Creates the render object.
  MeasureSizeRenderObject(this.onChange);

  @override
  void performLayout() {
    super.performLayout();

    Size newSize = child!.size;
    if (oldSize == newSize) return;

    oldSize = newSize;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onChange(newSize);
    });
  }
}

/// Reports the size of its [child] each time it changes, after the frame.
class MeasureSize extends SingleChildRenderObjectWidget {
  /// Called with the new size of the child.
  final OnWidgetSizeChange onChange;

  /// Creates a size reporter around [child].
  const MeasureSize({
    super.key,
    required this.onChange,
    required Widget super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return MeasureSizeRenderObject(onChange);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant MeasureSizeRenderObject renderObject,
  ) {
    renderObject.onChange = onChange;
  }
}
