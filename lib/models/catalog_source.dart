import 'dart:typed_data';

import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/models/stat.dart';

/// A decoded JSON object of the catalog.
typedef JsonMap = Map<String, dynamic>;

/// Copies [value] into a new JSON object. Throws a [TypeError] if it is not a
/// map.
JsonMap jsonObject(dynamic value) => Map<String, dynamic>.from(value as Map);

/// Casts [value] to a list of JSON objects. `null` gives an empty list.
List<JsonMap> jsonObjects(dynamic value) =>
    (value as List? ?? const []).map(jsonObject).toList(growable: false);

/// Casts [value] to a list of integers. `null` gives an empty list.
List<int> jsonInts(dynamic value) =>
    (value as List? ?? const []).cast<num>().map((v) => v.toInt()).toList();

/// Casts [value] to a list of strings. `null` gives an empty list.
List<String> jsonStrings(dynamic value) =>
    (value as List? ?? const []).cast<String>();

/// Unknown trainer IVs/EVs are an empty list, never assumed zero values.
/// Missing stats remain an error unless the source explicitly marks them so.
List<int> sourceStats(dynamic value, {bool allowMissing = false}) {
  if (value == null && allowMissing) return const <int>[];
  if (value is! Map) {
    throw const FormatException('Missing named Pokémon stats.');
  }
  final row = jsonObject(value);
  if (statNames.any((name) => row[name] is! num)) {
    throw const FormatException('Missing named Pokémon stats.');
  }
  return [for (final name in statNames) (row[name] as num).toInt()];
}

/// The validated data.json payload. The display models are built from it,
/// and the screens read the data those models do not hold from here.
class CatalogSource {
  /// Layout version of data.json that this app reads: `SCHEMA_VERSION` in
  /// the exporter's `config.py`.
  static const schemaVersion = 5;

  /// Wraps and validates a catalog and its [sprites].
  ///
  /// Throws a [FormatException] when the schema version is not
  /// [schemaVersion], a required
  /// collection or value is missing (publication number, Hardcore
  /// restrictions, Trainer Dex, chapters, sprite colors, held items), a
  /// sprite is not a PNG image of [sprites], or references between records
  /// (areas, chapters, groups, trainers, species aliases, battle sequences,
  /// Care Packages, Battle Simulator) are invalid or cyclic.
  ///
  /// The SHA-256 of [sprites] is checked when the catalog is downloaded, not
  /// here: only its size is compared with `assets.spritePack`.
  CatalogSource(this.json, this.sprites) : isPartial = false {
    _validate();
  }

  /// A catalog that only names [speciesNames], by species ID, for the partial
  /// catalog of the startup page cache. Every other collection is empty.
  ///
  /// It is built by the app from a validated catalog, so it is not checked
  /// again and has no Care Packages or Battle Simulator.
  CatalogSource.partial(Map<int, String> speciesNames)
    : json = {
        'schemaVersion': schemaVersion,
        'catalogVersion': 0,
        'romVersion': '',
        for (final key in [
          'moves',
          'items',
          'abilities',
          'types',
          'natures',
          'eggGroups',
          'damageCategories',
          'machines',
          'trainers',
          'codes',
        ])
          key: <String, dynamic>{},
        'species': {
          for (final entry in speciesNames.entries)
            '${entry.key}': {
              'id': entry.key,
              'name': entry.value,
              'wildHeldItems': <dynamic>[],
            },
        },
        'restrictions': {
          'abilities': {
            'replacements': <String, dynamic>{},
            'speciesOverrides': <String, dynamic>{},
          },
          'moveLearning': {
            'bannedMoveIds': <dynamic>[],
            'restrictedMoveRules': <dynamic>[],
          },
        },
        'trainerDex': {'entries': <dynamic>[]},
        'assets': <String, dynamic>{},
        'progression': {'stages': <dynamic>[], 'milestones': <dynamic>[]},
        'raidRules': {'hallOfFameBadges': 0, 'tiers': <dynamic>[]},
        for (final key in [
          'areas',
          'areaOrder',
          'areaGroups',
          'acquisitions',
          'encounters',
          'raids',
          'battles',
          'formChanges',
          'areaChapters',
        ])
          key: <dynamic>[],
      },
      sprites = SpritePack.empty,
      isPartial = true {
    areas = const {};
  }

  /// Integer values that every species row must have.
  static const _speciesInts = [
    'ancestorSpeciesId',
    'catchRate',
    'baseXp',
    'eggCycles',
    'baseHappiness',
  ];

