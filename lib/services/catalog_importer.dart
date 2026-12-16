import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/services/raid_catalog.dart';

import 'dart:convert' show jsonDecode, jsonEncode, utf8;
import 'dart:typed_data';

import 'package:radicaldex/models/dex_abilities.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/models/dex_pokemons.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/models/dex_trainers.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/models/stat.dart';

/// Builds the display models of the screens from data.json.
/// The complete canonical payload is retained separately, including conditions
/// and variants that those screens cannot yet display.
class CatalogImporter {
  CatalogImporter._(this.source);

  /// The validated catalog being converted.
  final CatalogSource source;

  late final _formsBySpecies = _groupBy(
    source.formChanges,
    (row) => row['speciesId'] as int,
  );
  late final _encountersByArea = _groupBy(
    source.encounters,
    (row) => row.areaId,
  );
  late final _battlesByTrainer = _groupBy(
    source.battles,
    (row) => row.trainerId,
  );

  /// Decodes the data.json bytes [json] and converts them, with the
  /// sprites.bin bytes [sprites], into a [DexData].
  ///
  /// Throws a [FormatException] if they are not a valid catalog.
  static DexData readFiles(Uint8List json, Uint8List sprites) =>
      read(decodeJson(json), SpritePack(sprites));

  /// Decodes the data.json bytes [json].
  ///
  /// Throws a [FormatException] if they are not a JSON object.
  static JsonMap decodeJson(Uint8List json) {
    final decoded = StartupTrace.measure(
      'catalog.json_decode',
      () => jsonDecode(utf8.decode(json)),
    );
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Expected a catalog object.');
    }
    return decoded;
  }

  /// Validates the decoded catalog [json] and its [sprites], and converts
  /// them into a [DexData].
  static DexData read(JsonMap json, SpritePack sprites) {
    final source = StartupTrace.measure(
      'catalog.validate',
      () => CatalogSource(json, sprites),
    );
    return StartupTrace.measure(
      'catalog.projection',
      () => CatalogImporter._(source)._read(),
    );
  }

  static Map<K, List<T>> _groupBy<K, T>(List<T> rows, K Function(T) key) {
    final index = <K, List<T>>{};
    for (final row in rows) {
      (index[key(row)] ??= []).add(row);
    }
    return index;
  }

  DexData _read() {
    final raw = source.json;
    final species = <int, DexSpecies>{};
    final categories = <int, String>{};
    final dexIds = <int, int>{};
    for (final entry in jsonObject(raw['species']).entries) {
      final row = jsonObject(entry.value);
      final id = int.parse(entry.key);
      final dexId = source.nationalDexId(id);
      final abilities = List.generate(
        3,
        (_) => DexSpeciesAbilities(abilityId: 0, abilityNameIndex: 0),
      );
      for (final ability in jsonObjects(row['abilities'])) {
        final slot = ability['slot'] as int;
        if (slot < 0 || slot >= abilities.length) {
          throw FormatException('Invalid ability slot for $id');
        }
        // The source order is hidden / normal first / normal second.
        abilities[slot] = DexSpeciesAbilities(
          abilityId: ability['abilityId'] as int,
          abilityNameIndex: ability['nameIndex'] as int? ?? 0,
        );
      }
      final pokedex = row['pokedex'] is Map
          ? jsonObject(row['pokedex'])
          : <String, dynamic>{};
      final category = pokedex['category'] as String? ?? 'Unknown';
      if (category != 'Unknown' || !categories.containsKey(dexId)) {
        categories[dexId] = category;
      }
      dexIds[id] = dexId;
      species[id] = DexSpecies(
        id: id,
        name: row['name'] as String,
        stats: DexSpeciesStats.fromJson(sourceStats(row['stats'])),
        type: jsonInts(row['typeIds']),
        abilities: abilities,
        eggGroup: jsonInts(row['eggGroupIds']),
        levelupMoves: [
          for (final move in jsonObjects(row['levelUpMoves']))
            DexSpeciesMoves(
              moveId: move['moveId'] as int,
              unlockLevel: move['level'] as int,
            ),
        ],
        evolutions: _evolutions(id, row),
        tmMoves: jsonInts(row['machineIds']),
        tutorMoves: jsonInts(row['tutorMoveIds']),
        eggMoves: jsonInts(row['eggMoveIds']),
        dexID: dexId,
        ancestor: row['ancestorSpeciesId'] as int,
        catchRate: row['catchRate'] as int,
        baseXp: row['baseXp'] as int,
        step2Hatch: row['eggCycles'] as int,
        baseHappiness: row['baseHappiness'] as int,
        evs: sourceStats(row['evYield']),
      );
    }
    final natureRows = jsonObject(raw['natures']);
    final natures = <String>[];
    final natureStats = <int, List<int>>{};
    for (var id = 0; id < natureRows.length; id++) {
      final row = jsonObject(natureRows['$id']);
      natures.add(row['name'] as String);
      natureStats[id] = [
        for (final stat in statNames.skip(1))
          (((row['modifiers'][stat] as num) - 1) * 10).round(),
      ];
    }
    final types = <int, DexTypes>{};
    for (final entry in jsonObject(raw['types']).entries) {
      final row = jsonObject(entry.value);
      final chart = jsonObject(row['effectiveness']);
      types[int.parse(entry.key)] = DexTypes(
        id: int.parse(entry.key),
        name: row['name'] as String,
        color: row['color'] as String,
        matchup: [
          for (var id = 0; id < 24; id++)
            (chart['$id'] as num? ?? 1).toDouble(),
        ],
      );
    }
    final assets = jsonObject(raw['assets']);
    final data = DexData(
      species: species,
      speciesNames: categories,
      types: types,
      moves: {
        for (final entry in jsonObject(raw['moves']).entries)
          int.parse(entry.key): _move(jsonObject(entry.value)),
      },
      abilities: {
        for (final entry in jsonObject(raw['abilities']).entries)
          int.parse(entry.key): DexAbilities(
            id: int.parse(entry.key),
            names: jsonStrings(entry.value['names']),
            description: entry.value['description'] as String,
          ),
      },
      items: {
        for (final entry in jsonObject(raw['items']).entries)
          int.parse(entry.key): DexItems(
            id: int.parse(entry.key),
            name: entry.value['name'] as String,
            description: entry.value['description'] as String,
            sprite: source.image('items', entry.key),
          ),
      },
      tmMoves: {
        for (final entry in jsonObject(raw['machines']).entries)
          int.parse(entry.key): entry.value['moveId'] as int,
      },
      areas: [for (final id in source.areaOrder) _area(id)],
      trainers: [
        for (final entry in jsonObject(raw['trainers']).entries)
          _trainer(int.parse(entry.key), jsonObject(entry.value)),
      ],
      natures: natures,
      natureStats: natureStats,
      eggGroups: _names(raw['eggGroups']),
      splits: _names(raw['damageCategories']),
      caps: [
        for (final stage in source.stages)
          DexCaps(
            id: stage['id'] as int,
            name: stage['label'] as String,
            normalCap: stage['levels']['normal'] as int,
            hardcoreCap: stage['levels']['hardcore'] as int,
          ),
      ],
      sprites: {
        for (final entry in jsonObject(assets['pokemon']).entries)
          entry.key: DexSprites(
            image: source.image('pokemon', entry.key),
            shiny: source.image('shinyPokemon', entry.key),
            color: assets['pokemonColors'][entry.key] as int,
            shinyColor: assets['shinyPokemonColors'][entry.key] as int,
          ),
      },
      speciesPokedexIds: dexIds,
      source: source,
    );
    return data;
  }

  DexMoves _move(JsonMap row) => DexMoves(
    id: row['id'] as int,
    name: row['name'] as String,
    power: row['power'] as int,
    type: row['typeId'] as int,
    accuracy: row['accuracy'] as int,
    pp: row['pp'] as int,
    secondaryEffectChance: row['secondaryEffectChance'] as int,
    priority: row['priority'] as int,
    split: row['categoryId'] as int,
    description: row['description'] as String,
  );

  List<String> _names(dynamic value) {
    final map = jsonObject(value);
    final ids = map.keys.map(int.parse).toList()..sort();
    return ids.isEmpty
        ? []
        : [
            for (var id = 0; id <= ids.last; id++)
              map['$id'] as String? ?? 'Unknown',
          ];
  }

  /// Returns the evolutions of species [id]: one per evolution rule, then
  /// one per form reached by a form change, with all the rows that lead to it.
  ///
  /// The rules are kept as they are: [EvolutionCatalog.methodText] writes the
  /// text from them, without any ROM code.
  List<DexSpeciesEvolutions> _evolutions(int id, JsonMap row) {
    DexSpeciesEvolutions step(int target, List<JsonMap> rules) =>
        DexSpeciesEvolutions(pokemonId: target, rules: rules);
    // A rule listed twice in the input yields a single evolution.
    final seen = <String>{};
    final result = [
      for (final rule in jsonObjects(row['evolutions']))
        if (seen.add(jsonEncode(rule)))
          step(rule['targetSpeciesId'] as int, [rule]),
    ];
    final forms = <int, List<JsonMap>>{};
    for (final form in _formsBySpecies[id] ?? const <JsonMap>[]) {
      for (final target in jsonInts(form['formSpeciesIds'])) {
        if (target == id || result.any((e) => e.pokemonId == target)) continue;
        (forms[target] ??= []).add(form);
      }
    }
    for (final MapEntry(key: target, value: rows) in forms.entries) {
      result.add(step(target, rows));
    }
    return result;
  }

  DexAreas _area(String id) {
    final wild = <DexAreasType, List<DexAreaWilds>>{};
    for (final table in _encountersByArea[id] ?? const <Encounter>[]) {
      final method = switch (table.method) {
        'grass' when table.timeOfDay == 'night' => DexAreasType.wildNight,
        'grass' => DexAreasType.wildDay,
        'surf' => DexAreasType.wildSurf,
        'oldRod' => DexAreasType.wildOldRod,
        'goodRod' => DexAreasType.wildGoodRod,
        'superRod' => DexAreasType.wildSuperRod,
        'smash' => DexAreasType.wildSmash,
        _ => null,
      };
      if (method == null) continue;
      (wild[method] ??= []).add(
        DexAreaWilds(
          pokemons: [
            for (final slot in table.slots)
              DexAreaWildPokemons(
                species: slot.speciesId,
                minLevel: slot.minLevel,
                maxLevel: slot.maxLevel,
                probabilityPercent: slot.probabilityPercent,
              ),
          ],
        ),
      );
    }
    final fixed = <DexAreasType, Map<int, Set<int>>>{};
    final tutors = <int, Set<int>>{};
    final sprites = <int, List<Uint8List>>{};
    for (final row in source.acquisitionsAt(id)) {
      final stage = source.firstStage(row.availability);
      final speciesId = row.speciesId;
      if (row.kind == AcquisitionKind.pokemon && speciesId != null) {
        // Codes retain their canonical records and their future dedicated page.
        if (row.method == 'mysteryGift' || row.method == 'codeReward') {
          continue;
        }
        final method = switch (row.method) {
          'static' => DexAreasType.fixedOverworld,
          'roaming' => DexAreasType.fixedRoaming,
          'trade' => DexAreasType.fixedTrade,
          _ => DexAreasType.fixedGift,
        };
        ((fixed[method] ??= {})[stage] ??= {}).add(speciesId);
      } else if (row.kind == AcquisitionKind.move) {
        final move = row.moveId!;
        (tutors[stage] ??= {}).add(move);
        final image = source.image('npcs', row.npcSpriteId ?? '');
        if (image.isNotEmpty) (sprites[move] ??= []).add(image);
      }
    }
    final trainers = <int, Set<int>>{};
    for (final battle in source.battlesAt(id)) {
      final ids = trainers[source.firstStage(battle.availability)] ??= {};
      ids.add(battle.trainerId);
      for (final variant in battle.availability.alternatives) {
        ids.addAll(variant.opponentTrainerIds);
      }
    }
    return DexAreas(
      id: id,
      name: source.areaName(id),
      trainers: [
        for (final entry in trainers.entries)
          DexAreaTrainers(cap: entry.key, trainerIds: entry.value.toList()),
      ],
      wild: wild,
      fixed: {
        for (final MapEntry(key: kind, value: stages) in fixed.entries)
          kind: [
            for (final entry in stages.entries)
              DexAreaPokemons(cap: entry.key, pokemonIds: entry.value.toList()),
          ],
      },
      tutors: [
        for (final entry in tutors.entries)
          DexAreaTutorMoves(cap: entry.key, tutorMoveIds: entry.value.toList()),
      ],
      tutorSprites: sprites,
    );
  }

  DexTrainers _trainer(int id, JsonMap trainer) {
    final battles = _battlesByTrainer[id] ?? const <Battle>[];
    final stages = [
      for (final battle in battles) source.firstStage(battle.availability),
    ];
    final variants = jsonObjects(trainer['teams']);
    bool matches(
      List<Requirement> requirements,
      bool hardcore, {
      bool? trainingTeam,
    }) => requirements.every((r) {
      if (r is! SettingRequirement) return true;
      final enabled = switch (r.setting) {
        'hardcore' || 'minimalGrinding' || 'restrictedOrHardcore' => hardcore,
        'restricted' || 'easy' => false,
        'trainingTeam' => trainingTeam,
        _ => null,
      };
      return enabled == null || enabled == r.enabled;
    });

    // A map script can explicitly select a custom party in both modes. The
    // app models must honor that selector too, rather than expose the first
    // header party, which can be an unused one.
    bool? trainingTeamFor(bool hardcore) {
      final contexts = [
        for (final battle in battles)
          for (final alternative in battle.availability.alternatives)
            if (matches(alternative.requirements, hardcore))
              alternative.requirements,
      ];
      if (contexts.isEmpty) return null;
      final settings = <bool>{};
      for (final requirements in contexts) {
        final selectors = requirements
            .whereType<SettingRequirement>()
            .where((r) => r.setting == 'trainingTeam')
            .toList();
        if (selectors.length != 1) return null;
        settings.add(selectors.single.enabled);
      }
      return settings.length == 1 ? settings.single : null;
    }

    List<DexPokemons> team(bool hardcore) {
      final trainingTeam = trainingTeamFor(hardcore);
      for (final variant in variants) {
        final available = source
            .availability(variant)
            .orAlways
            .any(
              (alternative) => matches(
                alternative.requirements,
                hardcore,
                trainingTeam: trainingTeam,
              ),
            );
        if (available) {
          return [
            for (final pokemon in jsonObjects(variant['pokemon']))
              _pokemon(pokemon),
          ];
        }
      }
      return [];
    }

    return DexTrainers(
      id: id,
      name: (trainer['displayName'] ?? trainer['name']) as String,
      cap: stages.isEmpty ? 0 : stages.reduce((a, b) => a < b ? a : b),
      areaName: battles.isEmpty ? '' : source.areaName(battles.first.areaId),
      normalTeam: team(false),
      hardcoreTeam: team(true),
      teamVariants: variants,
    );
  }

  DexPokemons _pokemon(JsonMap pokemon) {
    final definition = jsonObject(pokemon['level']);
    return DexPokemons(
      species: pokemon['speciesId'] as int,
      nature: pokemon['natureId'] as int? ?? -1,
      ability:
          const {
            'normalFirst': 0,
            'normalSecond': 1,
            'hidden': 2,
            'randomNormal': 3,
            'randomAny': 4,
          }[pokemon['abilitySelection']] ??
          -1,
      level: definition['kind'] == 'fixed' ? definition['value'] as int : 0,
      levelDefinition: definition,
      item: pokemon['heldItemId'] as int?,
      moves: jsonInts(pokemon['moveIds']),
      ivs: sourceStats(
        pokemon['ivs'],
        allowMissing: pokemon['statsIncomplete'] == true,
      ),
      evs: sourceStats(
        pokemon['evs'],
        allowMissing: pokemon['statsIncomplete'] == true,
      ),
      shiny: pokemon['shiny'] == true,
    );
  }

  /// Returns the locations of item [itemId], with the loot percentages of
  /// data.json.
  static Map<DexAreasType, List<DexAreaItem>> itemLocations(
    DexData data,
    int itemId, {
    GameMode mode = GameMode.normal,
  }) {
    final source = data.source;
    final rules = GameRules(data, mode: mode);
    final display = AcquisitionDisplay(data);
    final result = {
      for (final type in DexAreasType.values) type: <DexAreaItem>[],
    };
    for (final row in source.acquisitions.where(
      (row) => row.itemId == itemId,
    )) {
      final alternatives = rules.alternatives(row.availability);
      if (alternatives.isEmpty) continue;
      final type = alternatives.any((v) => display.isPurchase(row, v))
          ? DexAreasType.itemShop
          : switch (row.method) {
              'hidden' => DexAreasType.itemHidden,
              'shop' || 'purchase' => DexAreasType.itemShop,
              'carePackage' || 'codeReward' => DexAreasType.itemCheats,
              _ => DexAreasType.itemStandard,
            };
      final code = row.code;
      final currency = row.currency;
      for (final area in row.areaIds) {
        if (!result[type]!.any(
          (entry) =>
              entry.areaId == area &&
              entry.code == code &&
              entry.currency == currency,
        )) {
          result[type]!.add(
            DexAreaItem(
              areaName: source.areaName(area),
              areaId: area,
              method: row.method,
              code: code,
              currency: currency,
            ),
          );
        }
      }
    }
    for (final row in source.acquisitions.where(
      (r) => r.kind == AcquisitionKind.pokemon && r.heldItemId == itemId,
    )) {
      if (rules.alternatives(row.availability).isEmpty) continue;
      final species = data.species[row.speciesId];
      if (species == null) continue;
      final code = row.code;
      final Iterable<(String?, String)> locations = code == null
          ? row.areaIds.map(
              (area) => (area, '${source.areaName(area)} · ${species.name}'),
            )
          : [(null, 'Code · ${species.name}')];
      for (final (area, label) in locations) {
        if (!result[DexAreasType.itemStandard]!.any(
          (e) => e.areaName == label && e.areaId == area && e.code == code,
        )) {
          result[DexAreasType.itemStandard]!.add(
            DexAreaItem(
              areaName: label,
              areaId: area,
              code: code,
              species: species.id,
            ),
          );
        }
      }
    }
    for (final den in RaidCatalog.fromData(data).entries) {
      final type = DexAreasType.raids[den.stars - 1];
      final seen = <(int, int)>{};
      for (final boss in den.bosses) {
        for (final loot in boss.loot.where((loot) => loot.item.id == itemId)) {
          final species = boss.species.id;
          if (seen.add((species, loot.probability))) {
            result[type]!.add(
              DexAreaItem(
                areaName: den.areaName,
                areaId: den.areaId,
                species: species,
                rate: loot.probability,
              ),
            );
          }
        }
      }
    }
    for (final species in data.species.values) {
      final mayHoldItem = jsonObjects(
        source.speciesRow(species.id)!['wildHeldItems'],
      ).any((slot) => slot['itemId'] == itemId);
      if (!mayHoldItem) continue;
      for (final held
          in rules.heldItems(species).where((held) => held.itemId == itemId)) {
        result[DexAreasType.onPokemon]!.add(
          DexAreaItem(
            areaName: species.name,
            rate: held.rate,
            species: species.id,
          ),
        );
      }
    }
    return result;
  }
}
