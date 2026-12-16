import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_trainers.dart';
import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/catalog_source.dart';

/// Groups rows of an area that share a label, a level cap and conditions.
/// The conditions are display lines, joined so that the key compares them.
typedef _GroupKey = (String label, int cap, String conditions);

_GroupKey _groupKey(String label, int cap, List<String> conditions) =>
    (label, cap, conditions.join('\n'));

/// Sections of an area page. [label] is shown on the section buttons.
enum AreaSection {
  /// Wild, gift, trade, static and raid Pokémon.
  pokemon('Pokémon'),

  /// Items on the ground, hidden, given, sold or dropped.
  items('Items'),

  /// Trainer battles.
  trainers('Trainers'),

  /// Move tutors.
  tutors('Tutors');

  /// Creates a section with its button label.
  const AreaSection(this.label);

  /// Label shown for this section.
  final String label;
}

/// A Pokémon that can be obtained in an area: wild, gift, trade, static or
/// raid.
class AreaEncounter {
  /// Creates an area encounter.
  const AreaEncounter(
    this.species, {
    this.minLevel,
    this.maxLevel,
    this.rate,
    this.fixedLevel,
    this.heldItem,
    this.requestedSpecies,
    this.levelRule,
    this.guaranteedShiny = false,
    this.notes = const [],
  });

  /// The species obtained.
  final DexSpecies species;

  /// Lowest level of a wild encounter.
  final int? minLevel;

  /// Highest level of a wild encounter.
  final int? maxLevel;

  /// Encounter rate, in percent, if known.
  final int? rate;

  /// Level of a gift, trade or static Pokémon.
  final int? fixedLevel;

  /// Item held by the Pokémon, if any.
  final DexItems? heldItem;

  /// Species the player must give in a trade.
  final DexSpecies? requestedSpecies;

  /// Special level rule from the source, if any.
  final String? levelRule;

  /// Whether the Pokémon is always shiny.
  final bool guaranteedShiny;

  /// Extra notes, such as gift moves or the ability.
  final List<String> notes;
}

/// Encounters of an area that share a method, a level cap and conditions.
class AreaEncounterGroup {
  /// Creates an encounter group.
  const AreaEncounterGroup(
    this.label,
    this.cap,
    this.encounters, {
    this.subtitle,
    this.raidStars,
    this.usesProgression = true,
    this.conditions = const [],
  });

  /// Title of the group, such as "Walking (Day)" or "Surfing".
  final String label;

  /// Short explanation of the method, if any.
  final String? subtitle;

  /// Level cap ID from which the group is available.
  final int cap;

  /// Star level, for raid groups.
  final int? raidStars;

  /// The encounters of the group.
  final List<AreaEncounter> encounters;

  /// Whether the group is split by level cap.
  final bool usesProgression;

  /// Conditions of the group, as short labels.
  final List<String> conditions;
}

/// An item that can be obtained in an area.
class AreaItemEntry {
  /// Creates an area item.
  const AreaItemEntry(
    this.item,
    this.quantity, {
    this.quantityOptions = const [],
    this.price,
    this.probabilities = const [],
  });

  /// The item.
  final DexItems item;

  /// Quantity received.
  final int quantity;

  /// Possible quantities, when the source gives several.
  final List<int> quantityOptions;

  /// Price, for items that are bought.
  final MoneyCost? price;

  /// Drop probabilities in percent, for raid drops.
  final List<int> probabilities;

  /// The possible quantities as text, such as "×1 / ×3", or `null` when there
  /// is only one.
  String? get quantityText => quantityOptions.length > 1
      ? quantityOptions.map((q) => '×$q').join(' / ')
      : null;
}

/// Items of an area that share a method, a level cap and conditions.
class AreaItemGroup {
  /// Creates an item group.
  const AreaItemGroup(
    this.label,
    this.cap,
    this.items, {
    this.bosses = const [],
    this.raidStars,
    this.conditions = const [],
  });

  /// Title of the group, such as "On ground" or "Shop".
  final String label;

  /// Level cap ID from which the group is available.
  final int cap;

  /// Star level, for raid drops.
  final int? raidStars;

  /// The items of the group.
  final List<AreaItemEntry> items;

