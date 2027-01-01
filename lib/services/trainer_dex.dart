import 'dart:convert';

import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/randomizer.dart';

/// One battle of the Trainer Dex: the trainers fought, where, from which stage,
/// and under which conditions.
class TrainerDexEntry {
  /// Creates a Trainer Dex entry.
  const TrainerDexEntry({
    required this.id,
    required this.areaId,
    required this.areaName,
    required this.stageId,
    required this.classification,
    required this.battle,
    required this.conditions,
    this.conditionsIncomplete = false,
  });

  /// Unique entry ID, area ID and name, and classification (`standard`,
  /// `puzzle`, `optionalPlus` or `optional`).
  final String id, areaId, areaName, classification;

  /// Progression stage from which the battle is listed.
  final int stageId;

  /// The battle, with its following rounds.
  final AreaTrainerBattle battle;

  /// Conditions of the battle, as short labels.
  final List<String> conditions;

  /// Whether the source marks the conditions as incomplete.
  final bool conditionsIncomplete;

  /// Whether the entry is hidden unless "Show all trainers" is enabled.
  bool get hiddenByDefault => classification == 'optional';

  /// Badge shown on the entry ("Puzzle" or "Optional"), or `null` for standard
  /// battles.
  String? get badge => switch (classification) {
    'puzzle' => 'Puzzle',
    'optionalPlus' || 'optional' => 'Optional',
    _ => null,
  };

  /// Whether [query] (lowercase) matches the area, a condition, or the name or
  /// ID of an opponent. An empty query matches every entry.
  bool matches(String query) =>
      query.isEmpty ||
      areaName.toLowerCase().contains(query) ||
      conditions.any((c) => c.toLowerCase().contains(query)) ||
      battle.sequence.any(
        (b) => b.trainers.any(
          (t) =>
              !t.isPartner &&
              (t.name.toLowerCase().contains(query) || '${t.id}' == query),
        ),
      );
}

/// The JSON controls order and optional status; teams and conditions come from
/// the same mode-aware projection as Area. No inferred ordering by team level.
class TrainerDexCatalog {
  static const _view = ViewKey<TrainerDexCatalog>('trainer dex');

  TrainerDexCatalog._(
    this.data,
    this.mode, {
    String? onlyAreaId,
    SaveRandomizer? randomizer,
  }) : isPreview = false {
    final areaTrainers = AreaTrainerCatalog(data, randomizer: randomizer);
    final areas = {for (final area in data.areas) area.id: area};
    final order = data.source.trainerDexEntries;
    final groups = <String, List<AreaTrainerGroup>>{};
    final metadata = {
      for (final row in order)
        (row['areaId'] as String, row['trainerId'] as int): row,
    };
    final seen = <String>{};
    final variants = <String, int>{};
    final entries = <TrainerDexEntry>[];
    for (final row in order) {
      final areaId = row['areaId'] as String;
      if (onlyAreaId != null && onlyAreaId != areaId) continue;
      final area = areas[areaId];
      if (area == null) continue;
      final available = groups.putIfAbsent(
        areaId,
        () => areaTrainers.groupsForArea(area, mode: mode),
      );
      for (final group in available) {
        for (final battle in group.battles) {
          final opponents = [
            for (final round in battle.sequence)
              for (final trainer in round.trainers)
                if (!trainer.isPartner) trainer.id,
          ];
          if (!opponents.contains(row['trainerId'])) continue;
          final identity = jsonEncode([
            areaId,
            battle.recordId ?? battle.id,
            opponents,
            group.conditions,
          ]);
          final signature = jsonEncode([
            identity,
            for (final round in battle.sequence)
              for (final trainer in round.trainers)
                [trainer.id, trainer.teamSignature],
          ]);
          if (!seen.add(signature)) continue;
          final variant = variants.update(
            identity,
            (value) => value + 1,
            ifAbsent: () => 0,
          );
          // A grouped fight is optional only if every opponent is optional.
          final categories = [
            for (final id in opponents)
              metadata[(areaId, id)]?['classification'] ?? 'standard',
          ];
          final classification = categories.contains('standard')
              ? 'standard'
              : categories.contains('puzzle')
              ? 'puzzle'
              : categories.contains('optionalPlus')
              ? 'optionalPlus'
              : 'optional';
          entries.add(
            TrainerDexEntry(
              id: '$identity:$variant',
              areaId: areaId,
              areaName: area.name,
              stageId: row['stageId'] as int,
              classification: classification,
              battle: battle,
              conditionsIncomplete: group.conditionsIncomplete,
              conditions: List.unmodifiable(
                group.conditions.where(
                  (c) => classification != 'puzzle' || c != 'Puzzle challenge',
                ),
              ),
            ),
          );
        }
      }
    }
    this.entries = List.unmodifiable(entries);
    final titles = <int, String>{
      for (final chapter in data.source.areaChapters)
        for (final cap in [chapter, ...jsonObjects(chapter['additionalCaps'])])
          cap['stageId'] as int: cap['title'] as String,
    };
    chapters = _chapters(data, titles);
  }

