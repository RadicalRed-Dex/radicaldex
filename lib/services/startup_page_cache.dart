import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_caps.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_sprites.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/sprite_pack.dart';
import 'package:radicaldex/services/catalog_cache.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/pokedex_forms.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/services/trainer_dex.dart';

/// Pages that can be shown from the startup page cache.
enum StartupSection { pokedex, trainers, areas }

/// Data restored from the startup page cache for the first screen.
class StartupPageData {
  /// Creates the data of the Pokédex or trainer page.
  const StartupPageData(this.data, {this.forms, this.trainers}) : areas = null;

  /// Creates the data of the area page.
  const StartupPageData.areas(this.areas)
    : data = null,
      forms = null,
      trainers = null;

  /// A partial catalog with the species, types, caps and sprites of the first
  /// page.
  final DexData? data;

  /// Form classification of the Pokédex species.
  final PokedexForms? forms;

  /// The trainer list, for the trainer page.
  final TrainerDexCatalog? trainers;

  /// The area list, for the area page.
  final AreaList? areas;
}

typedef _CacheSource = ({String path, int revision});
typedef _PageRequest = ({
  _CacheSource source,
  StartupSection section,
  GameMode mode,
});
typedef _TrainerListRows = ({
  List<TrainerDexEntry> entries,
  Map<int, String> titles,
});
typedef _TrainerListRequest = ({
  _CacheSource? cache,
  JsonMap? json,
  Uint8List? sprites,
  GameMode mode,
  SaveRandomizer? randomizer,
});

const _format = 7;

/// Reads the [section] page for the given modes from the cache next to the
/// catalog file at [path], in a background isolate.
///
/// Returns `null`, and deletes the cache, when it is missing, stale or damaged.
Future<StartupPageData?> readStartupPage(
  String path,
  int revision,
  StartupSection section, {
  required GameMode mode,
}) async {
  const label = 'Read first Radical Dex page';
  final request = (
    source: (path: path, revision: revision),
    section: section,
    mode: mode,
  );
  if (!StartupTrace.isRecording) {
    return compute(_readPage, request, debugLabel: label);
  }
  final result = await compute(_measureReadPage, request, debugLabel: label);
  StartupTrace.addWorkerPhases('page_cache_worker', result.phases);
  return result.value;
}

Future<StartupWorkerResult<StartupPageData?>> _measureReadPage(
  _PageRequest request,
) => StartupTrace.worker('page_cache.worker_total', () => _readPage(request));

/// Builds the startup page cache of the catalog at [path] in a background
/// isolate.
///
/// The cache is tied to the [revision], size and modification time of the
/// catalog file. Returns `true` when it is ready.
Future<bool> prepareStartupPages(String path, int revision) => compute(
  _prepare,
  (path: path, revision: revision),
  debugLabel: 'Prepare first Radical Dex pages',
);

/// Builds the trainer list of [data] for [mode] in a background isolate.
///
/// When [path] is given, the catalog file at [path] must hold [data]. The
/// worker then reads the page cache next to it, or the file itself, so the
/// JSON tree of [data] is not copied to it. A randomized list is built from
/// the full catalog because the disk cache stores the original teams.
Future<TrainerDexCatalog> prepareTrainerList(
  DexData data, {
  required String? path,
  required int revision,
  required GameMode mode,
  SaveRandomizer? randomizer,
}) async {
  final rows = await compute(_loadTrainerList, (
    cache: path == null ? null : (path: path, revision: revision),
    json: path == null ? data.source.json : null,
    sprites: path == null ? data.source.sprites.bytes : null,
    mode: mode,
    randomizer: randomizer,
  ), debugLabel: 'Prepare Radical Dex trainer list');
  return TrainerDexCatalog.preview(data, mode, rows.entries, rows.titles);
}

Future<_TrainerListRows> _loadTrainerList(_TrainerListRequest request) async {
  final source = request.cache;
  if (source != null && request.randomizer == null) {
    try {
      final cache = await _PageFile.open(source);
      if (cache != null) {
        try {
          return await _readTrainerRows(cache, request.mode);
        } finally {
          await cache.file.close();
        }
      }
    } catch (_) {
      // The current catalog can still supply the list if the cache is damaged.
    }
  }

  final data = switch (request.json) {
    final json? => DexData.fromJson(json, SpritePack(request.sprites!)),
    null => await readCatalogFile(source!.path),
  };
  final catalog = TrainerDexCatalog.withRandomizer(
    data,
    mode: request.mode,
    randomizer: request.randomizer,
  );
  return (
    entries: catalog.entries,
    titles: {
      for (final entry in catalog.chapters.entries)
        entry.key: entry.value.cap.title,
    },
  );
}

File _sidecar(_CacheSource source) => File('${source.path}.pages');

