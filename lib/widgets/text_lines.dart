import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Returns the number of lines [text] takes in a box [maxWidth] pixels wide,
/// laid out like a [Text] with [style] in [context].
///
/// Uses the inherited text style and the text scale of the device, so the
/// count follows the accessibility text size.
int textLineCount(
  BuildContext context,
  String text, {
  required TextStyle style,
  required double maxWidth,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: math.max(0, maxWidth));
  final lines = painter.computeLineMetrics().length;
  painter.dispose();
  return math.max(1, lines);
}
