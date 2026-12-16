import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/theme.dart';

/// How one species evolves into the next one in an evolution chain: the
/// method [text] between two arrows.
class EvolutionMethodLabel extends StatelessWidget {
  /// Creates the label. With [vertical], the chain runs from left to right
  /// and the arrows point sideways.
  const EvolutionMethodLabel({
    required this.text,
    required this.reversible,
    required this.targetId,
    this.vertical = false,
    super.key,
  });

  /// The evolution method, such as `Level 16`.
  final String text;

  /// Whether the evolution can be undone, shown with a return arrow.
  final bool reversible;

  /// The species the evolution leads to.
  final int targetId;

  /// Whether the chain runs from left to right.
  final bool vertical;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(8),
    child: Column(
      children: [
        if (reversible)
          Icon(
            vertical ? Icons.arrow_back : Icons.arrow_upward,
            key: ValueKey(('evolution-return', targetId)),
            color: CustomThemeData.greyColor,
          )
        else if (!vertical)
          RotatedBox(
            quarterTurns: 1,
            child: Icon(Icons.remove, color: CustomThemeData.greyColor),
          ),
        Text(
          text,
          style: TextStyle(color: CustomThemeData.whiteColor),
          textAlign: TextAlign.center,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Icon(
            vertical ? Icons.arrow_forward : Icons.arrow_downward,
            color: CustomThemeData.greyColor,
          ),
        ),
      ],
    ),
  );
}
