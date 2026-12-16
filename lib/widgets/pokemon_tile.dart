import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/widgets/species_color.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/save_progress.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';
import 'package:radicaldex/widgets/caught_species_state.dart';

/// List tile of a species: sprite, number, name, types and caught toggle.
class PokemonTile extends StatefulWidget {
  /// Creates the tile of [species].
  const PokemonTile({
    super.key,
    required this.species,
    required this.sprites,
    required this.types,
    this.spriteFadeDuration,
    this.measureStartupSprite = false,
    this.shownStat,
  });

  /// The species shown.
  final DexSpecies species;

  /// Sprites of every species, keyed by species ID.
  final Map<String, DexSprites> sprites;

  /// Every type, keyed by type ID.
  final Map<int, DexTypes> types;

  /// Duration of the sprite fade-in, if not the default.
  final Duration? spriteFadeDuration;

  /// Whether the first decoded sprite is recorded by [StartupTrace].
  final bool measureStartupSprite;

  /// The stat sort of the list, if any. Its value then takes the place of
  /// the Pokédex number, so that the sorted value is readable on the tile.
  final SortType? shownStat;

  @override
  State<PokemonTile> createState() => _PokemonTileState();
}

/// Font size of the sorted stat's label.
const double _statLabelSize = 11;

/// Font size of the sorted stat's value.
const double _statValueSize = 15;

/// Inner padding of the sorted stat's pill.
const EdgeInsets _statPadding = EdgeInsets.fromLTRB(7, 2, 7, 3);

/// Space between the sorted stat's pill and the name.
const double _statGap = 10;

/// Space under the sorted stat's pill when the name is on the next line.
const double _statBottomGap = 6;