  /// Raid bosses that drop these items.
  final List<DexSpecies> bosses;

  /// Conditions of the group, as short labels.
  final List<String> conditions;
}

/// A move taught by a tutor in an area.
class AreaTutorEntry {
  /// Creates a tutor entry.
  const AreaTutorEntry(this.move, this.cap, {this.conditions = const []});

  /// The move taught.
  final DexMoves move;

  /// Level cap ID from which the tutor is available.
  final int cap;

  /// Conditions of the tutor, as short labels.
  final List<String> conditions;
}

/// A visible trainer of an area, with the stage of its first battle.
class AreaTrainerEntry {
  /// Creates a trainer entry.
  const AreaTrainerEntry(this.trainer, this.cap);

  /// The trainer.
  final DexTrainers trainer;

  /// Level cap ID from which the trainer can be fought.
  final int cap;
}

/// Everything that can be found in one area, for the current modes.
class AreaEntry {
  /// Creates an area entry.
  const AreaEntry({
    required this.index,
    required this.area,
    required this.pokemon,
    required this.items,
    required this.tutors,
    required this.trainers,
  });

  /// Index of the area in [DexData.areas].
  ///
  /// Names are not unique (the ROM contains five Pokemon League rooms).
  final int index;

  /// The area.
  final DexAreas area;

  /// Pokémon groups of the area.
  final List<AreaEncounterGroup> pokemon;

  /// Item groups of the area.
  final List<AreaItemGroup> items;

  /// Tutor moves of the area.
  final List<AreaTutorEntry> tutors;

  /// Visible trainers of the area, used for counts and progression.
  final List<AreaTrainerEntry> trainers;

  /// Number of distinct species in the area.
  int get pokemonCount => {
    for (final group in pokemon)
      for (final e in group.encounters) e.species.id,
  }.length;

  /// Number of distinct items in the area.
  int get itemCount => {
    for (final group in items)
      for (final e in group.items) e.item.id,
  }.length;

  /// Number of distinct tutor moves in the area.
  int get tutorCount => tutors.map((t) => t.move.id).toSet().length;

  /// Whether the content of the area unlocks at more than one level cap.
  ///
  /// A single phase applies to the whole area, rather than unlocking a later
  /// part of its content. Only displayed content contributes to this comparison.
  bool get hasProgression =>
      {
        for (final group in pokemon) group.cap,
        for (final group in items) group.cap,
        for (final row in tutors) row.cap,
        for (final row in trainers) row.cap,
      }.length >
      1;

  /// The lowest level cap ID of the displayed content, or 0 when the area is
  /// empty.
  int get firstCap {
    final caps = [
      for (final group in pokemon) group.cap,
      for (final group in items) group.cap,
      for (final row in tutors) row.cap,
      for (final row in trainers) row.cap,
    ];
    return caps.isEmpty ? 0 : caps.reduce((a, b) => a < b ? a : b);
  }

  /// Whether [cap] unlocks after the first content of the area.
  bool isLaterCap(int cap) => cap > firstCap;

  /// The sections that have content, in page order.
  List<AreaSection> get sections => [
    if (pokemon.isNotEmpty) AreaSection.pokemon,
    if (items.isNotEmpty) AreaSection.items,
    if (trainers.isNotEmpty) AreaSection.trainers,
    if (tutors.isNotEmpty) AreaSection.tutors,
  ];
}

/// A navigation tile. Its maps retain their own IDs, content and deep links.
class AreaDestination {
  /// Creates a navigation tile.
  const AreaDestination({
    required this.id,
    required this.name,
    required this.areas,
    this.labels = const {},
    this.aliases = const {},
    this.isGroup = false,
  });

  /// Group ID, or area ID for a single area.
  final String id;

  /// Name of the tile.
  final String name;

  /// Areas of the tile, such as the floors of a building.
  final List<AreaEntry> areas;

  /// Button label of each area, keyed by area ID.
  final Map<String, String> labels;

  /// Areas shown under another area of the group, keyed by alias ID.
  final Map<String, String> aliases;

  /// Whether the tile groups several areas.
  final bool isGroup;

  /// Index of the first area of the tile in [DexData.areas].
  int get index => areas.first.index;

