import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/area_tile.dart';

/// Heading of an area page section, with an optional subtitle.
class AreaSectionHeading extends StatelessWidget {
  /// Creates a section heading.
  const AreaSectionHeading(this.title, {this.subtitle, this.onTap, super.key});

  /// The heading text.
  final String title;

  /// Text shown under the heading.
  final String? subtitle;

  /// Called when the heading is tapped.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: areaTextColor(context),
              fontSize: 18,
              fontWeight: FontWeight.w600,
              decoration: onTap == null ? null : TextDecoration.underline,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: areaMutedTextColor(context),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
