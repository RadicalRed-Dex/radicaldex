import 'package:radicaldex/models/game_mode.dart';

import 'dart:async';

import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/services/battle_simulator.dart';

import 'dart:math';

import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/services/evolution_catalog.dart';
import 'package:radicaldex/services/pokemon_acquisitions.dart';
import 'package:radicaldex/services/wonder_egg_pools.dart';
import 'package:radicaldex/widgets/info_section.dart';
import 'package:radicaldex/widgets/evolution_method_label.dart';
import 'package:radicaldex/widgets/labelled_row.dart';
import 'package:radicaldex/widgets/stat_bar.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/item_tile.dart';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/ability_modal.dart';
import 'package:radicaldex/widgets/level_cap_menu.dart';
import 'package:radicaldex/widgets/pokemon_evolution_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/stat.dart';

/// A species of an evolution chain, with the rule that leads to it.
class EvolutionStep {
  /// Creates an evolution step.
  EvolutionStep({required this.evolutions, required this.species});

  /// The rule that leads to [species].
  final DexSpeciesEvolutions evolutions;

  /// The species reached.
  final DexSpecies species;
}

/// Info tab of a species: types, abilities, stats, evolution chain and
/// locations.
class PokemonInfoPage extends StatefulWidget {
  /// Creates the info tab of [species].
  const PokemonInfoPage({
    required this.data,
    required this.species,
    required this.colors,
    super.key,
  });

  /// The species shown.
  final DexSpecies species;

  /// The catalog.
  final DexData data;

  /// The five theme shades of the page, from darkest to lightest.
  final List<Color> colors;

  @override
  State<PokemonInfoPage> createState() => _PokemonInfoPageState();
}

class _PokemonInfoPageState extends State<PokemonInfoPage> {
  late CatalogStore store;
  late AbilityCatalog abilityCatalog;
  late final Listenable _settings;

  late final darkerColor = widget.colors[0];
  late final darkColor = widget.colors[1];
  late final color = widget.colors[2];
  late final lightColor = widget.colors[3];
  late final lighterColor = widget.colors[4];

  late final ValueNotifier<String?> levelCapName;
  late DexCaps levelCap;

  int selectedStatSection = 0;
  final statSections = ['Base Stats', 'Min', 'Max'];

  /// The game mode of the settings.
  late GameMode mode;
  late final locations = widget.data.whereToFindSpecies(
    widget.species.id,
    randomizer: SaveRandomizer.current(widget.data),
  );

  /// Level of the stats: the level cap of the game mode.
  late int _statLevel;

  /// The stats shown by each tab of [statSections], in display order.
  late List<List<(Stat, int)>> _statTabs;

  /// IVs of the minimum stats: Minimal Grinding gives 31 in every stat.
  int get _minIv => mode.isMinimalGrinding ? 31 : 0;

  /// EVs of the maximum stats: Minimal Grinding disables EVs.
  int get _maxEv => mode.isMinimalGrinding ? 0 : 252;

  late EvolutionCatalog evolutionCatalog;
  late DexSpecies ancestor;
  late List<EvolutionStep> stage1;
  late List<List<EvolutionStep>> stage2;
  late int stage2Width;
  late List<List<List<EvolutionStep>>> stageMega;
  late int stageMegaWidth;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    mode = Settings.gameMode;

    levelCap = widget.data.capOrFirst(Settings.levelCap)!;
    levelCapName = ValueNotifier<String?>(_capLabel(levelCap));

    abilityCatalog = AbilityCatalog.fromData(widget.data, mode: mode);

    _computeStats();

    _readEvolutionChain();