  /// The sum of each displayed sub-zone's unique species count.
  int get pokemonCount =>
      areas.fold(0, (count, area) => count + area.pokemonCount);

  /// Returns the button label of [entry]: its explicit label, its name without
  /// the group name, or "Hall".
  String labelFor(AreaEntry entry) {
    final explicit = labels[entry.area.id];
    if (explicit != null) return explicit;
    final short = entry.area.name.replaceFirst(name, '').trim();
    return short.isEmpty ? 'Hall' : short;
  }

  Iterable<String> get searchNames sync* {
    yield name;
    for (final entry in areas) {
      yield entry.area.name;
      yield labelFor(entry);
    }
  }

  /// Whether [query] (lowercase) is contained in the tile name or one of its
  /// area names.
  bool matches(String query) =>
      searchNames.any((name) => name.toLowerCase().contains(query));
}

/// Display-only references to ROM-derived progression stages.
class AreaChapterCap {
  /// Creates a chapter cap.
  const AreaChapterCap({required this.title, required this.stageId});

  /// Creates a chapter cap from its catalog JSON.
  factory AreaChapterCap.fromJson(JsonMap row) => AreaChapterCap(
    title: row['title'] as String,
    stageId: row['stageId'] as int,
  );

  /// Title shown in the area list, such as "Pre-Brock".
  final String title;

  /// Progression stage ID of the cap.
  final int stageId;

  /// A JSON representation of this cap.
  JsonMap toJson() => {'title': title, 'stageId': stageId};
}

/// A chapter of the area list: the level cap that starts before an area.
class AreaChapter {
  /// Creates a chapter.
  const AreaChapter({
    required this.id,
    required this.beforeAreaId,
    required this.cap,
    this.additionalCaps = const [],
  });

  /// Creates a chapter from its catalog JSON.
  factory AreaChapter.fromJson(JsonMap row) => AreaChapter(
    id: row['id'] as String,
    beforeAreaId: row['beforeAreaId'] as String,
    cap: AreaChapterCap.fromJson(row),
    additionalCaps: [
      for (final cap in jsonObjects(row['additionalCaps']))
        AreaChapterCap.fromJson(cap),
    ],
  );

  /// Unique chapter ID.
  final String id;

  /// ID of the first area of the chapter.
  final String beforeAreaId;

  /// Level cap of the chapter.
  final AreaChapterCap cap;

  /// Further level caps reached within the chapter.
  final List<AreaChapterCap> additionalCaps;

  /// A JSON representation of this chapter.
  JsonMap toJson() => {
    'id': id,
    'beforeAreaId': beforeAreaId,
    ...cap.toJson(),
    'additionalCaps': additionalCaps.map((cap) => cap.toJson()).toList(),
  };
}

/// Data needed by the area list. The index still points into the full catalog.
class AreaListEntry {
  /// Creates an area list entry.
  const AreaListEntry({
    required this.id,
    required this.name,
    required this.index,
    required this.pokemonCount,
    required this.searchNames,
    required this.chapter,
    this.subAreaLabels = const [],
    this.contentLabels = const [],
  });

  /// Destination ID and name.
  final String id, name;

  /// Index of the first area in [DexData.areas], and number of species.
  final int index, pokemonCount;

  /// Lowercase names matched by the search.
  final List<String> searchNames;

  /// Chapter that starts at this entry, if any.
  final AreaChapter? chapter;

  /// Button labels of the grouped areas.
  final List<String> subAreaLabels;

  /// Labels of the sections that have content.
  final List<String> contentLabels;
}

/// The area list shown on the areas page, for one combination of modes.
class AreaList {
  /// Creates an area list.
  const AreaList({
    required this.entries,
    required this.caps,
    required this.mode,
  });

  /// The entries, in game order.
  final List<AreaListEntry> entries;

  /// The level caps of the catalog.
  final List<DexCaps> caps;

  /// The mode the list was built for.
  final GameMode mode;

  /// Returns the entries that match [query], case-insensitive. An empty query
  /// returns every entry.
  List<AreaListEntry> search(String? query) {
    final text = (query ?? '').trim().toLowerCase();
    if (text.isEmpty) return entries;
    return entries
        .where((entry) => entry.searchNames.any((name) => name.contains(text)))
        .toList();
  }
}