class _PokemonTileState extends State<PokemonTile>
    with CaughtSpeciesState<PokemonTile> {
  @override
  int get speciesId => widget.species.id;

  late final DexSprites? spriteData;
  late final List<Color> types;
  late final CatalogStore store;

  late Color color;
  late Color lighterColor;
  late Color nameColor;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    spriteData = widget.sprites["${widget.species.id}"];
    types = widget.species.type.map((t) => widget.types[t]!.colors).toList();

    _setColors();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The star swaps the sprite: decode the other version now, so the swap
    // does not wait for it.
    final sprites = spriteData;
    if (sprites != null) {
      AnimatedImage.precacheSprite(
        context,
        isShiny ? sprites.image : sprites.shiny,
      );
    }
  }

  /// The card follows the colors of the sprite it shows.
  void _setColors() {
    final base = speciesColor(spriteData, types[0], shiny: isShiny);
    color = base.withLightness(0.6);
    lighterColor = base.withLightness(0.8);
    // Dark shade of the card color, like the name on the Pokémon page.
    // The card is darker than the page header, so the shade is darker too,
    // to keep the same contrast.
    nameColor = base.withLightness(0.12);
  }

  /// The sprite of a species caught here is always shown, before the
  /// box write is visible.
  SpriteVisibility get _visibility => isCaught
      ? SpriteVisibility.shown
      : CaughtPokemon().spriteVisibility(widget.species.id);

  @override
  void caughtStateChanged() => _setColors();

  /// Label and value of the sorted stat, on one line.
  TextSpan _statSpan(String label, int value) {
    return TextSpan(
      children: [
        TextSpan(
          text: label,
          style: TextStyle(
            fontSize: _statLabelSize,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: nameColor.withValues(alpha: 0.7),
          ),
        ),
        TextSpan(
          text: ' $value',
          style: TextStyle(
            fontSize: _statValueSize,
            fontWeight: FontWeight.w800,
            color: nameColor,
          ),
        ),
      ],
    );
  }

  /// Pill of the sorted stat, in place of the Pokédex number.
  Widget _statPill(String label, int value) {
    return Container(
      key: const ValueKey('pokemonTileStat'),
      padding: _statPadding,
      decoration: BoxDecoration(
        color: nameColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text.rich(_statSpan(label, value), maxLines: 1, softWrap: false),
    );
  }

  /// Width of the number column: the Pokédex number, or the pill of the
  /// sorted stat with room for three digits, so that the names of every tile
  /// line up whatever the value. Never more than the room left by the
  /// margins (16), the sprite (100), the padding (22) and the icons (86).
  double _numberWidth(BuildContext context, String? statLabel, double width) {
    const numberWidth = 56.0;
    if (statLabel == null) return numberWidth;
    final pill = TextPainter(
      text: TextSpan(
        style: DefaultTextStyle.of(context).style,
        children: [_statSpan(statLabel, 888)],
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final pillWidth = pill.width + _statPadding.horizontal + _statGap;
    pill.dispose();
    return math.min(
      math.max(numberWidth, pillWidth),
      math.max(numberWidth, width - 16 - 100 - 22 - 86),
    );
  }

  Widget _toggle(IconData icon, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Icon(icon, size: 24, color: Colors.black.withValues(alpha: 0.4)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final shownStat = widget.shownStat;
    final statValue = shownStat?.statOf(widget.species);
    final stat = statValue == null
        ? null
        : (label: shownStat!.statLabel!, value: statValue);
    final nameStyle = TextStyle(
      fontSize: 18,
      color: nameColor,
      fontWeight: FontWeight.w600,
    );

    return PixelSnap(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // On a narrow tile the name goes under the number, on its own row.
          final littleScreen = constraints.maxWidth < 400;
          final name = Text(widget.species.name, style: nameStyle);
          final top = littleScreen ? 10.0 : 2.0;
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => context.push('/pokemons/${widget.species.id}'),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: color,
              ),
              clipBehavior: Clip.hardEdge,
              // The content sets the height: a long name or a large system
              // text makes the tile taller. The sprite fills that height.
              child: Stack(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(14, top, 8 + 100, 8),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (littleScreen ? 104 : 80) - top - 8,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: _numberWidth(
                                  context,
                                  stat?.label,
                                  constraints.maxWidth,
                                ),
                                child: stat != null
                                    ? Padding(
                                        padding: EdgeInsets.only(
                                          right: _statGap,
                                          bottom: littleScreen
                                              ? _statBottomGap
                                              : 0,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: _statPill(
                                            stat.label,
                                            stat.value,
                                          ),
                                        ),
                                      )
                                    : Text(
                                        "#${widget.species.dexIDs}",
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w300,
                                          fontSize: 16,
                                        ),
                                      ),
                              ),
                              Expanded(
                                child: littleScreen ? const SizedBox() : name,
                              ),
                              const SizedBox(width: 8),
                              _toggle(
                                isShiny ? Icons.star : Icons.star_border,
                                toggleShiny,
                              ),
                              const SizedBox(width: 6),
                              _toggle(
                                isCaught
                                    ? Icons.check_circle
                                    : Icons.circle_outlined,
                                toggleCaught,
                              ),
                            ],
                          ),
                          if (littleScreen)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: name,
                            ),
                          Row(
                            spacing: 8,
                            children: [
                              for (final type in widget.species.type)
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Colors.black.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      widget.types[type]!.name.toUpperCase(),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    bottom: 0,
                    width: 100,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(64),
                        ),
                        color: lighterColor,
                      ),
                      child: Center(
                        child: spriteData != null
                            ? AnimatedImage(
                                fadeDuration:
                                    widget.spriteFadeDuration ??
                                    AnimatedImage.defaultFadeDuration,
                                measureStartupSprite:
                                    widget.measureStartupSprite,
                                size: 64,
                                spriteData: isShiny
                                    ? spriteData!.shiny
                                    : spriteData!.image,
                                color:
                                    _visibility == SpriteVisibility.silhouette
                                    ? color
                                    : null,
                              )
                            : const SizedBox(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