    _settings = Settings.listenable(Settings.levelKeys);
    _settings.addListener(_settingsChanged);
  }

  void _readEvolutionChain() {
    evolutionCatalog = EvolutionCatalog(widget.data, mode: mode);
    ancestor = widget.data.species[widget.species.ancestor]!;
    final variant = widget.data.source.speciesRow(widget.species.id);
    final base = switch (variant) {
      {'variantKind': 'gender', 'variantOfSpeciesId': final int id} =>
        widget.data.species[id],
      _ => null,
    };
    if (base != null &&
        ancestor.id == widget.species.id &&
        ancestor.evolutions.isEmpty) {
      ancestor = widget.data.species[base.ancestor]!;
    }
    DexSpecies stepSpecies(int id) => base != null && id == base.id
        ? widget.species
        : widget.data.species[id]!;

    List<EvolutionStep> steps(DexSpecies from) => [
      for (final e in from.evolutions.where(evolutionCatalog.visible))
        EvolutionStep(evolutions: e, species: stepSpecies(e.pokemonId)),
    ];

    stage1 = steps(ancestor);
    stage2 = [for (final s1 in stage1) steps(s1.species)];
    final stage2Widths = stage2.map((s1) => s1.length);
    stage2Width = stage2Widths.isEmpty
        ? 0
        : stage2Widths.any((e) => e != 0)
        ? stage2Widths.reduce((a, b) => max(1, b) + max(a, 1))
        : 0;

    stageMega = [
      for (final s2 in stage2) [for (final s1 in s2) steps(s1.species)],
    ];
    final stageMegaWidths = stageMega.map((s2) {
      final ls = s2.map((s1) => s1.length);
      return ls.isEmpty ? 0 : ls.reduce((a, b) => a + b);
    });
    stageMegaWidth = stageMegaWidths.isEmpty
        ? 0
        : stageMegaWidths.reduce((a, b) => a + b);
  }

  void _settingsChanged() {
    if (!mounted) return;
    final current = Settings.gameMode;
    final cap = widget.data.capOrFirst(Settings.levelCap)!;
    if (current == mode && cap.id == levelCap.id) return;
    setState(() {
      mode = current;
      abilityCatalog = AbilityCatalog.fromData(widget.data, mode: mode);
      _readEvolutionChain();
      levelCap = cap;
      levelCapName.value = _capLabel(cap);
      _computeStats();
    });
  }

  /// Label of [cap] in the level cap menu: the post-game cap keeps its name,
  /// the others read "Pre-" followed by the name. The post-game cap is the
  /// one whose ID is the catalog's post-game stage, or else the last cap.
  String _capLabel(DexCaps cap) {
    final postgame =
        widget.data.source.postgameStageId ?? widget.data.caps.lastOrNull?.id;
    return cap.id == postgame ? cap.name : 'Pre-${cap.name}';
  }

  @override
  void dispose() {
    _settings.removeListener(_settingsChanged);
    levelCapName.dispose();
    super.dispose();
  }

  /// Computes the base, minimum and maximum stats at the level cap.
  ///
  /// The minimum uses a hindering nature, the maximum a beneficial one.
  /// Shedinja always has 1 HP.
  void _computeStats() {
    _statLevel = mode.isHardcore ? levelCap.hardcoreCap : levelCap.normalCap;
    final base = widget.species.stats;
    List<(Stat, int)> tab(int Function(Stat stat, int base) value) => [
      for (final stat in Stat.displayOrder)
        (
          stat,
          stat == Stat.hp && widget.species.hasOneHp
              ? 1
              : value(stat, base.of(stat)),
        ),
    ];
    _statTabs = [
      tab((_, base) => base),
      tab(
        (stat, base) => stat.valueAt(
          base: base,
          level: _statLevel,
          iv: _minIv,
          natureTenths: 9,
        ),
      ),
      tab(
        (stat, base) => stat.valueAt(
          base: base,
          level: _statLevel,
          iv: 31,
          ev: _maxEv,
          natureTenths: 11,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final littleScreen = constraints.maxWidth < 400;
        final heldItems = _heldItems;
        final sections = <Widget Function()>[
          () => _buildAbilities(littleScreen),
          _buildStats,
          _buildEvolutionChain,
          if (heldItems.isNotEmpty) () => _buildItems(littleScreen, heldItems),
          _buildLocations,
        ];
        return ListView.separated(
          padding: const EdgeInsets.all(8),
          itemCount: sections.length,
          itemBuilder: (_, index) => sections[index](),
          separatorBuilder: (_, _) => const SizedBox(height: 16),
        );
      },
    );
  }

  // Abilities
  Widget _buildAbilities(bool littleScreen) {
    final references = abilityCatalog.referencesFor(widget.species);
    final seenAbilities = <(int, int)>{};
    final normal = references
        .skip(1)
        .map((a) => abilityCatalog.entry(a.abilityId, a.abilityNameIndex))
        .whereType<AbilityEntry>()
        .where((a) => seenAbilities.add(a.key))
        .toList();
    final hidden = references.isEmpty
        ? null
        : abilityCatalog.entry(
            references[0].abilityId,
            references[0].abilityNameIndex,
          );

    return _buildSection(
      title: 'Abilities',
      child: Column(
        spacing: 12,
        children: [
          if (normal.isNotEmpty)
            if (littleScreen)
              Column(
                spacing: 6,
                children: [
                  for (var i = 0; i < normal.length; i++) ...[
                    if (i > 0) Text('or', style: TextStyle(color: color)),
                    _buildAbilityTile(normal[i]),
                  ],
                ],
              )
            else
              Row(
                spacing: 8,
                children: [
                  for (var i = 0; i < normal.length; i++) ...[
                    if (i > 0) Text('or', style: TextStyle(color: color)),
                    _buildAbilityTile(normal[i], isExpanded: true),
                  ],
                ],
              ),
          if (hidden != null)
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () =>
                    showAbilityModal(context, data: widget.data, entry: hidden),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 64,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(6),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: Text(
                            'Hidden',
                            style: TextStyle(color: darkerColor),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            child: Text(
                              hidden.name,
                              style: TextStyle(
                                color: CustomThemeData.whiteColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Icon(
                                Icons.info_outline,
                                color: color,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAbilityTile(AbilityEntry entry, {bool isExpanded = false}) {
    final child = Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showAbilityModal(context, data: widget.data, entry: entry),
        child: Container(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              const SizedBox(width: 36),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    entry.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: darkerColor),
                  ),
                ),
              ),
              SizedBox(
                width: 36,
                child: Icon(Icons.info_outline, color: darkerColor, size: 20),
              ),
            ],
          ),
        ),
      ),
    );

    return isExpanded ? Expanded(child: child) : child;
  }

  // Stats
  Widget _buildStats() {
    final shown = _statTabs[selectedStatSection];
    final highest = shown.map((row) => row.$2).reduce(max);
    return _buildSection(
      title: 'Base Stats',
      child: Column(
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      scrollbarTheme: ScrollbarThemeData(
                        thumbColor: WidgetStateColor.resolveWith(
                          (_) => lighterColor,
                        ),
                      ),
                    ),
                    child: LevelCapMenu(
                      hint: 'Level caps',
                      items: widget.data.caps.map(_capLabel).toList(),
                      selected: levelCapName,
                      menuColor: color,
                      textColor: darkerColor,
                      onChanged: (value) {
                        levelCapName.value = value;
                        levelCap = widget.data.caps.firstWhere(
                          (cap) => _capLabel(cap) == value,
                          orElse: () => levelCap,
                        );
                        setState(_computeStats);
                        unawaited(Settings.setLevelCap(levelCap.id));
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          Row(
            spacing: 12,
            children: statSections
                .map((e) => _buildStatSectionButton(e, statSections.indexOf(e)))
                .toList(),
          ),

          Column(
            spacing: 4,
            children: [
              for (final (stat, value) in shown)
                PokemonStatBar(
                  title: stat.label,
                  value: value,
                  max: highest,
                  accent: color,
                  dark: darkColor,
                  darker: darkerColor,
                ),
            ],
          ),
          SizedBox(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (selectedStatSection == 0) ...[
                Text(
                  'TOTAL',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
                SizedBox(width: 8),
                Text(
                  widget.species.stats.total.toString(),
                  style: TextStyle(color: color, fontSize: 16),
                ),
              ] else if (selectedStatSection == 1) ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Min: Level $_statLevel Pokémon, Hindering nature, $_minIv IVs, 0 EVs (Worst)',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      maxLines: 2,
                      overflow: TextOverflow.clip,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Max: Level $_statLevel Pokémon, Beneficial nature, 31 IVs, $_maxEv EVs (Best)',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                      maxLines: 2,
                      overflow: TextOverflow.clip,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatSectionButton(String title, int index) {
    final background = index == selectedStatSection ? lightColor : color;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => selectedStatSection = index);
        },
        child: Container(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6.0),
            child: Text(
              title,
              style: TextStyle(
                color: CustomThemeData.foregroundOnTint(background),
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }

  /// Number of first-stage evolutions from which the chain is shown with one
  /// branch per row instead of columns.
  static const _branchRowsMinimum = 3;

  // Evolution Chains
  Widget _buildEvolutionChain() {
    // Many branches do not fit side by side: show one branch per row.
    final branchRows = stage1.length >= _branchRowsMinimum;
    // A single first stage with many forms, such as Silvally: its forms go in
    // rows below it.
    final secondStageRows =
        !branchRows &&
        stage1.length == 1 &&
        stage2.first.length >= _branchRowsMinimum;
    return _buildSection(
      title: 'Evolution Chain',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            PokemonEvolutionTile(
              species: ancestor,
              sprites: widget.data.sprites,
              types: widget.data.types,
            ),
            if (stage1.isNotEmpty && !branchRows)
              Row(
                children: [
                  for (final (i, s1) in stage1.indexed)
                    _buildStage(
                      s1,
                      stage1.length,
                      secondStageRows
                          ? null
                          : stage2[i].isNotEmpty
                          ? Row(
                              children: [
                                for (final (j, s2) in stage2[i].indexed)
                                  _buildStage(
                                    s2,
                                    stage2Width,
                                    stageMega[i][j].isEmpty
                                        ? null
                                        : Row(
                                            children: [
                                              for (final s3 in stageMega[i][j])
                                                _buildStage(s3, stageMegaWidth),
                                            ],
                                          ),
                                  ),
                              ],
                            )
                          // Keeps the first stages aligned when another
                          // branch has a second stage.
                          : stage2Width > 0
                          ? const SizedBox(height: 295)
                          : null,
                    ),
                ],
              ),
            // Eevee
            if (branchRows) ...stage1.map(_buildBranchRow),
            if (secondStageRows) ...stage2.first.map(_buildBranchRow),
          ],
        ),
      ),
    );
  }

  /// One stage of the chain in a column: the method, the species, then
  /// [next], its own evolutions.
  Widget _buildStage(EvolutionStep step, int sizeDivider, [Widget? next]) =>
      Expanded(
        child: Column(
          children: [
            _buildEvolutionMethod(step.evolutions),
            PokemonEvolutionTile(
              species: step.species,
              sprites: widget.data.sprites,
              types: widget.data.types,
              sizeDivider: sizeDivider,
            ),
            ?next,
          ],
        ),
      );

  /// One branch of the chain on its own row: the method, then the species.
  Widget _buildBranchRow(EvolutionStep step) => Row(
    children: [
      Expanded(child: _buildEvolutionMethod(step.evolutions, vertical: true)),
      Expanded(
        child: Column(
          children: [
            PokemonEvolutionTile(
              species: step.species,
              sprites: widget.data.sprites,
              types: widget.data.types,
              sizeDivider: 2,
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildEvolutionMethod(
    DexSpeciesEvolutions evolutions, {
    bool vertical = false,
  }) => EvolutionMethodLabel(
    key: ValueKey(('evolution-method', evolutions.pokemonId)),
    text: evolutionCatalog.methodText(evolutions),
    reversible: evolutionCatalog.reversible(evolutions.pokemonId),
    targetId: evolutions.pokemonId,
    vertical: vertical,
  );

  List<({DexItems item, int rate})> get _heldItems => [
    for (final h in GameRules(
      widget.data,
      mode: mode,
    ).heldItems(widget.species))
      (item: widget.data.items[h.itemId]!, rate: h.rate),
  ];
  Widget _buildItems(bool narrow, List<({DexItems item, int rate})> held) {
    Widget tile(int i) => GestureDetector(
      key: ValueKey(('pokemon-held-item', held[i].item.id)),
      behavior: HitTestBehavior.opaque,
      onTap: () =>
          showItemModal(context, data: widget.data, item: held[i].item),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Center(
                child: held[i].item.sprite.isEmpty
                    ? const SizedBox()
                    : AnimatedImage(size: 24, spriteData: held[i].item.sprite),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    held[i].item.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: darkerColor),
                  ),
                  Text(
                    '${held[i].rate}%',
                    style: TextStyle(color: darkerColor, fontSize: 12),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 36,
              child: Icon(Icons.info_outline, color: darkerColor, size: 20),
            ),
          ],
        ),
      ),
    );
    return _buildSection(
      title: 'Items',
      child: narrow
          ? Column(
              spacing: 6,
              children: [
                for (var i = 0; i < held.length; i++) ...[
                  if (i > 0) Text('or', style: TextStyle(color: color)),
                  tile(i),
                ],
              ],
            )
          : Row(
              spacing: 8,
              children: [
                for (var i = 0; i < held.length; i++) ...[
                  if (i > 0) Text('or', style: TextStyle(color: color)),
                  Expanded(child: tile(i)),
                ],
              ],
            ),
    );
  }

  // Locations
  Widget _buildLocations() {
    final sources = PokemonAcquisitions(
      widget.data,
      mode: mode,
      randomizer: SaveRandomizer.current(widget.data),
    );
    final codes = sources.codesFor(widget.species.id);
    final breeding = sources.breedingParentsFor(widget.species.id);
    final eggPools = sources.eggPoolsFor(widget.species.id);
    final simulator = BattleSimulatorCatalog.read(widget.data);
    final simulatorReward = simulator?.streakRewards
        .where((row) => row.speciesId == widget.species.id)
        .firstOrNull;
    final simulatorPurchase =
        simulator?.shop.any((row) => row.speciesId == widget.species.id) ??
        false;
    final bool isNotEmpty =
        locations.values.any((l) => l.isNotEmpty) ||
        codes.isNotEmpty ||
        breeding.isNotEmpty ||
        eggPools.isNotEmpty ||
        simulatorReward != null;
    final bool raidIsNotEmpty = [
      DexAreasType.raid1,
      DexAreasType.raid2,
      DexAreasType.raid3,
      DexAreasType.raid4,
      DexAreasType.raid5,
      DexAreasType.raid6,
    ].any((l) => locations[l]?.isNotEmpty ?? false);
    final bool specialIsNotEmpty = [
      DexAreasType.fixedOverworld,
      DexAreasType.fixedGift,
      DexAreasType.fixedRoaming,
      DexAreasType.fixedTrade,
    ].any((l) => locations[l]?.isNotEmpty ?? false);

    return _buildSection(
      title: 'Locations',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Column(
          spacing: 20,
          children: !isNotEmpty
              ? [
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 16,
                          ),
                          child: Center(
                            child: Text(
                              sources.emptyLocationMessage(widget.species),
                              style: TextStyle(
                                color: CustomThemeData.greyColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ]
              : [
                  // Wilds
                  if (locations[DexAreasType.wildDay]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Day)',
                      locations: locations[DexAreasType.wildDay]!,
                      showRate: true,
                    ),
                  if (locations[DexAreasType.wildNight]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Night)',
                      locations: locations[DexAreasType.wildNight]!,
                      showRate: true,
                    ),
                  if (locations[DexAreasType.wildSurf]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Surf)',
                      locations: locations[DexAreasType.wildSurf]!,
                      showRate: true,
                    ),
                  if (locations[DexAreasType.wildOldRod]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Old rod)',
                      locations: locations[DexAreasType.wildOldRod]!,
                      showRate: true,
                    ),
                  if (locations[DexAreasType.wildGoodRod]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Good rod)',
                      locations: locations[DexAreasType.wildGoodRod]!,
                      showRate: true,
                    ),
                  if (locations[DexAreasType.wildSuperRod]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Super rod)',
                      locations: locations[DexAreasType.wildSuperRod]!,
                      showRate: true,
                    ),
                  if (locations[DexAreasType.wildSmash]!.isNotEmpty)
                    _buildLocationType(
                      category: 'Walking (Smash)',
                      locations: locations[DexAreasType.wildSmash]!,
                      showRate: true,
                    ),

                  // Raid
                  if (raidIsNotEmpty)
                    _buildLocationType(
                      category: 'Raid Dens',
                      ranked: true,
                      raids: {
                        '1-star': locations[DexAreasType.raid1]!,
                        '2-star': locations[DexAreasType.raid2]!,
                        '3-star': locations[DexAreasType.raid3]!,
                        '4-star': locations[DexAreasType.raid4]!,
                        '5-star': locations[DexAreasType.raid5]!,
                        '6-star': locations[DexAreasType.raid6]!,
                      },
                    ),

                  // Fixed
                  if (specialIsNotEmpty ||
                      codes.isNotEmpty ||
                      breeding.isNotEmpty ||
                      eggPools.isNotEmpty ||
                      simulatorReward != null)
                    _buildLocationType(
                      category: 'Special acquisition',
                      codes: codes,
                      breeding: breeding,
                      eggPools: eggPools,
                      simulatorRegion: simulatorReward?.roamingRegion,
                      simulatorShopAreaId: simulatorPurchase
                          ? simulator?.areaId
                          : null,
                      raids: {
                        'Overworld': locations[DexAreasType.fixedOverworld]!,
                        'Gift': locations[DexAreasType.fixedGift]!,
                        'Roaming': locations[DexAreasType.fixedRoaming]!,
                        'Trade': locations[DexAreasType.fixedTrade]!,
                      },
                    ),
                ],
        ),
      ),
    );
  }

  Widget _buildLocationType({
    required String category,
    List<DexAreaSpecies>? locations,
    bool showRate = false,
    Map<String, List<DexAreaSpecies>>? raids,
    bool ranked = false,
    String? simulatorRegion,
    String? simulatorShopAreaId,
    List<PokemonCodeSource> codes = const [],
    List<DexSpecies> breeding = const [],
    List<WonderEggPool> eggPools = const [],
  }) {
    return Column(
      children: [
        Text(category, style: TextStyle(color: color)),
        SizedBox(height: 12),
        Column(
          spacing: 8,
          children: [
            if (locations != null)
              ...locations.map((location) {
                String title = '';
                if (location.pokemons != null) {
                  title =
                      'Lv. ${location.pokemons!.first.minLevel} - ${location.pokemons!.first.maxLevel}';
                }
                return _buildLocationRow(
                  title,
                  location.areaName,
                  areaId: location.areaId,
                  suffix: showRate ? location.probabilityLabel : null,
                );
              }),
            for (final code in codes) ...[
              if (code.moves.isNotEmpty)
                Text(
                  'Gift moves: ${code.moves.join(', ')}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: color, fontSize: 14),
                ),
              _buildSourceRow(
                key: ValueKey(('pokemon-code', code.code)),
                title: 'Code',
                onTap: () => context.push(codePath(code.code)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      code.code,
                      style: TextStyle(color: CustomThemeData.whiteColor),
                    ),
                    if (code.conditions.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          code.conditions.join('\n'),
                          style: TextStyle(
                            color: CustomThemeData.darkWhiteColor,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            for (final parent in breeding)
              _buildSourceRow(
                key: ValueKey(('pokemon-breeding', parent.id)),
                title: 'Breeding',
                name: 'From ${parent.name}',
                onTap: () => context.push('/pokemons/${parent.id}'),
              ),
            for (final pool in eggPools)
              _buildSourceRow(
                key: ValueKey(('pokemon-egg-pool', pool.id)),
                title: 'Egg Pool',
                name: pool.name,
                onTap: () => context.push('/egg-pools/${pool.id}'),
              ),
            if (simulatorRegion != null)
              _buildSourceRow(
                key: const ValueKey('pokemon-simulator-reward'),
                title: 'Roaming',
                name: '$simulatorRegion · Battle Simulator',
                onTap: () => context.push(battleSimulatorPath(rewards: true)),
              ),
            if (raids != null)
              for (final (index, group) in raids.entries.indexed)
                for (final location in group.value)
                  if (group.key == 'Gift' &&
                      simulatorShopAreaId != null &&
                      location.areaId == simulatorShopAreaId)
                    _buildLocationRow(
                      'BP Shop',
                      location.areaName,
                      path: battleSimulatorPath(rewards: true),
                    )
                  else
                    _buildLocationRow(
                      group.key,
                      location.areaName,
                      areaId: location.areaId,
                      path: ranked
                          ? raidLocationPath(
                              widget.data,
                              location.areaId,
                              location.areaName,
                              index + 1,
                              speciesId: location.pokemonIds?.firstOrNull,
                            )
                          : null,
                    ),
          ],
        ),
      ],
    );
  }

  Widget _buildSourceRow({
    required Key key,
    required String title,
    String? name,
    Widget? child,
    VoidCallback? onTap,
  }) => LabelledRow(
    key: key,
    label: title,
    content:
        child ??
        Text(name ?? '', style: TextStyle(color: CustomThemeData.whiteColor)),
    accent: color,
    onAccent: darkerColor,
    onTap: onTap,
  );

  Widget _buildLocationRow(
    String title,
    String area, {
    String? suffix,
    String? areaId,
    String? path,
  }) {
    final destination =
        path ??
        areaLocationPath(
          widget.data,
          id: areaId,
          name: area,
          section: AreaSection.pokemon,
        );
    final router = GoRouter.maybeOf(context);
    return LabelledRow.text(
      label: title,
      text: area,
      accent: color,
      onAccent: darkerColor,
      onTap: destination != null && router != null
          ? () => router.push(destination)
          : null,
      suffix: suffix,
      minHeight: 40,
    );
  }

  Widget _buildSection({required String title, required Widget child}) =>
      InfoSection(
        title: title,
        titleColor: darkerColor,
        background: CustomThemeData.blackColorShade1,
        child: child,
      );
}
