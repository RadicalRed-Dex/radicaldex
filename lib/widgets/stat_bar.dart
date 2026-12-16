import 'package:material_ui/material_ui.dart';

/// A stat of the Pokémon info page: its [title], then a bar as long as
/// [value] relative to [max].
class PokemonStatBar extends StatelessWidget {
  /// Creates the bar of [title] in the species colors.
  const PokemonStatBar({
    required this.title,
    required this.value,
    required this.max,
    required this.accent,
    required this.dark,
    required this.darker,
    super.key,
  });

  /// The stat name.
  final String title;

  /// The stat value, and the largest value of the shown stats.
  final int value, max;

  /// The bar color, the title background and the text color.
  final Color accent, dark, darker;

  @override
  Widget build(BuildContext context) {
    // Short bars keep room for their value.
    final short = value < max * 0.2;
    return Row(
      children: [
        Container(
          height: 32,
          width: 100,
          decoration: BoxDecoration(
            color: dark,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(6),
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: TextStyle(color: darker),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        Expanded(
          flex: short ? 2 : value,
          child: Container(
            constraints: const BoxConstraints(minWidth: 50),
            height: 32,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(8),
              ),
              color: accent,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '$value',
                  style: TextStyle(fontWeight: FontWeight.w700, color: darker),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          flex: short ? 11 : max - value,
          child: const SizedBox(height: 32),
        ),
      ],
    );
  }
}
