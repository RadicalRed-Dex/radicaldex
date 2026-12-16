import 'package:radicaldex/models/game_mode.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';

/// Both the ability list and Pokemon info use this same sheet.
Future<void> showAbilityModal(
  BuildContext context, {
  required DexData data,
  required AbilityEntry entry,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    routeSettings: const RouteSettings(name: 'abilitySheet'),
    builder: (_) => AbilityModal(data: data, entry: entry),
  );
}

/// Bottom sheet of an ability: its description and the species that have it.
class AbilityModal extends StatefulWidget {
  /// Creates the sheet of [entry].
  const AbilityModal({required this.data, required this.entry, super.key});

  /// The catalog.
  final DexData data;

  /// The ability shown.
  final AbilityEntry entry;

  @override
  State<AbilityModal> createState() => _AbilityModalState();
}

class _AbilityModalState extends State<AbilityModal> {
  bool showHidden = false;
  GameMode get mode => Settings.isOpen ? Settings.gameMode : GameMode.normal;
  AbilityPokemon get pokemon =>
      AbilityCatalog.fromData(widget.data, mode: mode).pokemonFor(widget.entry);

  @override
  Widget build(BuildContext context) => Settings.isOpen
      ? ValueListenableBuilder(
          valueListenable: Settings.listenable(),
          builder: (context, box, _) => _buildModal(context),
        )
      : _buildModal(context);

  Widget _buildModal(BuildContext context) {
    final effectiveHidden =
        pokemon.normal.isEmpty || (showHidden && pokemon.hidden.isNotEmpty);
    final species = effectiveHidden ? pokemon.hidden : pokemon.normal;
    return CustomModal.slivers(
      title: widget.entry.name,
      subtitle: 'Ability',
      contentKey: (widget.entry.key, effectiveHidden, mode),
      contentAnchorIndex: pokemon.isEmpty ? null : 2,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              decoration: BoxDecoration(
                color: CustomThemeData.blackColorShade2,
                borderRadius: BorderRadius.circular(6),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'IN-GAME TEXT',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.entry.description,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomThemeData.darkWhiteColor,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: ColoredBox(
            color: CustomThemeData.blackColorShade2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  child: Text(
                    'POKÉMON WITH IT',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(height: 1, color: CustomThemeData.greyColor),
                ),
                if (pokemon.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                      horizontal: 16,
                    ),
                    child: Text(
                      'No information provided.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: CustomThemeData.darkWhiteColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (!pokemon.isEmpty)
          PinnedHeaderSliver(
            child: ColoredBox(
              key: const ValueKey('ability-method-buttons'),
              color: CustomThemeData.blackColorShade2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  spacing: 8,
                  children: [
                    if (pokemon.normal.isNotEmpty)
                      _buildSectionButton('Normal', false),
                    if (pokemon.hidden.isNotEmpty)
                      _buildSectionButton('Hidden', true),
                  ],
                ),
              ),
            ),
          ),
        SliverList(
          key: ValueKey((widget.entry.key, effectiveHidden, mode)),
          delegate: SliverChildBuilderDelegate(
            (context, index) => ColoredBox(
              key: ValueKey(species[index].id),
              color: CustomThemeData.blackColorShade2,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: Colors.black.withValues(alpha: 0.5)),
                child: PokemonTile(
                  species: species[index],
                  sprites: widget.data.sprites,
                  types: widget.data.types,
                ),
              ),
            ),
            childCount: species.length,
          ),
        ),
        if (!pokemon.isEmpty)
          SliverToBoxAdapter(
            child: ColoredBox(
              color: CustomThemeData.blackColorShade2,
              child: const SizedBox(height: 16),
            ),
          ),
      ],
    );
  }

  // Same shape, spacing and padding as the Pokemon Moves section buttons,
  // using the neutral palette shared with the Item modal.
  Widget _buildSectionButton(String title, bool hidden) {
    final selected =
        (pokemon.normal.isEmpty || (showHidden && pokemon.hidden.isNotEmpty)) ==
        hidden;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => showHidden = hidden),
          child: Container(
            decoration: BoxDecoration(
              color: selected
                  ? CustomThemeData.selectedControlColor
                  : CustomThemeData.blackColorShade1,
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(6),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(color: CustomThemeData.whiteColor),
            ),
          ),
        ),
      ),
    );
  }
}
