import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/services/trainer_detail.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/save_pokemon.dart';
import 'package:radicaldex/screens/save_progress_tabs.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/area_section_heading.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/models/stat.dart';

/// The imported save: party, PC boxes, bag, progress and Hall of Fame,
/// named from the catalog.
class SavePage extends StatelessWidget {
  /// Creates the page for [save], with names from [data].
  const SavePage({required this.save, required this.data, super.key});

  /// The imported save.
  final RadicalRedSave save;

  /// The catalog.
  final DexData data;

  @override
  Widget build(BuildContext context) {
    final names = SaveNames(data, save);
    final theme = CustomThemeData.darkControls(Theme.of(context));
    return Theme(
      data: theme,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: CustomThemeData.whiteColor),
        child: _tabs(names),
      ),
    );
  }

  Widget _tabs(SaveNames names) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: Text(save.playerName),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Party'),
              Tab(text: 'Boxes'),
              Tab(text: 'Bag'),
              Tab(text: 'Progress'),
              Tab(text: 'Hall of Fame'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _PartyTab(party: save.party, names: names),
            _BoxesTab(
              boxes: save.boxes,
              initialBox: save.currentBox,
              names: names,
            ),
            _BagTab(bag: save.bag, names: names),
            SaveProgressTab(save: save, names: names),
            SaveHallOfFameTab(save: save, names: names),
          ],
        ),
      ),
    );
  }
}

/// Starts decoding the images the save page shows first: the sprites and
/// held items of the party, the move type icons and the current box.
///
/// Images decoded before the page opens appear at once, without the
/// fade-in of sprites decoded on screen. Images already in the cache cost
/// nothing, so this can be called on every build of the Settings page.
void precacheSaveImages(
  BuildContext context,
  DexData data,
  RadicalRedSave save,
) {
  void memory(Uint8List? bytes) {
    if (bytes != null && bytes.isNotEmpty) {
      unawaited(precacheImage(MemoryImage(bytes), context));
    }
  }

  Uint8List? sprite(SavePokemon pokemon) {
    if (pokemon.isEgg) return null;
    final sprites = data.sprites['${pokemon.speciesId}'];
    return pokemon.isShiny && (sprites?.shiny.isNotEmpty ?? false)
        ? sprites!.shiny
        : sprites?.image;
  }

  for (final pokemon in save.party) {
    memory(sprite(pokemon));
    memory(data.items[pokemon.heldItemId]?.sprite);
  }
  for (final type in TrainerMoveTypeIcon.types) {
    unawaited(
      precacheImage(AssetImage('assets/trainer_move_types/$type.png'), context),
    );
  }
  final boxes = save.boxes;
  if (save.currentBox < boxes.length) {
    for (final pokemon in boxes[save.currentBox].pokemon) {
      memory(sprite(pokemon));
    }
  }
}

/// Names of catalog records, with a fallback for IDs the catalog lacks.
class SaveNames {
  /// Creates the lookups on [data] for [save].
  SaveNames(this.data, this.save);

  /// The catalog.
  final DexData data;

  /// The imported save.
  final RadicalRedSave save;

  /// The details of [pokemon] for a trainer Pokémon card: species, level,
  /// nickname, item, nature, ability, moves with PP, IVs and EVs. Returns
  /// `null` for an egg or a species the catalog lacks.
  TrainerPokemonDetails? details(SavePokemon pokemon) {
    if (pokemon.isEgg || data.species[pokemon.speciesId] == null) return null;
    final level = this.level(pokemon);
    Map<String, int> stats(List<int> values) => {
      for (final (i, name) in statNames.indexed)
        if (i < values.length) name: values[i],
    };
    final ability = SaveRandomizer.pokemonAbility(data, save, pokemon);
    final entry = ability == null ? null : data.abilities[ability.abilityId];
    final speciesName = species(pokemon.speciesId);
    return TrainerPokemonDetails(
      data,
      AreaTrainerPokemon(
        pokemon.speciesId,
        level == null
            ? const {'kind': 'unknown'}
            : {'kind': 'fixed', 'value': level},
        shiny: pokemon.isShiny,
        configuration: {
          'heldItemId': pokemon.heldItemId,
          'natureId': pokemon.natureId,
          'moveIds': pokemon.moveIds,
          'ivs': stats(pokemon.ivs),
          'evs': stats(pokemon.evs),
        },
      ),
      postGame: false,
      // Without a nickname the game stores the species name in capitals.
      nickname: pokemon.nickname.toUpperCase() == speciesName.toUpperCase()
          ? null
          : pokemon.nickname,
      pp: pokemon.pp,
      fixedAbility: entry == null || ability!.nameIndex >= entry.names.length
          ? null
          : AbilityEntry(ability: entry, nameIndex: ability.nameIndex),
      fixedHiddenAbility: pokemon.hasHiddenAbility,
    );
  }