  void _validate() {
    if (json['schemaVersion'] != schemaVersion) {
      throw FormatException('Unsupported schema: ${json['schemaVersion']}');
    }
    for (final key in [
      'species',
      'moves',
      'items',
      'abilities',
      'types',
      'natures',
      'eggGroups',
      'damageCategories',
      'machines',
      'trainers',
      'assets',
      'progression',
      'codes',
      'raidRules',
    ]) {
      if (json[key] is! Map) throw FormatException('Missing catalog map: $key');
    }
    for (final key in [
      'areas',
      'areaOrder',
      'areaGroups',
      'acquisitions',
      'encounters',
      'raids',
      'battles',
      'formChanges',
    ]) {
      if (json[key] is! List) {
        throw FormatException('Missing catalog list: $key');
      }
    }
    if (json['romVersion'] is! String) {
      throw const FormatException('Missing catalog value: romVersion');
    }
    final version = json['catalogVersion'];
    if (version is! int || version < 0) {
      throw const FormatException('Missing catalog value: catalogVersion');
    }
    _checkRestrictions();
    for (final row in jsonObject(json['species']).values) {
      if (row is! Map || row['wildHeldItems'] is! List) {
        throw const FormatException('Missing species held items.');
      }
      for (final key in _speciesInts) {
        if (row[key] is! int) {
          throw FormatException('Missing species value: $key');
        }
      }
    }
    for (final row in jsonObject(json['moves']).values) {
      if (row is! Map || row['secondaryEffectChance'] is! int) {
        throw const FormatException('Missing move effect chance.');
      }
    }
    if (json['raidRules']['hallOfFameBadges'] is! int ||
        json['raidRules']['tiers'] is! List) {
      throw const FormatException('Invalid raid rules.');
    }
    _checkSprites(json['assets'] as Map);
    _readAvailabilities(json);
    areas = {
      for (final row in jsonObjects(json['areas'])) row['id'] as String: row,
    };
    final order = areaOrder;
    if (areas.length != (json['areas'] as List).length ||
        order.length != areas.length ||
        order.toSet().length != order.length ||
        !areas.keys.toSet().containsAll(order)) {
      throw const FormatException('Invalid area order.');
    }
    final grouped = <String>{};
    final dex = json['trainerDex'];
    if (dex is! Map || dex['entries'] is! List) {
      throw const FormatException('Invalid trainer dex order.');
    }
    final identities = <(String, int)>{};
    final validStages = stages.map((s) => s['id']).toSet();
    var previous = -1;
    for (final row in jsonObjects(dex['entries'])) {
      final area = row['areaId'],
          trainer = row['trainerId'],
          stage = row['stageId'];
      if (area is! String ||
          trainer is! int ||
          stage is! int ||
          !areas.containsKey(area) ||
          !(json['trainers'] as Map).containsKey('$trainer') ||
          !validStages.contains(stage) ||
          stage < previous ||
          !identities.add((area, trainer)) ||
          ![
            'standard',
            'puzzle',
            'optionalPlus',
            'optional',
          ].contains(row['classification'])) {
        throw const FormatException('Invalid trainer dex entry.');
      }
      previous = stage;
    }
    if (json['areaChapters'] is! List) {
      throw const FormatException('Invalid area chapters.');
    }
    final chapterIds = <String>{};
    final stageIds = stages.map((s) => s['id']).toSet();
    var previousChapter = -1;
    for (final chapter in areaChapters) {
      if (chapter['id'] is! String ||
          (chapter['id'] as String).trim().isEmpty ||
          !chapterIds.add(chapter['id'] as String) ||
          !areas.containsKey(chapter['beforeAreaId'])) {
        throw const FormatException('Invalid area chapter identity or anchor.');
      }
      final position = order.indexOf(chapter['beforeAreaId'] as String);
      if (position < previousChapter) {
        throw const FormatException('Chapters must follow area order.');
      }
      previousChapter = position;
      if (chapter['additionalCaps'] != null &&
          chapter['additionalCaps'] is! List) {
        throw const FormatException('Invalid intermediate level caps.');
      }
      for (final cap in [chapter, ...jsonObjects(chapter['additionalCaps'])]) {
        if (cap['title'] is! String ||
            (cap['title'] as String).trim().isEmpty ||
            cap['stageId'] is! int ||
            !stageIds.contains(cap['stageId'])) {
          throw const FormatException(
            'Invalid chapter title or level-cap stage.',
          );
        }
      }
    }
    final groupIds = <String>{};
    for (final group in areaGroups) {
      if (group['id'] is! String ||
          (group['id'] as String).trim().isEmpty ||
          !groupIds.add(group['id'] as String)) {
        throw const FormatException('Invalid or duplicate area group ID.');
      }
      final members = jsonStrings(group['areaIds']).toSet();
      final labels = group['areaLabels'];
      if (labels != null &&
          (labels is! Map ||
              labels.entries.any(
                (e) =>
                    !members.contains(e.key) ||
                    e.value is! String ||
                    (e.value as String).trim().isEmpty,
              ))) {
        throw const FormatException('Invalid area button labels.');
      }
      final aliases = group['areaAliases'];
      if (aliases != null &&
          (aliases is! Map ||
              aliases.entries.any(
                (e) =>
                    !members.contains(e.key) ||
                    !members.contains(e.value) ||
                    e.key == e.value ||
                    aliases.containsKey(e.value),
              ))) {
        throw const FormatException('Invalid area aliases.');
      }
      for (final id in jsonStrings(group['areaIds'])) {
        if (!areas.containsKey(id) || !grouped.add(id)) {
          throw FormatException('Invalid area group: $id');
        }
      }
    }
    final validAreaIds = areas.keys.toSet();
    for (final rows in <Iterable<(String, List<String>, List<String>)>>[
      [for (final r in acquisitions) (r.id, r.areaIds, r.unlockAreaIds)],
      [
        for (final r in encounters) (r.id, [r.areaId], const <String>[]),
      ],
      [
        for (final r in raids) (r.id, [r.areaId], const <String>[]),
      ],
      [
        for (final r in battles) (r.id, [r.areaId], const <String>[]),
      ],
    ]) {
      final ids = <String>{};
      for (final (id, areaIds, unlockAreaIds) in rows) {
        if (!ids.add(id)) {
          throw FormatException('Duplicate catalog record: $id');
        }
        if (!validAreaIds.containsAll(areaIds)) {
          throw FormatException('Unknown area in $id');
        }
        if (!validAreaIds.containsAll(unlockAreaIds)) {
          throw FormatException('Unknown unlock area in $id');
        }
      }
    }
    final speciesRows = jsonObject(json['species']);
    for (final entry in speciesRows.entries) {
      final visited = <String>{entry.key};
      var row = jsonObject(entry.value);
      while (row['encounterSpeciesId'] != null) {
        final alias = row['encounterSpeciesId'];
        if (alias is! int ||
            !speciesRows.containsKey('$alias') ||
            !visited.add('$alias')) {
          throw const FormatException(
            'Invalid or cyclic encounter source alias.',
          );
        }
        row = jsonObject(speciesRows['$alias']);
      }
    }
    for (final row in acquisitions) {
      for (final (id, collection) in [
        (row.speciesId, 'species'),
        (row.itemId, 'items'),
        (row.moveId, 'moves'),
      ]) {
        if (id != null && !(json[collection] as Map).containsKey('$id')) {
          throw FormatException('Unknown $collection ID: $id');
        }
      }
    }
    _checkCarePackages();
    _checkBattleSimulator();
    final battleIndex = {for (final battle in battles) battle.id: battle};
    for (final battle in battles) {
      final visited = <String>{};
      var current = battle;
      for (
        var next = current.nextBattleId;
        next != null;
        next = current.nextBattleId
      ) {
        if (!visited.add(current.id)) {
          throw const FormatException('Cyclic battle sequence.');
        }
        final target = battleIndex[next];
        if (target == null || target.areaId != current.areaId) {
          throw const FormatException('Invalid battle sequence reference.');
        }
        current = target;
      }
    }
  }

