import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_tile.dart';

/// One width for loot odds, another for prices; neither grows with its text.
class ItemValuePill extends StatelessWidget {
  /// Creates a pill with [text], or a drop probability when [probability] is
  /// set.
  const ItemValuePill({required this.text, this.probability, super.key});

  /// Text of the pill, such as a price.
  final String text;

  /// Drop probability, in percent.
  final int? probability;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: text,
    child: Container(
      width: probability == null ? 104 : 76,
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: probability == null
              ? areaMutedTextColor(context)
              : encounterRateColor(probability!),
        ),
      ),
    ),
  );
}