  /// Stands for an egg in a team lineup.
  late final TrainerPokemonDetails eggDetails = TrainerPokemonDetails(
    data,
    const AreaTrainerPokemon(0, {'kind': 'unknown'}),
    postGame: false,
    nickname: 'Egg',
  );

  /// The species name.
  String species(int id) => data.species[id]?.name ?? 'Species #$id';

  /// The item name.
  String item(int id) => data.items[id]?.name ?? 'Item #$id';

  /// The level of [pokemon]: stored in the party, computed from its
  /// experience in a box.
  int? level(SavePokemon pokemon) =>
      pokemon.level ??
      SavePokemon.levelFromExperience(
        pokemon.experience,
        data.source.speciesRow(pokemon.speciesId)?['growthRate'] as String?,
      );

  /// The sprite of [pokemon], at [size].
  Widget sprite(SavePokemon pokemon, {double size = 56}) => speciesSprite(
    pokemon.speciesId,
    shiny: pokemon.isShiny,
    egg: pokemon.isEgg,
    size: size,
  );

  /// The sprite of species [speciesId], at [size].
  Widget speciesSprite(
    int speciesId, {
    bool shiny = false,
    bool egg = false,
    double size = 56,
  }) {
    final sprites = data.sprites['$speciesId'];
    final bytes = shiny ? (sprites?.shiny ?? sprites?.image) : sprites?.image;
    if (egg || bytes == null) {
      return SizedBox.square(
        dimension: size,
        child: Icon(Icons.egg_outlined, size: size * 0.6),
      );
    }
    return AnimatedImage(spriteData: bytes, size: size);
  }
}

class _PartyTab extends StatefulWidget {
  const _PartyTab({required this.party, required this.names});

  final List<SavePokemon> party;
  final SaveNames names;

  @override
  State<_PartyTab> createState() => _PartyTabState();
}

/// The party as the Team section of a trainer page: a lineup and one card
/// in the compact layout, every card in the list layout.
class _PartyTabState extends State<_PartyTab> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.party.isEmpty) {
      return const Center(child: Text('The party is empty.'));
    }
    return ValueListenableBuilder(
      valueListenable: Settings.listenable([SettingKey.trainerPageLayout]),
      builder: (context, _, _) {
        final compact = Settings.trainerPageLayout == TrainerPageLayout.compact;
        final members = [
          for (final pokemon in widget.party) widget.names.details(pokemon),
        ];
        final selected = _selected.clamp(0, members.length - 1);
        Widget card(int index) => SavePokemonCard(
          key: ValueKey(('save-party', index, compact)),
          pokemon: widget.party[index],
          details: members[index],
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          children: [
            if (compact) ...[
              TrainerTeamLineup(
                members: [
                  for (final member in members)
                    member ?? widget.names.eggDetails,
                ],
                selected: selected,
                onSelect: (index) => setState(() => _selected = index),
              ),
              const SizedBox(height: 10),
              card(selected),
            ] else
              for (var index = 0; index < members.length; index++) ...[
                if (index > 0) const SizedBox(height: 12),
                card(index),
              ],
          ],
        );
      },
    );
  }
}

