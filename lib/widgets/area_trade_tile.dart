import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/pokemon_evolution_tile.dart';

/// Requested species first, received species second; the arrow gives direction.
class AreaTradeTile extends StatelessWidget {
  /// Creates the tile of the trade [encounter].
  const AreaTradeTile({required this.data, required this.encounter, super.key});

  /// The catalog.
  final DexData data;

  /// The trade, with the requested and received species.
  final AreaEncounter encounter;

  double _height(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(1.0, width));
    final height = painter.height.ceilToDouble();
    painter.dispose();
    return height;
  }

  Widget _arrow(BuildContext context, {required bool vertical}) => Tooltip(
    message: encounter.levelRule == 'sameAsOfferedPokemon'
        ? 'Same level as the Pokémon you trade'
        : 'Trade',
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: Icon(
        vertical ? Icons.arrow_downward : Icons.arrow_forward,
        size: 24,
        color: areaTextColor(context),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final requested = encounter.requestedSpecies!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const arrowWidth = 40.0;
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final horizontal =
              (constraints.maxWidth - arrowWidth) / 2 >=
              144 * math.max(1.0, scale);
          if (!horizontal) {
            // Same full-width cards as the other Pokémon in Areas.
            final textWidth =
                constraints.maxWidth -
                16 -
                (constraints.maxWidth - 16 < 360 ? 76 : 88) -
                34;
            const style = TextStyle(fontSize: 18, fontWeight: FontWeight.w600);
            final nameHeight = math.max(
              _height(context, requested.name, style, textWidth),
              _height(context, encounter.species.name, style, textWidth),
            );
            return Column(
              key: const ValueKey('area-trade-vertical'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  label: 'Offer ${requested.name}',
                  child: AreaPokemonTile(
                    key: ValueKey((data, 'offer', requested.id)),
                    data: data,
                    encounter: AreaEncounter(requested),
                    nameHeight: nameHeight,
                    reserveHeldItemSpace: true,
                    heldItemTextOnly: true,
                  ),
                ),
                Center(child: _arrow(context, vertical: true)),
                Semantics(
                  label: 'Receive ${encounter.species.name}',
                  child: AreaPokemonTile(
                    key: ValueKey((data, 'receive', encounter.species.id)),
                    data: data,
                    encounter: encounter,
                    nameHeight: nameHeight,
                    reserveHeldItemSpace: true,
                    heldItemTextOnly: true,
                  ),
                ),
              ],
            );
          }
          // Evolution-card outer margins + inner text padding use 32 px per cell.
          final textWidth = (constraints.maxWidth - arrowWidth) / 2 - 32;
          final nameHeight = math.max(
            _height(
              context,
              requested.name,
              PokemonEvolutionTile.tradeNameStyle,
              textWidth,
            ),
            _height(
              context,
              encounter.species.name,
              PokemonEvolutionTile.tradeNameStyle,
              textWidth,
            ),
          );
          final itemHeight =
              math.max(
                _height(
                  context,
                  'M',
                  PokemonEvolutionTile.tradeItemStyle,
                  textWidth - 8,
                ),
                _height(
                  context,
                  encounter.heldItem?.name ?? 'M',
                  PokemonEvolutionTile.tradeItemStyle,
                  textWidth - 8,
                ),
              ) +
              8;
          return Row(
            key: const ValueKey('area-trade-horizontal'),
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Semantics(
                  label: 'Offer ${requested.name}',
                  child: PokemonEvolutionTile(
                    key: ValueKey((data, 'offer', requested.id)),
                    species: requested,
                    sprites: data.sprites,
                    types: data.types,
                    sizeDivider: 2,
                    showHeldItem: true,
                    nameHeight: nameHeight,
                    heldItemHeight: itemHeight,
                  ),
                ),
              ),
              _arrow(context, vertical: false),
              Expanded(
                child: Semantics(
                  label: 'Receive ${encounter.species.name}',
                  child: PokemonEvolutionTile(
                    key: ValueKey((data, 'receive', encounter.species.id)),
                    species: encounter.species,
                    sprites: data.sprites,
                    types: data.types,
                    sizeDivider: 2,
                    showHeldItem: true,
                    heldItem: encounter.heldItem,
                    nameHeight: nameHeight,
                    heldItemHeight: itemHeight,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