/// All ordering and identifiers come from the export; chapters do not filter content.
class AreaCatalog {
  static const _view = ViewKey<AreaCatalog>('areas');

  AreaCatalog._(this.data, this.mode, this.randomizer);

  /// The catalog.
  final DexData data;

  /// The game mode whose rules apply.
  final GameMode mode;
  late final _trainers = {
    for (final trainer in data.trainers) trainer.id: trainer,
  };
  final _entriesByIndex = <int, AreaEntry>{};

  /// Every area entry, in catalog order.
  late final List<AreaEntry> entries = List.unmodifiable([
    for (var i = 0; i < data.areas.length; i++) _entry(i),
  ]);

  /// Navigation tiles of the areas that have content, in game order.
  late final List<AreaDestination> destinations = List.unmodifiable(
    _destinations(),
  );
  late final _areaIndices = {
    for (final (index, area) in data.areas.indexed) area.id: index,
  };
  late final _groupsByArea = {
    for (final group in data.source.areaGroups)
      for (final id in jsonStrings(group['areaIds'])) id: group,
  };
  final _destinationByIndex = <int, AreaDestination?>{};
  final _groupDestinations = <String, AreaDestination?>{};
  late final _chapterByDestination = _bindChapters();
  final _itemLocations = <int, Map<DexAreasType, List<DexAreaItem>>>{};

  /// Returns the cached area catalog of [data] for the given modes, building it
  /// on first use.
  factory AreaCatalog.fromData(
    DexData data, {
    GameMode mode = GameMode.normal,
  }) {
    final randomizer = SaveRandomizer.current(data);
    return data.views.of(_view, () => AreaCatalog._(data, mode, randomizer), (
      mode,
      randomizer?.signature,
    ));
  }

  /// The randomizers of the imported save, or `null`. They change the
  /// species of wild encounters.
  final SaveRandomizer? randomizer;

  AreaEntry _entry(int index) => _entriesByIndex.putIfAbsent(
    index,
    () => _build(index, data.areas[index]),
  );

  /// Returns the entry of the area at [index], or `null` when out of range.
  AreaEntry? entryForIndex(int index) =>
      index >= 0 && index < data.areas.length ? _entry(index) : null;

  /// Returns the navigation tile that contains the area at [index], or `null`
  /// when it is out of range or has no content.
  AreaDestination? destinationForIndex(int index) {
    if (index < 0 || index >= data.areas.length) return null;
    return _destinationByIndex.putIfAbsent(index, () {
      final area = data.areas[index];
      final group = _groupsByArea[area.id];
      if (group != null) {
        return _groupDestinations.putIfAbsent(
          group['id'] as String,
          () => _group(group),
        );
      }
      final entry = _entry(index);
      if (entry.sections.isEmpty) return null;
      return AreaDestination(id: area.id, name: area.name, areas: [entry]);
    });
  }

  /// Returns the chapter that starts at [destination], if any.
  AreaChapter? chapterFor(AreaDestination destination) =>
      _chapterByDestination[destination.id];

  /// The data of the area list, derived from [destinations] and their chapters.
  late final AreaList areaList = AreaList(
    caps: data.caps,
    mode: mode,
    entries: List.unmodifiable([
      for (final destination in destinations)
        AreaListEntry(
          id: destination.id,
          name: destination.name,
          index: destination.index,
          pokemonCount: destination.pokemonCount,
          searchNames: destination.searchNames
              .map((name) => name.toLowerCase())
              .toSet()
              .toList(),
          chapter: chapterFor(destination),
          subAreaLabels: destination.isGroup
              ? [
                  for (final area in destination.areas)
                    destination.labelFor(area),
                ]
              : const [],
          contentLabels: destination.isGroup
              ? const []
              : [
                  for (final section in destination.areas.first.sections)
                    if (section != AreaSection.pokemon) section.label,
                ],
        ),
    ]),
  );

