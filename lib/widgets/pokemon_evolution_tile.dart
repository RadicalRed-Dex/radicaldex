import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/widgets/species_color.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/text_lines.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Card of a species in an evolution chain or a trade, with its sprite and
/// types.
class PokemonEvolutionTile extends StatefulWidget {
  /// Creates the card of [species].
  const PokemonEvolutionTile({
    super.key,
    required this.species,
    required this.sprites,
    required this.types,
    this.sizeDivider = 1,
    this.showHeldItem = false,
    this.heldItem,
    this.nameHeight,
    this.heldItemHeight,
  });

  /// The species shown.
  final DexSpecies species;

  /// Sprites of every species, keyed by species ID.
  final Map<String, DexSprites> sprites;

  /// Every type, keyed by type ID.
  final Map<int, DexTypes> types;

  /// Number of cards that share the row (1 to 3), used to size the card.
  final int sizeDivider;

  /// Whether to show [heldItem] under the name.
  ///
  /// Trade cards reuse the two-column evolution style with an item footer.
  final bool showHeldItem;

  /// Item shown under the name when [showHeldItem] is true.
  final DexItems? heldItem;

  /// Fixed height of the name, so that cards of a row line up.
  final double? nameHeight;

  /// Fixed height of the held item line.
  final double? heldItemHeight;

  /// Name style of trade cards.
  static const tradeNameStyle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: Colors.black87,
    fontFamilyFallback: ['RadicalDexSymbols'],
  );

  /// Held item style of trade cards.
  static const tradeItemStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: Colors.black87,
  );

  @override
  State<PokemonEvolutionTile> createState() => _PokemonEvolutionTileState();
}

class _PokemonEvolutionTileState extends State<PokemonEvolutionTile> {
  late final DexSprites? spriteData;
  late final List<Color> types;
  late final CatalogStore store;

  late Color color;
  late Color lighterColor;
  int maxLines = 0;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();

    spriteData = widget.sprites["${widget.species.id}"];
    types = widget.species.type.map((t) => widget.types[t]!.colors).toList();

    final base = speciesColor(spriteData, types[0]);
    color = base.withLightness(0.6);
    lighterColor = base.withLightness(0.8);
  }

  @override
  Widget build(BuildContext context) {
    double l = 16;
    if (!widget.showHeldItem) {
      final width = MediaQuery.sizeOf(context).width;
      maxLines = textLineCount(
        context,
        widget.species.name,
        style: TextStyle(fontSize: l),
        maxWidth: [
          width - 210,
          (width - 48) / 2 - 32,
          (width - 48) / 3 - 32,
        ][widget.sizeDivider - 1],
      );
    }

    return PixelSnap(
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => context.push('/pokemons/${widget.species.id}'),
        child: Container(
          constraints: widget.sizeDivider > 1
              ? null
              : BoxConstraints(maxHeight: (maxLines > 1 ? 96 : 72)),
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: color,
          ),
          clipBehavior: Clip.hardEdge,
          child: _buildContent(l),
        ),
      ),
    );
  }

  Widget _buildHeldItemFooter() => Padding(
    padding: const EdgeInsets.all(8),
    child: Container(
      key: const ValueKey('evolution-trade-item-slot'),
      height: widget.heldItemHeight ?? 28,
      padding: const EdgeInsets.all(2),
      alignment: Alignment.center,
      decoration: widget.heldItem == null
          ? null
          : BoxDecoration(
              border: Border.all(color: Colors.black.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
            ),
      child: widget.heldItem == null
          ? const SizedBox.expand()
          : Text(
              widget.heldItem!.name,
              textAlign: TextAlign.center,
              style: PokemonEvolutionTile.tradeItemStyle,
            ),
    ),
  );
  Widget _buildName(double size) {
    final text = Text(
      widget.species.name,
      style: widget.showHeldItem
          ? PokemonEvolutionTile.tradeNameStyle
          : TextStyle(fontSize: size),
      maxLines: widget.showHeldItem ? null : maxLines,
      overflow: TextOverflow.clip,
      textAlign: TextAlign.center,
    );
    return widget.showHeldItem
        ? SizedBox(
            height: widget.nameHeight,
            child: Center(child: text),
          )
        : text;
  }

  Widget _buildContent(double fontSize) {
    if (widget.sizeDivider > 1) {
      return Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 72,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(128),
                    ),

                    color: lighterColor,
                  ),
                  child: Center(
                    child: spriteData != null
                        ? AnimatedImage(
                            size: 56,
                            scale: 64 / 56,
                            spriteData: spriteData!.image,
                          )
                        : SizedBox(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    width: widget.showHeldItem ? null : 44,
                    child: Text(
                      "#${widget.species.dexIDs}",
                      textAlign: widget.showHeldItem ? TextAlign.center : null,
                      style: TextStyle(
                        fontWeight: FontWeight.w300,
                        fontSize: fontSize - 2,
                        color: widget.showHeldItem ? Colors.black87 : null,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: _buildName(fontSize),
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.showHeldItem)
                  _buildHeldItemFooter()
                else
                  ...widget.species.type.map((t) {
                    final index = widget.species.type.indexOf(t);
                    return Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              8,
                              index == 0 ? 8 : 0,
                              8,
                              8,
                            ),
                            child: Container(
                              padding: EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.black.withValues(alpha: 0.4),
                                ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                widget.types[t]!.name.toUpperCase(),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ],
      );
    } else {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 2, 8, 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Center(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text(
                              "#${widget.species.dexIDs}",
                              style: TextStyle(
                                fontWeight: FontWeight.w300,
                                fontSize: fontSize - 2,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                widget.species.name,
                                style: TextStyle(fontSize: fontSize),
                                maxLines: maxLines,
                                overflow: TextOverflow.clip,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  Row(
                    children: widget.species.type.map((t) {
                      final index = widget.species.type.indexOf(t);
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(left: index == 0 ? 0 : 8),
                          child: Container(
                            padding: EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.black.withValues(alpha: 0.4),
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              widget.types[t]!.name.toUpperCase(),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 14),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.horizontal(left: Radius.circular(64)),

              color: lighterColor,
            ),
            child: Center(
              child: spriteData != null
                  ? AnimatedImage(
                      size: 56,
                      scale: 64 / 56,
                      spriteData: spriteData!.image,
                    )
                  : SizedBox(),
            ),
          ),
        ],
      );
    }
  }
}
