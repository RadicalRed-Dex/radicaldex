import 'package:material_ui/material_ui.dart';

/// A titled section of the Pokémon pages: a [title] above a rounded card
/// that holds [child].
class InfoSection extends StatelessWidget {
  /// Creates a section with its [title] in [titleColor] and a card filled
  /// with [background].
  const InfoSection({
    required this.title,
    required this.titleColor,
    required this.background,
    required this.child,
    super.key,
  });

  /// The section title.
  final String title;

  /// The color of the title.
  final Color titleColor;

  /// The fill color of the card.
  final Color background;

  /// The content of the card.
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: titleColor,
        ),
      ),
      Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: background,
        ),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ],
  );
}