/// A Pokémon of the save on the card of a trainer's Pokémon, or a short
/// card for an egg.
class SavePokemonCard extends StatelessWidget {
  /// Creates the card of [pokemon], with its [details] or `null` for an egg.
  const SavePokemonCard({
    required this.pokemon,
    required this.details,
    super.key,
  });

  /// The Pokémon of the save.
  final SavePokemon pokemon;

  /// Its details, or `null` for an egg or an unknown species.
  final TrainerPokemonDetails? details;

  @override
  Widget build(BuildContext context) {
    if (details case final details?) {
      return TrainerPokemonCard(pokemon: details);
    }
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: CustomThemeData.blackColorShade2,
      child: const ListTile(
        leading: Icon(Icons.egg_outlined),
        title: Text('Egg'),
      ),
    );
  }
}

class _BoxesTab extends StatefulWidget {
  const _BoxesTab({
    required this.boxes,
    required this.initialBox,
    required this.names,
  });

  final List<SaveBox> boxes;
  final int initialBox;
  final SaveNames names;

  @override
  State<_BoxesTab> createState() => _BoxesTabState();
}

class _BoxesTabState extends State<_BoxesTab> {
  late int _box = widget.initialBox;

  @override
  Widget build(BuildContext context) {
    final box = widget.boxes[_box];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous box',
                icon: const Icon(Icons.chevron_left),
                onPressed: () =>
                    setState(() => _box = (_box - 1) % widget.boxes.length),
              ),
              Expanded(
                child: DropdownButton<int>(
                  key: const ValueKey('save-box-picker'),
                  isExpanded: true,
                  value: _box,
                  items: [
                    for (final (i, b) in widget.boxes.indexed)
                      DropdownMenuItem(
                        value: i,
                        child: Text('${b.name} (${b.pokemon.length}/30)'),
                      ),
                  ],
                  onChanged: (value) => setState(() => _box = value ?? _box),
                ),
              ),
              IconButton(
                tooltip: 'Next box',
                icon: const Icon(Icons.chevron_right),
                onPressed: () =>
                    setState(() => _box = (_box + 1) % widget.boxes.length),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: 6,
            padding: const EdgeInsets.all(8),
            children: [
              for (final pokemon in box.slots)
                pokemon == null
                    ? const SizedBox.shrink()
                    : InkWell(
                        onTap: () => _showDetails(context, pokemon),
                        child: Tooltip(
                          message: pokemon.isEgg
                              ? 'Egg'
                              : widget.names.species(pokemon.speciesId),
                          child: Center(
                            child: widget.names.sprite(pokemon, size: 48),
                          ),
                        ),
                      ),
            ],
          ),
        ),
      ],
    );
  }

  void _showDetails(BuildContext context, SavePokemon pokemon) {
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: CustomThemeData.blackColor,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: SavePokemonCard(
              pokemon: pokemon,
              details: widget.names.details(pokemon),
            ),
          ),
        ),
      ),
    );
  }
}

class _BagTab extends StatelessWidget {
  const _BagTab({required this.bag, required this.names});

  final Map<BagPocket, List<BagItem>> bag;
  final SaveNames names;

  @override
  Widget build(BuildContext context) {
    final data = names.data;
    return CustomScrollView(
      slivers: [
        for (final MapEntry(key: pocket, value: items) in bag.entries) ...[
          SliverToBoxAdapter(
            child: AreaSectionHeading(
              pocket.label,
              subtitle: items.isEmpty
                  ? 'Empty'
                  : '${items.length} item${items.length == 1 ? '' : 's'}',
            ),
          ),
          SliverList.builder(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final stack = items[index];
              final item = data.items[stack.itemId];
              if (item == null) {
                return ListTile(
                  dense: true,
                  title: Text(names.item(stack.itemId)),
                  trailing: Text('×${stack.quantity}'),
                );
              }
              return ItemTile(
                key: ValueKey(('save-bag', pocket, index)),
                item: item,
                quantity: stack.quantity,
                compact: true,
                trailingQuantity: true,
                data: data,
              );
            },
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}