  void _checkRestrictions() {
    final rules = json['restrictions'];
    if (rules is! Map ||
        rules['abilities'] is! Map ||
        rules['abilities']['replacements'] is! Map ||
        rules['abilities']['speciesOverrides'] is! Map ||
        rules['moveLearning'] is! Map ||
        rules['moveLearning']['bannedMoveIds'] is! List ||
        rules['moveLearning']['restrictedMoveRules'] is! List) {
      throw const FormatException('Invalid Hardcore restrictions.');
    }
  }

  /// Checks the Care Packages when the catalog has them. Without them, the
  /// screens show no Care Packages.
  void _checkCarePackages() {
    final row = json['carePackages'];
    if (row == null) return;
    final activation = row is Map ? row['activation'] : null;
    if (row is! Map ||
        activation is! Map ||
        activation['code'] is! String ||
        !areas.containsKey(activation['areaId']) ||
        activation['recoversEarlierPackages'] is! bool ||
        row['pickups'] is! List ||
        jsonObjects(row['pickups']).any(
          (pickup) =>
              !areas.containsKey(pickup['areaId']) ||
              pickup['instruction'] is! String,
        )) {
      throw const FormatException('Invalid Care Packages.');
    }
  }

  /// Checks the Battle Simulator when the catalog has it. Without it, the
  /// screens show no Battle Simulator.
  void _checkBattleSimulator() {
    final row = json['battleSimulator'];
    if (row == null) return;
    final pools = row is Map ? row['trainerPools'] : null;
    if (row is! Map ||
        !areas.containsKey(row['areaId']) ||
        pools is! Map ||
        [
          pools['normal'],
          pools['hardcore'],
        ].any((pool) => pool is! List || pool.any((id) => id is! int))) {
      throw const FormatException('Invalid Battle Simulator.');
    }
  }