Future<({int size, int modified})> _stamp(_CacheSource source) async {
  final stat = await File(source.path).stat();
  return (size: stat.size, modified: stat.modified.microsecondsSinceEpoch);
}

String _trainerSection(GameMode mode) => 'trainers-${mode.name}';

String _areaSection(GameMode mode) => 'areas-${mode.name}';

class _PageFile {
  _PageFile(
    this.file,
    this.offset,
    this.sections,
    this.length,
    this.spritePath,
  );

  final RandomAccessFile file;
  final int offset, length;
  final JsonMap sections;

  /// Path of the sprite pack that the image ranges of the sections point to.
  final String spritePath;

  /// The sprite pack, read once.
  late final Future<Uint8List> sprites = StartupTrace.measureAsync(
    'page_cache.sprite_bytes',
    () => File(spritePath).readAsBytes(),
  );

  static Future<_PageFile?> open(_CacheSource source) async {
    final path = _sidecar(source);
    if (!await path.exists()) return null;
    final file = await path.open();
    try {
      final length = await file.length();
      final prefix = await file.read(4);
      if (prefix.length != 4) {
        throw const FormatException('Missing cache header');
      }
      final headerSize = ByteData.sublistView(prefix)
          .getUint32(0, Endian.little);
      if (headerSize > 16 * 1024 || headerSize > length - 4) {
        throw const FormatException('Invalid cache header');
      }
      final header = jsonObject(
        jsonDecode(utf8.decode(await file.read(headerSize))),
      );
      final stamp = await _stamp(source);
      final format = header['format'];
      if (format == _format &&
          header['revision'] == source.revision &&
          header['sourceSize'] == stamp.size &&
          header['sourceModified'] == stamp.modified) {
        return _PageFile(
          file,
          4 + headerSize,
          jsonObject(header['sections']),
          length,
          '${File(source.path).parent.path}${Platform.pathSeparator}'
          '${header['sprites'] as String}',
        );
      }
    } catch (_) {
      await file.close();
      rethrow;
    }
    await file.close();
    return null;
  }

  Future<Uint8List> bytes(String key) async {
    final entry = (sections[key] as List).cast<int>();
    final start = entry[0], count = entry[1];
    if (start < 0 || count < 0 || offset + start + count > length) {
      throw const FormatException('Invalid cache section');
    }
    await file.setPosition(offset + start);
    final result = await file.read(count);
    if (result.length != count) {
      throw const FormatException('Incomplete cache section');
    }
    return result;
  }

  Future<JsonMap> json(String key) async =>
      jsonObject(jsonDecode(utf8.decode(await bytes(key))));
}

Future<StartupPageData?> _readPage(_PageRequest request) async {
  try {
    final cache = await StartupTrace.measureAsync(
      'page_cache.open',
      () => _PageFile.open(request.source),
    );
    if (cache == null) return null;
    try {
      if (request.section == StartupSection.areas) {
        return StartupPageData.areas(
          await StartupTrace.measureAsync(
            'page_cache.area_summary',
            () async => _restoreAreaList(
              await cache.json(_areaSection(request.mode)),
              mode: request.mode,
            ),
          ),
        );
      }
      final shared = await StartupTrace.measureAsync(
        'page_cache.shared_summary',
        () => cache.json('common'),
      );
      final sprites = await cache.sprites;
      final pokedex = request.section == StartupSection.pokedex;
      final rows = (shared['species'] as List).cast<List<Object?>>();
      final species = <int, DexSpecies>{
        for (final row in rows)
          if (!pokedex || row[5] == true) row[0] as int: _species(row),
      };
      final spriteIndex = jsonObject(shared['sprites']);
      final data = DexData(
        species: species,
        speciesNames: const {},
        moves: const {},
        tmMoves: const {},
        types: {
          for (final row in (shared['types'] as List).cast<JsonMap>())
            row['ID'] as int: DexTypes.fromJson(row),
        },
        abilities: const {},
        items: const {},
        areas: const [],
        trainers: const [],
        natures: const [],
        eggGroups: const [],
        splits: const [],
        caps: _restoreCaps(shared['caps'] as List),
        source: CatalogSource.partial({
          for (final entry in species.entries) entry.key: entry.value.name,
        }),
        sprites: {
          for (final entry in spriteIndex.entries)
            entry.key: _sprite(sprites, entry.value as List),
        },
      );
      if (pokedex) {
        return StartupPageData(
          data,
          forms: PokedexForms.index({
            for (final row in rows)
              row[0] as int: PokedexForm.values[row[6] as int],
          }),
        );
      }
      final trainers = await _readTrainerRows(cache, request.mode);
      return StartupPageData(
        data,
        trainers: TrainerDexCatalog.preview(
          data,
          request.mode,
          trainers.entries,
          trainers.titles,
        ),
      );
    } finally {
      await cache.file.close();
    }
  } catch (error) {
    // This file is derived from the normal catalog. A bad preview falls back
    // to that catalog and can be regenerated after the first screen.
    if (error is! FileSystemException) {
      try {
        await _sidecar(request.source).delete();
      } on FileSystemException {
        // Another startup may already have replaced or removed it.
      }
    }
    debugPrint('Could not read startup page cache: $error');
    return null;
  }
}