  Map<String, AreaChapter> _bindChapters() {
    final definitions = data.source.areaChapters;
    final byDestination = <String, AreaChapter>{};
    final anchors = <(int, int, AreaChapter)>[];
    for (var i = 0; i < definitions.length; i++) {
      final chapter = AreaChapter.fromJson(definitions[i]);
      final raw = _areaIndices[chapter.beforeAreaId];
      if (raw == null) continue;
      // A hidden anchor still starts its chapter before the next visible tile.
      // An anchor inside a display group resolves to that group's first tile.
      anchors.add((destinationForIndex(raw)?.index ?? raw, i, chapter));
    }
    anchors.sort(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    );
    for (final destination in destinations) {
      AreaChapter? active;
      for (final anchor in anchors) {
        if (anchor.$1 > destination.index) break;
        active = anchor.$3;
      }
      if (active != null) byDestination[destination.id] = active;
    }
    return byDestination;
  }

  /// Returns the tiles whose names contain [query], case-insensitive.
  List<AreaDestination> searchDestinations(String? query) {
    final text = (query ?? '').trim().toLowerCase();
    return destinations.where((e) => e.matches(text)).toList();
  }

  List<AreaDestination> _destinations() {
    final seen = <String>{};
    return [
      for (var index = 0; index < data.areas.length; index++)
        if (destinationForIndex(index) case final destination?)
          if (!destination.isGroup || seen.add(destination.id)) destination,
    ];
  }

  AreaDestination? _group(JsonMap group) {
    final aliases =
        (group['areaAliases'] as Map?)?.cast<String, String>() ?? const {};
    final members = <AreaEntry>[];
    for (final id in jsonStrings(group['areaIds'])) {
      final index = _areaIndices[id];
      if (index == null || aliases.containsKey(id)) continue;
      final entry = _entry(index);
      if (entry.sections.isNotEmpty) members.add(entry);
    }
    return members.isEmpty
        ? null
        : AreaDestination(
            id: group['id'] as String,
            name: group['name'] as String,
            areas: List.unmodifiable(members),
            isGroup: true,
            aliases: aliases,
            labels:
                (group['areaLabels'] as Map?)?.cast<String, String>() ??
                const {},
          );
  }

  late final _rules = GameRules(data, mode: mode);
  late final _display = AcquisitionDisplay(data);

  /// Returns the areas with content whose name contains [query],
  /// case-insensitive.
  List<AreaEntry> search(String? query) {
    final name = (query ?? '').trim().toLowerCase();
    return entries
        .where(
          (e) =>
              e.sections.isNotEmpty && e.area.name.toLowerCase().contains(name),
        )
        .toList();
  }

  /// Returns the index of the only area named [name], or `null` when none or
  /// several areas have that name.
  ///
  /// A name-only link must never silently open the wrong League room.
  static int? uniqueAreaIndex(DexData data, String name) {
    int? found;
    for (var i = 0; i < data.areas.length; i++) {
      if (data.areas[i].name != name) continue;
      if (found != null) return null;
      found = i;
    }
    return found;
  }

  /// A cap is the next Pre-boss phase; entering it follows the previous boss.
  /// Phase zero is available from the start and has no After marker.
  String? unlockAfter(int cap) {
    if (cap <= 0) return null;
    for (final previous in data.caps) {
      if (previous.id == cap - 1) return previous.name;
    }
    return null;
  }

  /// Whether the locations of item [id] are already cached.
  bool hasCachedItemLocations(int id) => _itemLocations.containsKey(id);

  /// Returns the locations of item [id] for the current modes, cached per item.
  Map<DexAreasType, List<DexAreaItem>> itemLocations(int id) => _itemLocations
      .putIfAbsent(id, () => data.whereToFindItems(id, mode: mode));

  Iterable<Acquisition> _acquisitions(String areaId, AcquisitionKind kind) =>
      data.source
          .acquisitionsAt(areaId)
          .where(
            (r) =>
                r.kind == kind &&
                !const {
                  'roaming',
                  'carePackage',
                  'codeReward',
                  'mysteryGift',
                }.contains(r.method) &&
                r.code == null,
          );