  /// Creates a lightweight catalog from entries and chapter titles read from
  /// the startup page cache.
  TrainerDexCatalog.preview(
    this.data,
    this.mode,
    List<TrainerDexEntry> entries,
    Map<int, String> titles,
  ) : isPreview = true {
    this.entries = List.unmodifiable(entries);
    chapters = _chapters(data, titles);
  }

  static Map<int, AreaChapter> _chapters(
    DexData data,
    Map<int, String> titles,
  ) => {
    for (final stage in data.caps)
      stage.id: AreaChapter(
        id: 'trainers-${stage.id}',
        beforeAreaId: '',
        cap: AreaChapterCap(
          stageId: stage.id,
          title: titles[stage.id] ?? stage.name,
        ),
      ),
  };

  /// The catalog.
  final DexData data;

  /// The mode of the list.
  final GameMode mode;

  /// Whether the list was restored from the startup page cache.
  final bool isPreview;

  /// Entries in Trainer Dex order.
  late final List<TrainerDexEntry> entries;

  /// Chapter of each progression stage, keyed by stage ID.
  late final Map<int, AreaChapter> chapters;

  /// Returns the cached Trainer Dex of [data] for [mode], building it on
  /// first use.
  factory TrainerDexCatalog.fromData(
    DexData data, {
    GameMode mode = GameMode.normal,
  }) => TrainerDexCatalog.withRandomizer(
    data,
    mode: mode,
    randomizer: SaveRandomizer.current(data),
  );

  /// Builds the same projection with an explicit save randomizer, including
  /// in background isolates where the settings box is closed.
  factory TrainerDexCatalog.withRandomizer(
    DexData data, {
    required GameMode mode,
    required SaveRandomizer? randomizer,
  }) => data.views.of(
    _view,
    () => TrainerDexCatalog._(data, mode, randomizer: randomizer),
    (mode, randomizer?.signature),
  );

  /// Returns the entries of one area, from the cached catalog when available.
  static Iterable<TrainerDexEntry> entriesForArea(
    DexData data,
    String areaId, {
    required GameMode mode,
  }) {
    final randomizer = SaveRandomizer.current(data);
    final catalog = data.views.built(_view, (mode, randomizer?.signature));
    if (catalog != null) {
      return catalog.entries.where((entry) => entry.areaId == areaId);
    }
    return TrainerDexCatalog._(
      data,
      mode,
      onlyAreaId: areaId,
      randomizer: randomizer,
    ).entries;
  }

  /// Returns the entry [id] of the area [areaId] in [mode], or `null` when it
  /// does not exist, for example in another mode.
  static TrainerDexEntry? find(
    DexData data,
    String areaId,
    String id, {
    required GameMode mode,
  }) => entriesForArea(
    data,
    areaId,
    mode: mode,
  ).where((entry) => entry.id == id).firstOrNull;

  /// Returns the entries that match [query]. Optional entries are left out
  /// unless [showAll] is true.
  List<TrainerDexEntry> search(String? query, {bool showAll = false}) => entries
      .where(
        (e) =>
            (showAll || !e.hiddenByDefault) &&
            e.matches((query ?? '').trim().toLowerCase()),
      )
      .toList(growable: false);
}