  /// Checks `assets`: the size of the sprite pack, the ranges of its images,
  /// and that every Pokémon sprite has a shiny sprite and both colors.
  /// Reads every `availability` list of the catalog once, so that an unknown
  /// requirement kind or a malformed alternative rejects the catalog at load
  /// rather than when a screen shows it.
  void _readAvailabilities(Object? node) {
    switch (node) {
      case final Map<Object?, Object?> map:
        if (map['availability'] is List) availability(map);
        for (final MapEntry(:key, :value) in map.entries) {
          if (!const {
            'availability',
            'assets',
            'acquisitions',
            'battles',
          }.contains(key)) {
            _readAvailabilities(value);
          }
        }
      case final List<Object?> list:
        for (final item in list) {
          _readAvailabilities(item);
        }
    }
  }

  void _checkSprites(Map<Object?, Object?> assets) {
    final pack = assets['spritePack'];
    if (pack is! Map ||
        pack['size'] != sprites.bytes.length ||
        pack['sha256'] is! String) {
      throw const FormatException('The sprite pack does not match.');
    }
    sprites.check(assets);
    final pokemon = assets['pokemon'];
    if (pokemon is! Map) {
      throw const FormatException('Missing Pokémon sprites.');
    }
    final shiny = assets['shinyPokemon'];
    final colors = assets['pokemonColors'];
    final shinyColors = assets['shinyPokemonColors'];
    if (shiny is! Map ||
        colors is! Map ||
        shinyColors is! Map ||
        pokemon.keys.any(
          (id) =>
              shiny[id] == null ||
              colors[id] is! int ||
              shinyColors[id] is! int,
        )) {
      throw const FormatException('Missing shiny sprite or sprite color.');
    }
  }

  /// Returns [id] and every species it borrows its encounters from, following
  /// `encounterSpeciesId` links.
  Set<int> encounterSpeciesIds(int id) {
    final ids = <int>{id};
    var current = id;
    while (true) {
      final row = json['species']['$current'];
      final next = row is Map ? row['encounterSpeciesId'] : null;
      if (next is! int || !ids.add(next)) break;
      current = next;
    }
    return ids;
  }

  /// The raw decoded catalog.
  final JsonMap json;

  /// The images that the `assets` of [json] point to.
  final SpritePack sprites;

  /// Whether this is the partial catalog of the startup page cache, which
  /// cannot be saved or used to build the other pages.
  final bool isPartial;

  /// The publication number of the catalog. An installed catalog is never
  /// replaced by one with a lower number.
  int get catalogVersion => json['catalogVersion'] as int;

  /// Areas by ID.
  late final Map<String, JsonMap> areas;

  /// Area IDs in game order.
  late final List<String> areaOrder = jsonStrings(json['areaOrder']);

  /// Groups of related areas shown together, such as the floors of a building.
  late final List<JsonMap> areaGroups = jsonObjects(json['areaGroups']);

  /// Chapters that split the area list, each with its level cap.
  late final List<JsonMap> areaChapters = jsonObjects(json['areaChapters']);

  /// Every way to obtain a Pokémon, an item or a move.
  late final List<Acquisition> acquisitions = List.unmodifiable(
    jsonObjects(json['acquisitions']).map(Acquisition.fromJson),
  );

  /// Wild encounter tables.
  late final List<Encounter> encounters = List.unmodifiable(
    jsonObjects(json['encounters']).map(Encounter.fromJson),
  );