  List<AreaItemGroup> _nativeItems(String areaId) {
    final source = data.source;
    final buckets = <_GroupKey, List<AreaItemEntry>>{};
    final metadata = <_GroupKey, (String, int, List<String>)>{};
    final shops = <(int, String), (int, MoneyCost?)>{};
    for (final row in _acquisitions(areaId, AcquisitionKind.item)) {
      final item = data.items[row.itemId];
      if (item == null) continue;
      final quantities = <_GroupKey, Set<int>>{};
      for (final variant in _rules.alternatives(row.availability)) {
        final cap = source.firstStage(Availability([variant]));
        final prices = _display.costs(row, variant);
        final price = prices.isEmpty ? null : prices.first;
        if (_display.isPurchase(row, variant)) {
          final key = (item.id, price?.text ?? '');
          if (!shops.containsKey(key) || cap < shops[key]!.$1) {
            shops[key] = (cap, price);
          }
          continue;
        }
        final label = row.method == 'hidden'
            ? 'Hidden'
            : row.method == 'ground' || row.method == 'interaction'
            ? 'On ground'
            : variant.requirements.any((r) => r is TrainerDefeatedRequirement)
            ? 'Battle Reward'
            : 'Gift';
        final conditions = _display.conditions(row, variant);
        final key = _groupKey(label, cap, conditions);
        metadata[key] = (label, cap, conditions);
        (quantities[key] ??= {}).add(variant.quantity ?? row.quantity ?? 1);
      }
      for (final entry in quantities.entries) {
        final values = entry.value.toList()..sort();
        (buckets[entry.key] ??= []).add(
          AreaItemEntry(
            item,
            values.first,
            quantityOptions: List.unmodifiable(values),
          ),
        );
      }
    }
    for (final shop in shops.entries) {
      final key = _groupKey('Shop', shop.value.$1, const []);
      metadata[key] = ('Shop', shop.value.$1, const []);
      (buckets[key] ??= []).add(
        AreaItemEntry(data.items[shop.key.$1]!, 1, price: shop.value.$2),
      );
    }
    const labels = ['On ground', 'Hidden', 'Gift', 'Battle Reward', 'Shop'];
    final keys = buckets.keys.toList()
      ..sort((a, b) {
        final x = metadata[a]!, y = metadata[b]!;
        final label = labels.indexOf(x.$1).compareTo(labels.indexOf(y.$1));
        if (label != 0) return label;
        final cap = x.$2.compareTo(y.$2);
        return cap != 0
            ? cap
            : (x.$3.isEmpty ? 0 : 1).compareTo(y.$3.isEmpty ? 0 : 1);
      });
    return [
      for (final key in keys)
        AreaItemGroup(
          metadata[key]!.$1,
          metadata[key]!.$2,
          List.unmodifiable(buckets[key]!),
          conditions: metadata[key]!.$3,
        ),
    ];
  }

  /// The species of a gift, static, trade, roaming or purchased Pokémon
  /// [row], after the species randomizer of the imported save.
  int? _acquiredSpeciesId(Acquisition row) {
    final id = row.speciesId;
    final random = randomizer;
    if (id == null || random == null) return id;
    return random.speciesId(id);
  }