Future<_TrainerListRows> _readTrainerRows(
  _PageFile cache,
  GameMode mode,
) async {
  final section = await StartupTrace.measureAsync(
    'page_cache.trainer_summary',
    () => cache.json(_trainerSection(mode)),
  );
  final portraits = await cache.sprites;
  return (
    entries: [
      for (final row in jsonObjects(section['entries']))
        _trainerEntry(row, portraits),
    ],
    titles: {
      for (final row in jsonObject(section['titles']).entries)
        int.parse(row.key): row.value as String,
    },
  );
}

List<List<Object>> _packCaps(List<DexCaps> caps) => [
  for (final cap in caps) [cap.id, cap.name, cap.normalCap, cap.hardcoreCap],
];

List<DexCaps> _restoreCaps(List<Object?> rows) => [
  for (final row in rows.cast<List<Object?>>())
    DexCaps(
      id: row[0] as int,
      name: row[1] as String,
      normalCap: row[2] as int,
      hardcoreCap: row[3] as int,
    ),
];

JsonMap _packAreaList(AreaList list) => {
  'caps': _packCaps(list.caps),
  'chapters': {
    for (final entry in list.entries)
      if (entry.chapter case final chapter?) chapter.id: chapter.toJson(),
  },
  'entries': [
    for (final entry in list.entries)
      [
        entry.id,
        entry.name,
        entry.index,
        entry.pokemonCount,
        entry.searchNames,
        entry.chapter?.id,
        entry.subAreaLabels,
        entry.contentLabels,
      ],
  ],
};

AreaList _restoreAreaList(JsonMap section, {required GameMode mode}) {
  final chapters = {
    for (final chapter in jsonObject(section['chapters']).entries)
      chapter.key: AreaChapter.fromJson(jsonObject(chapter.value)),
  };
  return AreaList(
    caps: _restoreCaps(section['caps'] as List),
    mode: mode,
    entries: List.unmodifiable([
      for (final row in (section['entries'] as List).cast<List<Object?>>())
        AreaListEntry(
          id: row[0] as String,
          name: row[1] as String,
          index: row[2] as int,
          pokemonCount: row[3] as int,
          searchNames: jsonStrings(row[4]),
          chapter: row[5] == null ? null : chapters[row[5]]!,
          subAreaLabels: jsonStrings(row[6]),
          contentLabels: jsonStrings(row[7]),
        ),
    ]),
  );
}

DexSpecies _species(List<Object?> row) => DexSpecies(
  id: row[0] as int,
  dexID: row[1] as int,
  name: row[2] as String,
  type: (row[3] as List).cast<int>(),
  stats: DexSpeciesStats.fromJson((row[4] as List).cast<int>()),
  abilities: const [],
  eggGroup: const [],
  levelupMoves: const [],
  evolutions: const [],
  tmMoves: const [],
  tutorMoves: const [],
  ancestor: 0,
  eggMoves: const [],
  catchRate: 0,
  baseXp: 0,
  step2Hatch: 0,
  baseHappiness: 0,
  evs: const [],
);

Uint8List _view(Uint8List bytes, List<Object?> range) {
  final start = range[0] as int;
  return Uint8List.sublistView(bytes, start, start + (range[1] as int));
}

DexSprites _sprite(Uint8List bytes, List<Object?> row) => DexSprites(
  image: _view(bytes, row[0] as List),
  shiny: _view(bytes, row[1] as List),
  color: row[2] as int,
  shinyColor: row[3] as int,
);

/// Returns the range of [image] in the sprite [pack] it is a view of.
List<int> _range(Uint8List pack, Uint8List image) {
  if (image.isEmpty) return const [0, 0];
  if (image.buffer != pack.buffer) {
    throw StateError('The image is not in the sprite pack.');
  }
  return [image.offsetInBytes - pack.offsetInBytes, image.length];
}

class _Sections {
  final bytes = BytesBuilder(copy: false);
  final ranges = <String, List<int>>{};

  void add(String key, List<int> chunk) {
    ranges[key] = [bytes.length, chunk.length];
    bytes.add(chunk);
  }

  void json(String key, Object value) =>
      add(key, utf8.encode(jsonEncode(value)));
}