  /// Raid dens and their bosses.
  late final List<Raid> raids = List.unmodifiable(
    jsonObjects(json['raids']).map(Raid.fromJson),
  );

  /// Trainer battles.
  late final List<Battle> battles = List.unmodifiable(
    jsonObjects(json['battles']).map(Battle.fromJson),
  );

  /// Form changes: battle forms, held-item forms and fusions.
  late final List<JsonMap> formChanges = jsonObjects(json['formChanges']);

  /// Trainer Dex entries, in game order.
  late final List<JsonMap> trainerDexEntries = jsonObjects(
    json['trainerDex']['entries'],
  );

  /// Breeding sources of the species.
  late final List<JsonMap> breeding = jsonObjects(json['breeding']);

  /// Species that cannot be obtained, with the reason when known.
  late final List<JsonMap> unavailableSpecies = jsonObjects(
    json['unavailableSpecies'],
  );

  /// Every species record of the catalog.
  late final List<JsonMap> speciesRows = [
    for (final row in (json['species'] as Map).values) _object(row)!,
  ];

  /// Hardcore ability replacements and species exceptions.
  JsonMap get abilityRules => _object(json['restrictions']['abilities'])!;

  /// Hardcore move learning bans and restrictions.
  JsonMap get moveLearningRules =>
      _object(json['restrictions']['moveLearning'])!;

  /// The Care Packages record, or `null` when the catalog has none.
  late final JsonMap? carePackages = _object(json['carePackages']);

  /// The code that activates the Care Packages, or `null` when the catalog
  /// has none.
  String? get carePackageCode => carePackages?['activation']['code'] as String?;

  /// The Battle Simulator record, or `null` when the catalog has none.
  late final JsonMap? battleSimulator = _object(json['battleSimulator']);

  /// Mystery Gift codes by code.
  JsonMap get codes => _object(json['codes'])!;

  /// Whether Mystery Gift codes are case sensitive.
  bool get codesAreCaseSensitive =>
      json['codeRedemption']?['caseSensitive'] == true;

  /// The Wonder Egg and gift pools, or `null` when the catalog has none.
  JsonMap? get pokemonPools => _object(json['pokemonPools']);

  /// Returns the record of the species [id], or `null`.
  JsonMap? speciesRow(int id) => _object(json['species']['$id']);

  /// Returns the record of the trainer [id], or `null`.
  JsonMap? trainerRow(int id) => _object(json['trainers']['$id']);

  /// Returns the record of the ability [id], or `null`.
  JsonMap? abilityRow(int id) => _object(json['abilities']['$id']);

  /// Returns the record of the item [id], or `null`.
  JsonMap? itemRow(int id) => _object(json['items']['$id']);

  /// Returns the record of the nature [id], or `null`.
  JsonMap? natureRow(int id) => _object(json['natures']['$id']);

  /// Returns the machine in the TM slot [slot], or `null`.
  JsonMap? machineRow(int slot) => _object(json['machines']['$slot']);

  /// Returns [value] as a JSON object without copying it when it already is
  /// one, or `null` when it is not a map.
  static JsonMap? _object(Object? value) => switch (value) {
    final JsonMap row => row,
    final Map<Object?, Object?> row => jsonObject(row),
    _ => null,
  };
  late final _raidsByArea = _indexByArea(raids, (row) => [row.areaId]);
  late final _battlesByArea = _indexByArea(battles, (row) => [row.areaId]);
  late final _acquisitionsByArea = _indexByArea(
    acquisitions,
    (row) => row.areaIds.toSet(),
  );

  /// Returns the acquisitions available in the area [id].
  Iterable<Acquisition> acquisitionsAt(String? id) =>
      _acquisitionsByArea[id] ?? const [];

  /// Returns the raid dens of the area [id].
  Iterable<Raid> raidsAt(String? id) => _raidsByArea[id] ?? const [];

  /// Returns the trainer battles of the area [id].
  Iterable<Battle> battlesAt(String? id) => _battlesByArea[id] ?? const [];

  static Map<String, List<T>> _indexByArea<T>(
    List<T> rows,
    Iterable<String> Function(T row) areaIds,
  ) {
    final index = <String, List<T>>{};
    for (final row in rows) {
      for (final id in areaIds(row)) {
        (index[id] ??= []).add(row);
      }
    }
    return index;
  }

  /// Version of the ROM the catalog was read from, such as `4.1`.
  late final String romVersion = json['romVersion'] as String;