  List<AreaEncounterGroup> _nativePokemon(String areaId) {
    final buckets = <_GroupKey, List<AreaEncounter>>{};
    final seen = <_GroupKey, Set<Object>>{};
    final metadata = <_GroupKey, (String, int, List<String>)>{};
    for (final row in _acquisitions(areaId, AcquisitionKind.pokemon)) {
      final species = data.species[_acquiredSpeciesId(row)];
      if (species == null) continue;
      for (final variant in _rules.alternatives(row.availability)) {
        final cap = data.source.firstStage(Availability([variant]));
        final isPurchase =
            row.method == 'purchase' ||
            (row.method == 'gift' && _display.costs(row, variant).isNotEmpty);
        final label = isPurchase
            ? 'Purchase'
            : switch (row.method) {
                'static' => 'Interact',
                'trade' => 'Trade',
                'roaming' => 'Roaming',
                'egg' => 'Egg',
                _ => 'Gift',
              };
        final conditions = _display.conditions(row, variant);
        final key = _groupKey(label, cap, conditions);
        metadata[key] = (label, cap, conditions);
        final encounter = AreaEncounter(
          species,
          fixedLevel: row.level,
          heldItem: data.items[row.heldItemId],
          requestedSpecies: data.species[row.requestedSpeciesId],
          levelRule: row.levelRule,
          guaranteedShiny:
              variant.shiny == true ||
              row.shiny ||
              row.pokemon?['shiny'] == true,
          notes: _display.pokemonNotes(row),
        );
        final identity = (
          species.id,
          encounter.fixedLevel,
          encounter.heldItem?.id,
          encounter.requestedSpecies?.id,
          encounter.guaranteedShiny,
          encounter.notes.join('\n'),
        );
        if ((seen[key] ??= {}).add(identity)) {
          (buckets[key] ??= []).add(encounter);
        }
      }
    }
    const subtitles = {
      'Interact': 'Interact to initiate a battle...',
      'Gift': 'Given by a non-playable character...',
      'Purchase': 'Buy a Pokémon...',
      'Egg': 'Receive a Pokémon Egg...',
      'Roaming': 'Roaming in route, grass, cave...',
      'Trade': 'Trade a Pokémon with a non-playable character...',
    };
    const order = ['Interact', 'Gift', 'Purchase', 'Egg', 'Roaming', 'Trade'];
    final keys = buckets.keys.toList()
      ..sort(
        (a, b) => order
            .indexOf(metadata[a]!.$1)
            .compareTo(order.indexOf(metadata[b]!.$1)),
      );
    return [
      for (final key in keys)
        AreaEncounterGroup(
          metadata[key]!.$1,
          metadata[key]!.$2,
          List.unmodifiable(buckets[key]!),
          subtitle: subtitles[metadata[key]!.$1],
          conditions: metadata[key]!.$3,
        ),
    ];
  }

  void _nativeRaids(
    String areaId,
    List<AreaEncounterGroup> pokemon,
    List<AreaItemGroup> items,
  ) {
    for (final raid in data.source.raidsAt(areaId)) {
      final cap = raid.minimumStageId;
      final stars = raid.stars;
      final label = 'Raid Dens ($stars-star)';
      final encounters = <int, AreaEncounter>{};
      final tables = <String, (List<RaidDrop>, List<DexSpecies>)>{};
      for (final boss in raid.pokemon) {
        // The raid boss is created like any Pokémon: the randomizer applies
        // (checked in game: Nidoran-M of Route 3 became Sinistcha).
        final id = boss.speciesId;
        final species = data.species[randomizer?.speciesId(id) ?? id];
        if (species == null) continue;
        encounters[species.id] = AreaEncounter(species);
        final loot = boss.loot
            .where((drop) => data.items.containsKey(drop.itemId))
            .toList();
        if (loot.isEmpty) continue;
        final table = tables.putIfAbsent(
          [for (final drop in loot) '${drop.itemId}:${drop.probabilityPercent}']
              .join(','),
          () => (loot, <DexSpecies>[]),
        );
        if (!table.$2.contains(species)) table.$2.add(species);
      }
      if (encounters.isNotEmpty) {
        pokemon.add(
          AreaEncounterGroup(
            label,
            cap,
            List.unmodifiable(encounters.values),
            raidStars: stars,
          ),
        );
      }
      for (final table in tables.values) {
        final probabilities = <int, List<int>>{};
        for (final loot in table.$1) {
          (probabilities[loot.itemId] ??= []).add(loot.probabilityPercent);
        }
        items.add(
          AreaItemGroup(
            label,
            cap,
            [
              for (final loot in probabilities.entries)
                AreaItemEntry(
                  data.items[loot.key]!,
                  1,
                  probabilities: List.unmodifiable(loot.value),
                ),
            ],
            bosses: List.unmodifiable(table.$2),
            raidStars: stars,
          ),
        );
      }
    }
  }

  List<AreaTutorEntry> _nativeTutors(String areaId) {
    final entries = <(int, _GroupKey), AreaTutorEntry>{};
    for (final row in _acquisitions(
      areaId,
      AcquisitionKind.move,
    ).where((r) => r.method == 'tutor')) {
      final id = row.moveId!;
      final move = data.moves[id];
      if (move == null || !_rules.tutorAvailable(id)) continue;
      for (final variant in _rules.alternatives(row.availability)) {
        final cap = data.source.firstStage(Availability([variant]));
        final conditions = _display.conditions(row, variant);
        entries[(id, _groupKey('', cap, conditions))] = AreaTutorEntry(
          move,
          cap,
          conditions: conditions,
        );
      }
    }
    return entries.values.toList();
  }