Future<bool> _prepare(_CacheSource source) async {
  try {
    final ready = await _PageFile.open(source);
    if (ready != null) {
      await ready.file.close();
      return true;
    }
  } catch (_) {
    // A partially written header is regenerated from the source below.
  }
  try {
    final stamp = await _stamp(source);
    if (stamp.size == 0) return false;
    final data = await readCatalogFile(source.path);
    final pack = data.source.sprites.bytes;
    final sections = _Sections();
    final forms = PokedexForms.fromData(data);
    final visible = data.catalogSpecies.map((pokemon) => pokemon.id).toSet();
    sections.json('common', {
      'species': [
        for (final pokemon in data.species.values)
          [
            pokemon.id,
            pokemon.dexID,
            pokemon.name,
            pokemon.type,
            pokemon.stats.toJson(),
            visible.contains(pokemon.id),
            forms.of(pokemon.id).index,
          ],
      ],
      'types': data.types.values.map((type) => type.toJson()).toList(),
      'caps': _packCaps(data.caps),
      'sprites': {
        for (final entry in data.sprites.entries)
          entry.key: [
            _range(pack, entry.value.image),
            _range(pack, entry.value.shiny),
            entry.value.color,
            entry.value.shinyColor,
          ],
      },
    });
    for (final mode in GameMode.values) {
      final trainerDex = TrainerDexCatalog.fromData(data, mode: mode);
      sections.json(_trainerSection(mode), {
        'entries': trainerDex.entries
            .map((entry) => _packEntry(entry, pack))
            .toList(),
        'titles': {
          for (final row in trainerDex.chapters.entries)
            '${row.key}': row.value.cap.title,
        },
      });
    }
    for (final mode in GameMode.values) {
      final areas = AreaCatalog.fromData(data, mode: mode);
      sections.json(_areaSection(mode), _packAreaList(areas.areaList));
    }
    if (await _stamp(source) != stamp) return false;

    final header = utf8.encode(
      jsonEncode({
        'format': _format,
        'revision': source.revision,
        'sourceSize': stamp.size,
        'sourceModified': stamp.modified,
        'sprites': File(spritePackPath(source.path, data.source.json))
            .uri
            .pathSegments
            .last,
        'sections': sections.ranges,
      }),
    );
    final prefix = ByteData(4)..setUint32(0, header.length, Endian.little);
    final destination = _sidecar(source);
    final pending = File('${destination.path}.pending');
    final buffer = BytesBuilder(copy: false)
      ..add(prefix.buffer.asUint8List())
      ..add(header)
      ..add(sections.bytes.takeBytes());
    await pending.writeAsBytes(buffer.takeBytes(), flush: true);
    if (await _stamp(source) != stamp) {
      await pending.delete();
      return false;
    }
    await pending.rename(destination.path);
    return true;
  } catch (error) {
    debugPrint('Could not prepare startup page cache: $error');
    return false;
  }
}

JsonMap _packEntry(TrainerDexEntry entry, Uint8List pack) => {
  'id': entry.id,
  'areaId': entry.areaId,
  'areaName': entry.areaName,
  'stage': entry.stageId,
  'classification': entry.classification,
  'conditions': entry.conditions,
  'incomplete': entry.conditionsIncomplete,
  'rounds': [
    for (final battle in entry.battle.sequence)
      {
        'id': battle.id,
        'format': battle.format,
        'trainers': [
          for (final trainer in battle.trainers)
            [
              trainer.id,
              trainer.name,
              _range(pack, trainer.sprite),
              trainer.isPartner,
              [
                for (final member in trainer.pokemon)
                  [
                    member.speciesId,
                    member.displaySpeciesId,
                    member.level,
                    member.shiny,
                  ],
              ],
            ],
        ],
      },
  ],
};

TrainerDexEntry _trainerEntry(JsonMap row, Uint8List portraits) {
  final rounds = [
    for (final battle in jsonObjects(row['rounds']))
      AreaTrainerBattle(
        id: battle['id'] as String,
        format: battle['format'] as String,
        trainers: [
          for (final trainer
              in (battle['trainers'] as List).cast<List<Object?>>())
            AreaTrainerPreview(
              id: trainer[0] as int,
              name: trainer[1] as String,
              sprite: _view(portraits, trainer[2] as List),
              isPartner: trainer[3] as bool,
              pokemon: [
                for (final member in (trainer[4] as List).cast<List<Object?>>())
                  AreaTrainerPokemon(
                    member[0] as int,
                    jsonObject(member[2]),
                    displaySpeciesId: member[1] as int,
                    shiny: member[3] as bool,
                  ),
              ],
            ),
        ],
      ),
  ];
  return TrainerDexEntry(
    id: row['id'] as String,
    areaId: row['areaId'] as String,
    areaName: row['areaName'] as String,
    stageId: row['stage'] as int,
    classification: row['classification'] as String,
    conditions: jsonStrings(row['conditions']),
    conditionsIncomplete: row['incomplete'] as bool,
    battle: rounds.first.withFollowing(rounds.skip(1).toList()),
  );
}
