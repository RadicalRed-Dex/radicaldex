import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Labels retain the actual ratio; only the painted widths have a minimum.
class GenderRatioBar extends StatelessWidget {
  /// Creates the bar of the female share [femalePercent].
  const GenderRatioBar({
    required this.femalePercent,
    required this.textColor,
    super.key,
  });

  /// Female share in percent, from 0 (male only) to 100 (female only), or
  /// `null` for a genderless species. Read from `species.gender` of data.json.
  final double? femalePercent;

  /// Color of the percentage labels.
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final female = femalePercent;
    if (female == null) {
      return Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.grey.shade400,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text('Unknown gender', style: TextStyle(color: textColor)),
        ),
      );
    }
    final male = 100.0 - female;
    String percent(double value) =>
        '${value == value.roundToDouble() ? value.toInt() : value}%';
    final style = DefaultTextStyle.of(context).style.copyWith(color: textColor);
    double minimum(String label) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width + 20 + 8 + 16;
    }

    Widget segment(bool isMale, double width) {
      final label = percent(isMale ? male : female);
      return SizedBox(
        width: width,
        child: Container(
          key: ValueKey(isMale ? 'gender-male-bar' : 'gender-female-bar'),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isMale ? const Color(0xff81d5fa) : const Color(0xfff48fb1),
            borderRadius: BorderRadius.horizontal(
              left: isMale || male == 0
                  ? const Radius.circular(8)
                  : Radius.zero,
              right: !isMale || female == 0
                  ? const Radius.circular(8)
                  : Radius.zero,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isMale) ...[
                Icon(Icons.male, size: 20, color: textColor),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, style: style),
                ),
              ),
              if (!isMale) ...[
                const SizedBox(width: 8),
                Icon(Icons.female, size: 20, color: textColor),
              ],
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (male == 0) return segment(false, width);
        if (female == 0) return segment(true, width);
        final minMale = minimum(percent(male));
        final minFemale = minimum(percent(female));
        final maleWidth = width < minMale + minFemale
            ? width / 2
            : (width * male / 100)
                  .clamp(minMale, math.max(minMale, width - minFemale))
                  .toDouble();
        return Row(
          children: [
            segment(true, maleWidth),
            segment(false, width - maleWidth),
          ],
        );
      },
    );
  }
}