  AreaEntry _build(int index, DexAreas area) {
    final pokemon = <AreaEncounterGroup>[];
    void wild(String label, List<DexAreaWilds> groups, {String? subtitle}) {
      for (final group in groups) {
        final merged = <(int, int, int), AreaEncounter>{};
        for (final slot in group.pokemons) {
          if (slot.species == 0) continue;
          final speciesId = randomizer?.speciesId(slot.species) ?? slot.species;
          final species = data.species[speciesId];
          if (species == null) continue;
          final key = (speciesId, slot.minLevel, slot.maxLevel);
          final rate = slot.probabilityPercent;
          final previous = merged[key];
          merged[key] = AreaEncounter(
            species,
            minLevel: slot.minLevel,
            maxLevel: slot.maxLevel,
            rate: previous == null
                ? rate
                : (previous.rate == null || rate == null
                      ? null
                      : previous.rate! + rate),
          );
        }
        if (merged.isNotEmpty) {
          pokemon.add(
            AreaEncounterGroup(
              label,
              0,
              List.unmodifiable(merged.values),
              subtitle: subtitle,
              usesProgression: false,
            ),
          );
        }
      }
    }

    wild(
      'Walking (Day)',
      area.wildOf(DexAreasType.wildDay),
      subtitle: 'Walking in route, grass, cave during the day...',
    );
    wild(
      'Walking (Night)',
      area.wildOf(DexAreasType.wildNight),
      subtitle: 'Walking in route, grass, cave during the night...',
    );
    wild(
      'Surfing',
      area.wildOf(DexAreasType.wildSurf),
      subtitle: 'Surfing on a water surface...',
    );
    wild(
      'Fishing (Old Rod)',
      area.wildOf(DexAreasType.wildOldRod),
      subtitle: 'Fishing using Old Rod...',
    );
    wild(
      'Fishing (Good Rod)',
      area.wildOf(DexAreasType.wildGoodRod),
      subtitle: 'Fishing using Good Rod...',
    );
    wild(
      'Fishing (Super Rod)',
      area.wildOf(DexAreasType.wildSuperRod),
      subtitle: 'Fishing using Super Rod...',
    );
    wild(
      'Rock Smash',
      area.wildOf(DexAreasType.wildSmash),
      subtitle: 'Smashing rocks...',
    );

    final items = <AreaItemGroup>[];
    items.addAll(_nativeItems(area.id));

    // Care packages remain in DexData for cheats/item information, but are
    // deliberately omitted from Areas and its available-section buttons.

    _nativeRaids(area.id, pokemon, items);

    pokemon.addAll(_nativePokemon(area.id));

    final tutors = <AreaTutorEntry>[];
    tutors.addAll(_nativeTutors(area.id));

    final trainers = <AreaTrainerEntry>[];
    final seenTrainers = <int>{};
    final visibleTrainers = <int>{
      for (final battle in data.source.battlesAt(area.id))
        for (final v in battle.availability.alternatives.where(
          (v) => _rules.matches(v.requirements),
        )) ...[battle.trainerId, ...v.opponentTrainerIds],
    };
    for (final group
        in (area.trainers.toList()..sort((a, b) => a.cap.compareTo(b.cap)))) {
      for (final id in group.trainerIds) {
        final trainer = _trainers[id];
        if (trainer != null &&
            visibleTrainers.contains(id) &&
            seenTrainers.add(id)) {
          trainers.add(AreaTrainerEntry(trainer, group.cap));
        }
      }
    }
    tutors.sort((a, b) {
      final cap = a.cap.compareTo(b.cap);
      return cap != 0
          ? cap
          : (a.conditions.isEmpty ? 0 : 1).compareTo(
              b.conditions.isEmpty ? 0 : 1,
            );
    });
    return AreaEntry(
      index: index,
      area: area,
      pokemon: List.unmodifiable(pokemon),
      items: List.unmodifiable(items),
      tutors: List.unmodifiable(tutors),
      trainers: List.unmodifiable(trainers),
    );
  }
}
