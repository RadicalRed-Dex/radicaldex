import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/widgets/area_location_icon.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Returns the main text color of area pages for the current theme.
Color areaTextColor(BuildContext context) =>
    Theme.of(context).appBarTheme.titleTextStyle?.color ??
    Theme.of(context).colorScheme.onSurface;

/// Returns the card color of area pages: the background with a light
/// text-colored tint.
Color areaCardColor(BuildContext context) => Color.alphaBlend(
  areaTextColor(context).withValues(alpha: 0.04),
  Theme.of(context).scaffoldBackgroundColor,
);

/// Returns the secondary text color of area pages for the current theme.
Color areaMutedTextColor(BuildContext context) =>
    Theme.of(context).scaffoldBackgroundColor.computeLuminance() < 0.5
    ? CustomThemeData.darkWhiteColor
    : CustomThemeData.greyColor;

/// List tile of an area or group of areas. Tapping it opens the area page.
class AreaTile extends StatelessWidget {
  /// Creates the tile of [entry].
  const AreaTile({required this.entry, super.key});

  /// The area list entry shown.
  final AreaListEntry entry;

  @override
  Widget build(BuildContext context) {
    final text = areaTextColor(context);
    final muted = areaMutedTextColor(context);
    final subAreas = entry.subAreaLabels;
    final metadata = [
      if (entry.pokemonCount > 0 ||
          (subAreas.isEmpty && entry.contentLabels.isEmpty))
        '${entry.pokemonCount} Pokémon',
      if (subAreas.isNotEmpty)
        [
          subAreas.take(3).join(' / '),
          if (subAreas.length > 3) '+${subAreas.length - 3}',
        ].join(' · ')
      else
        ...entry.contentLabels,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Material(
        color: CustomThemeData.blackColorShade1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: text.withValues(alpha: .12)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => context.push('/areas/${entry.index}'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              spacing: 10,
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: CustomThemeData.blackColorShade3,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: AreaLocationIcon(
                      name: entry.name,
                      size: 19,
                      color: muted,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        entry.name,
                        style: TextStyle(
                          color: text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        metadata.join(' · '),
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 17, color: muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