  /// Badge count that stands for the Hall of Fame in [raidTiers].
  late final int hallOfFameBadges =
      json['raidRules']['hallOfFameBadges'] as int;

  /// Level range and badge requirement of each raid star level, by stars.
  late final Map<int, JsonMap> raidTiers = {
    for (final row in jsonObjects(json['raidRules']['tiers']))
      row['stars'] as int: row,
  };

  /// Progression stages, each with its normal and hardcore level caps.
  late final List<JsonMap> stages = jsonObjects(json['progression']['stages']);

  /// Progression milestones, such as defeated gym leaders.
  late final List<JsonMap> milestones = jsonObjects(
    json['progression']['milestones'],
  );

  /// ID of the post-game stage, the last level cap, if the catalog names it.
  late final int? postgameStageId =
      json['progression']['calculation']?['postgameStageId'] as int?;

  /// ID of the milestone that starts the post-game, such as
  /// `milestone:HallOfFame`, if the catalog names it.
  late final String? postgameMilestoneId =
      json['progression']['calculation']?['postgameMilestoneId'] as String?;

  /// National Pokédex number of [speciesId], or 0 when it has none.
  int nationalDexId(int speciesId) =>
      json['species']['$speciesId']?['dexId'] as int? ?? 0;

  /// Whether the species is shown in the Pokédex (not hidden and not a Bad
  /// Egg).
  bool isSpeciesVisible(int speciesId) {
    final row = json['species']['$speciesId'];
    return row is Map &&
        row['hiddenFromDex'] != true &&
        (row['name'] as String).trim().toLowerCase() != 'bad egg';
  }

  /// Whether [name] is a placeholder item name such as "DON'T USE".
  static bool isPlaceholderItemName(String name) =>
      _placeholderItemName.hasMatch(name);
  static final _placeholderItemName = RegExp(
    r"^[-\s]*DON'?T\s+USE[-\s]*$",
    caseSensitive: false,
  );

  /// Whether the item is shown in the item list (not hidden and not a
  /// placeholder).
  bool isItemVisible(int itemId) {
    final row = json['items']['$itemId'];
    return row is Map &&
        row['hiddenFromCatalog'] != true &&
        !isPlaceholderItemName(row['name'] as String);
  }

  /// Returns the female share of species [id] in percent (0 to 100), or `null`
  /// when it is genderless.
  double? femalePercent(int id) {
    final gender = json['species']['$id']?['gender'];
    return switch (gender is Map ? gender['kind'] : null) {
      'genderless' => null,
      'maleOnly' => 0,
      'femaleOnly' => 100,
      _ => (gender['femalePercent'] as num?)?.toDouble() ?? 50,
    };
  }

  /// Returns the display name of the area [id], or [id] itself when unknown.
  String areaName(String id) => areas[id]?['name'] as String? ?? id;

  /// Returns the PNG image of [kind] (such as `items` or `trainers`) for
  /// [id], or empty bytes when the catalog has none.
  Uint8List image(String kind, String id) =>
      sprites.image(json['assets'][kind]?[id]);

  final _availabilities = Expando<Availability>();

  /// The `availability` of [row], read once. A row without one gives an
  /// empty availability.
  Availability availability(Map<Object?, Object?> row) {
    final list = row['availability'];
    if (list == null) return const Availability([]);
    return _availabilities[list] ??= Availability.fromJson(list);
  }

  /// Returns the earliest progression stage of the `availability` of [row].
  /// See [firstStage].
  int firstStageOf(Map<Object?, Object?> row) => firstStage(availability(row));

  /// Returns the earliest progression stage of [availability], or 0 when it
  /// has none. Only this lower bound is kept in the display models; the other
  /// requirements are read from the payload.
  int firstStage(Availability availability) {
    if (availability.alternatives.isEmpty) return 0;
    var first = -1;
    for (final alternative in availability.alternatives) {
      var stage = 0;
      for (final requirement in alternative.requirements) {
        final matches = milestones.where(
          (milestone) => switch (requirement) {
            MilestoneRequirement(:final milestoneId, completed: true) =>
              milestone['id'] == milestoneId,
            TrainerDefeatedRequirement(:final trainerId) => jsonInts(
              milestone['trainerIds'],
            ).contains(trainerId),
            _ => false,
          },
        );
        for (final milestone in matches) {
          final after = milestone['afterStageId'] as int;
          if (after > stage) stage = after;
        }
      }
      if (first < 0 || stage < first) first = stage;
    }
    return first;
  }
}
