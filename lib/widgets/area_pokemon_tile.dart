import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/widgets/species_color.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/save_progress.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Returns the badge color of an encounter [rate] in percent, from red (rare)
/// to green (common).
Color encounterRateColor(int rate) {
  if (rate > 50) return CustomThemeData.encounterGreen;
  if (rate > 15) return CustomThemeData.encounterLightGreen;
  if (rate > 5) {
    return Color.lerp(
          CustomThemeData.encounterOrange,
          CustomThemeData.encounterYellow,
          (rate - 5) / 10,
        ) ??
        CustomThemeData.encounterYellow;
  }
  return CustomThemeData.encounterRateRed;
}

/// Compact variant of the Pokedex tile: the same sprite and species colors,
/// with encounter information instead of the number, actions and type pills.
class AreaPokemonTile extends StatelessWidget {
  /// Creates the tile of [encounter].
  const AreaPokemonTile({
    required this.data,
    required this.encounter,
    this.availableWidth,
    this.reserveHeldItemSpace = false,
    this.heldItemTextOnly = false,
    this.nameHeight,
    this.footer,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// The encounter shown.
  final AreaEncounter encounter;

  /// Width available to the tile, used to size its badge.
  final double? availableWidth;

  /// Whether to keep room for a held item even when there is none, so that
  /// tiles line up.
  final bool reserveHeldItemSpace;

  /// Whether to show the held item as text only, without its sprite.
  final bool heldItemTextOnly;

  /// Fixed height of the name, so that tiles of a row line up.
  final double? nameHeight;

  /// Widget shown under the tile content, if any.
  final Widget? footer;

  Widget _name(String name) {
    final text = Text(
      name,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Colors.black.withValues(alpha: 0.65),
      ),
    );
    return nameHeight == null
        ? text
        : SizedBox(
            height: nameHeight,
            child: Align(alignment: Alignment.centerLeft, child: text),
          );
  }

  @override
  Widget build(BuildContext context) {
    final species = encounter.species;
    final sprite = data.sprites['${species.id}'];
    final typeColor = data.types[species.type.first]?.colors ?? Colors.grey;
    final hasLevel = encounter.minLevel != null && encounter.maxLevel != null;
    final level = !hasLevel
        ? null
        : encounter.minLevel == encounter.maxLevel
        ? 'Lv. ${encounter.minLevel}'
        : 'Lv. ${encounter.minLevel} - ${encounter.maxLevel}';
    final heldItem = encounter.heldItem;
    final badge = encounter.rate != null
        ? '${encounter.rate}%'
        : encounter.fixedLevel != null
        ? 'Lv. ${encounter.fixedLevel}'
        : null;
    final hasDetails = hasLevel || heldItem != null || reserveHeldItemSpace;
    final pillDecoration = BoxDecoration(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: BorderRadius.circular(8),
    );
    return ListenableBuilder(
      listenable: CaughtPokemon().watch(species.id),
      builder: (context, _) {
        final shiny =
            encounter.guaranteedShiny || CaughtPokemon().isShiny(species.id);
        final visibility = CaughtPokemon().spriteVisibility(species.id);
        final base = speciesColor(
          sprite,
          typeColor,
          shiny: shiny && sprite != null && sprite.shiny.isNotEmpty,
        );
        final color = base.withLightness(0.6);
        return AreaPokemonTileFrame(
          baseColor: base,
          availableWidth: availableWidth,
          minHeight: hasDetails ? 76 : 64,
          onTap: () => context.push('/pokemons/${species.id}'),
          image: sprite == null || sprite.image.isEmpty
              ? const SizedBox()
              : AnimatedImage(
                  size: hasDetails ? 64 : 56,
                  spriteData: shiny && sprite.shiny.isNotEmpty
                      ? sprite.shiny
                      : sprite.image,
                  color: visibility == SpriteVisibility.silhouette
                      ? color
                      : null,
                ),
          body: (badgeWidth) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: _name(species.name)),
                  if (badge != null) ...[
                    const SizedBox(width: 12),
                    Container(
                      key: ValueKey(
                        encounter.rate == null
                            ? 'encounter-fixed-level-pill'
                            : 'encounter-rate-pill',
                      ),
                      constraints: BoxConstraints(
                        minHeight: 28,
                        maxWidth: badgeWidth,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: pillDecoration,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: encounter.rate == null
                                ? areaMutedTextColor(context)
                                : encounterRateColor(encounter.rate!),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              if (level != null ||
                  heldItem != null ||
                  reserveHeldItemSpace) ...[
                const SizedBox(height: 10),
                Container(
                  key: const ValueKey('encounter-level-pill'),
                  alignment: Alignment.center,
                  constraints: const BoxConstraints(minHeight: 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: heldItem == null && level == null
                      ? null
                      : pillDecoration,
                  child: heldItem == null
                      ? Text(
                          level ?? ' ',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: areaMutedTextColor(context),
                            fontSize: 13,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!heldItemTextOnly &&
                                heldItem.sprite.isNotEmpty) ...[
                              AnimatedImage(
                                size: 24,
                                spriteData: heldItem.sprite,
                              ),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                heldItem.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: areaMutedTextColor(context),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
              if (footer != null) ...[const SizedBox(height: 8), footer!],
            ],
          ),
        );
      },
    );
  }
}

/// Shared encounter card surface for species, type and code tiles.
class AreaPokemonTileFrame extends StatelessWidget {
  /// Creates a tile frame.
  const AreaPokemonTileFrame({
    required this.baseColor,
    required this.body,
    this.availableWidth,
    this.image,
    this.onTap,
    this.minHeight = 64,
    super.key,
  });

  /// Color of the card, usually from the species type.
  final Color baseColor;

  /// Builds the content of the card, given the width of its badge.
  final Widget Function(double badgeWidth) body;

  /// Width available to the frame.
  final double? availableWidth;

  /// Image shown at the start of the card.
  final Widget? image;

  /// Called when the card is tapped.
  final VoidCallback? onTap;

  /// Minimum height of the card, in logical pixels.
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    const padding = EdgeInsets.symmetric(horizontal: 8, vertical: 4);
    Widget layout(double width) {
      final imageWidth = image == null
          ? 0.0
          : width < 360
          ? 76.0
          : 88.0;
      final badgeWidth = ((width - imageWidth - 34) * 0.36)
          .clamp(44.0, 96.0)
          .toDouble();
      return Stack(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 14, imageWidth + 14, 12),
            child: body(badgeWidth),
          ),
          if (image != null)
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: imageWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: baseColor.withLightness(0.8),
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(64),
                  ),
                ),
                alignment: Alignment.center,
                child: image,
              ),
            ),
        ],
      );
    }

    final width = availableWidth;
    final card = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: baseColor.withLightness(0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.hardEdge,
      child: width == null
          ? LayoutBuilder(
              builder: (_, constraints) => layout(constraints.maxWidth),
            )
          : layout(
              (width - padding.horizontal)
                  .clamp(0.0, double.infinity)
                  .toDouble(),
            ),
    );
    return PixelSnap(
      child: Padding(
        padding: padding,
        child: onTap == null
            ? card
            : Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: card,
                ),
              ),
      ),
    );
  }
}
