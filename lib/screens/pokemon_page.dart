import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/svg.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/species_color.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/screens/pokemon/pokemon_info_page.dart';
import 'package:radicaldex/screens/pokemon/pokemon_more_page.dart';
import 'package:radicaldex/screens/pokemon/pokemon_moves_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/text_lines.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/save_progress.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';
import 'package:radicaldex/widgets/caught_species_state.dart';

/// Detail page of a species, with its info, moves and more tabs.
class PokemonPage extends StatefulWidget {
  /// Creates the page of [speciesId].
  const PokemonPage({required this.speciesId, super.key});

  /// ID of the species shown.
  final int speciesId;

  @override
  State<PokemonPage> createState() => _PokemonPageState();
}

class _PokemonPageState extends State<PokemonPage>
    with CaughtSpeciesState<PokemonPage> {
  @override
  int get speciesId => widget.speciesId;

  late final DexSpecies species;
  late final DexSprites? spriteData;
  late final List<Color> types;
  late final CatalogStore store;

  late final DexData data;

  late Color color;
  late Color lightColor;
  late Color lighterColor;
  late Color darkColor;
  late Color darkerColor;
  int maxLines = 0;

  int currentPageIndex = 0;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    data = store.getDexData();
    species = data.species[widget.speciesId]!;

    spriteData = data.sprites["${widget.speciesId}"];
    types = species.type.map((t) => data.types[t]!.colors).toList();

    _setColors();
  }

  /// The page follows the colors of the sprite it shows.
  void _setColors() {
    final base = speciesColor(spriteData, types[0], shiny: isShiny);
    darkerColor = base.withLightness(0.25);
    darkColor = base.withLightness(0.5);
    color = base.withLightness(0.6);
    lightColor = base.withLightness(0.75);
    lighterColor = base.withLightness(0.9);
  }

  @override
  void caughtStateChanged() => _setColors();

  double? _precachedScale;

  /// Decodes both sprites once per [scale], so the star swaps them at once.
  void _precacheSprites(double scale) {
    final sprites = spriteData;
    if (sprites != null && _precachedScale != scale) {
      _precachedScale = scale;
      AnimatedImage.precacheSprite(context, sprites.image, scale: scale);
      AnimatedImage.precacheSprite(context, sprites.shiny, scale: scale);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: color,
      bottomNavigationBar: NavigationBar(
        backgroundColor: color,
        indicatorColor: lightColor,
        labelTextStyle: WidgetStateProperty.resolveWith<TextStyle?>(
          (states) => TextStyle(color: darkerColor),
        ),
        selectedIndex: currentPageIndex,
        onDestinationSelected: (int index) {
          setState(() {
            currentPageIndex = index;
          });
        },
        destinations: <Widget>[
          NavigationDestination(
            icon: Icon(Icons.info_outline, color: darkerColor),
            label: 'Info',
          ),
          NavigationDestination(
            icon: SvgPicture.asset(
              'assets/swords.svg',
              width: 24,
              colorFilter: ColorFilter.mode(darkerColor, BlendMode.srcATop),
            ),
            label: 'Moves',
          ),
          NavigationDestination(
            icon: Icon(Icons.egg, color: darkerColor),
            label: 'More',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeadTile(),
            // Scrollable content below the header.
            Expanded(
              child: [
                PokemonInfoPage(
                  data: data,
                  species: species,
                  colors: [
                    darkerColor,
                    darkColor,
                    color,
                    lightColor,
                    lighterColor,
                  ],
                ),
                PokemonMovesPage(
                  data: data,
                  species: species,
                  colors: [
                    darkerColor,
                    darkColor,
                    color,
                    lightColor,
                    lighterColor,
                  ],
                  titleMaxLines: maxLines,
                ),
                PokemonMorePage(
                  data: data,
                  species: species,
                  colors: [
                    darkerColor,
                    darkColor,
                    color,
                    lightColor,
                    lighterColor,
                  ],
                ),
              ][currentPageIndex],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeadTile() {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool littleScreen = constraints.maxWidth < 400;
        _precacheSprites(64 / (littleScreen ? 72 : 96));
        double l = littleScreen ? 17 : 19;
        maxLines = textLineCount(
          context,
          species.name,
          style: TextStyle(fontSize: l, fontWeight: FontWeight.w600),
          maxWidth:
              MediaQuery.sizeOf(context).width - (littleScreen ? 134 : 218),
        );

        final dexId = SizedBox(
          width: 52,
          child: Text(
            "#${species.dexIDs}",
            style: TextStyle(
              color: darkerColor,
              fontSize: littleScreen ? 14 : 16,
              fontWeight: FontWeight.w300,
            ),
            textAlign: littleScreen ? TextAlign.start : TextAlign.end,
            maxLines: maxLines,
            overflow: TextOverflow.clip,
          ),
        );

        final types = Row(
          children: species.type.map((t) {
            final index = species.type.indexOf(t);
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
                    data.types[t]!.name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.black.withValues(alpha: 0.4),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );

        final dexIdAndButton = Padding(
          padding: EdgeInsets.only(bottom: littleScreen ? 0 : 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (littleScreen)
                Expanded(child: dexId)
              else
                Expanded(
                  child: Text(
                    data.speciesNames[species.dexID] ?? 'Unknown species',
                    style: TextStyle(
                      fontSize: 18,
                      color: darkerColor,
                      fontWeight: FontWeight.w300,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              GestureDetector(
                onTap: toggleShiny,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    isShiny ? Icons.star : Icons.star_border,
                    size: 24,
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                ),
              ),

              SizedBox(width: 6),
              GestureDetector(
                onTap: toggleCaught,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(
                    isCaught ? Icons.check_circle : Icons.circle_outlined,
                    size: 24,
                    color: Colors.black.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        );

        final mainContainer = Row(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  14,
                  littleScreen ? 14 : 16,
                  8,
                  littleScreen ? 5 : 8,
                ),
                child: Column(
                  children: [
                    if (littleScreen) dexIdAndButton,
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              species.name,
                              style: TextStyle(
                                fontSize: l,
                                color: darkerColor,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: maxLines,
                              overflow: TextOverflow.clip,
                            ),
                          ),
                        ),
                        if (!littleScreen) dexId,
                      ],
                    ),
                    if (littleScreen)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              data.speciesNames[species.dexID] ??
                                  'Unknown species',
                              style: TextStyle(
                                fontSize: 15,
                                color: darkerColor,
                                fontWeight: FontWeight.w300,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    if (!littleScreen) dexIdAndButton,
                    if (!littleScreen) types,
                  ],
                ),
              ),
            ),
            Container(
              width: littleScreen ? 96 : 128,
              height: maxLines < 2
                  ? (littleScreen ? 100 : 128)
                  : (littleScreen ? 124 : 154),
              decoration: BoxDecoration(
                borderRadius: littleScreen
                    ? BorderRadius.only(
                        topLeft: Radius.circular(0),
                        topRight: Radius.circular(8),
                        bottomLeft: Radius.circular(48),
                        bottomRight: Radius.circular(0),
                      )
                    : BorderRadius.horizontal(
                        left: Radius.circular(64),
                        right: Radius.circular(8),
                      ),

                color: lighterColor,
              ),
              child: Center(
                child: spriteData != null
                    ? PixelSnap(
                        child: Image.memory(
                          isShiny ? spriteData!.shiny : spriteData!.image,
                          width: littleScreen ? 72 : 96,
                          height: littleScreen ? 72 : 96,
                          scale: 64 / (littleScreen ? 72 : 96),
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.none,
                          color:
                              !isCaught &&
                                  CaughtPokemon().spriteVisibility(
                                        widget.speciesId,
                                      ) !=
                                      SpriteVisibility.shown
                              ? color
                              : null,
                        ),
                      )
                    : SizedBox(),
              ),
            ),
          ],
        );
        return Container(
          constraints: BoxConstraints(
            maxHeight: maxLines < 2
                ? (littleScreen ? 142 : 128)
                : (littleScreen ? 166 : 154),
          ),
          margin: EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: lightColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              mainContainer,
              if (littleScreen)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: types,
                ),
            ],
          ),
        );
      },
    );
  }
}
