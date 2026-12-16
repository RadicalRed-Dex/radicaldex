import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/trainer_dex.dart';

/// A group of trainer teams that share a name and a sprite in the Battle
/// Simulator.
class BattleSimulatorOpponent {
  /// Creates the group of [trainerIds], whose teams are built on first
  /// access.
  BattleSimulatorOpponent(this.trainerIds, this._loadTeams);

  /// The trainers of the group, in Trainer Dex order. The first one names the
  /// group in links.
  final List<int> trainerIds;

  final List<TrainerDexEntry> Function() _loadTeams;

  /// The teams of this opponent, built on first access.
  late final teams = _loadTeams();
}

/// Battle Simulator data: location, unlock conditions, BP shop, streak rewards
/// and opponents.
class BattleSimulatorCatalog {
  static const _view = ViewKey<BattleSimulatorCatalog>('battle simulator');

  BattleSimulatorCatalog._(this.data, this.row) {
    final catalog = data.source;
    areaId = row['areaId'] as String;
    areaName = catalog.areas[areaId]!['name'] as String;
    unlock = {
      for (final alternative in catalog.availability(row).alternatives)
        ...AcquisitionDisplay(data).conditions(null, alternative),
    }.join(' · ');
    final acquisitions = catalog.acquisitions;
    shop =
        acquisitions
            .where(
              (source) =>
                  source.currency == 'BP' &&
                  source.method == 'purchase' &&
                  source.price != null &&
                  source.areaIds.contains(areaId),
            )
            .toList()
          ..sort((a, b) => a.price!.compareTo(b.price!));
    streakRewards = [
      for (final source in acquisitions)
        if (source.kind == AcquisitionKind.pokemon &&
            source.unlockAreaIds.contains(areaId) &&
            source.availability.alternatives
                .expand((alternative) => alternative.requirements)
                .any(
                  (condition) =>
                      condition is ConsecutiveWinsRequirement &&
                      condition.activity == 'battleSimulator',
                ))
          source,
    ];
  }

  /// Returns the cached Battle Simulator data of [data], or `null` when the
  /// catalog has none.
  static BattleSimulatorCatalog? read(DexData data) {
    final row = data.source.battleSimulator;
    if (row == null) return null;
    return data.views.of(_view, () => BattleSimulatorCatalog._(data, row));
  }

  /// The catalog.
  final DexData data;

  /// The raw `battleSimulator` record of the catalog.
  final JsonMap row;

  /// ID and name of the simulator area, and its unlock conditions.
  late final String areaId, areaName, unlock;

  /// Items sold for BP, sorted by price, and Pokémon rewarded for win streaks.
  late final List<Acquisition> shop, streakRewards;
  final _opponents = <bool, List<BattleSimulatorOpponent>>{};
  late final _trainers = AreaTrainerCatalog(data);

  /// Returns the teams of every opponent for the given mode.
  List<List<TrainerDexEntry>> opponents(bool hardcore) => [
    for (final group in opponentGroups(hardcore)) group.teams,
  ];

  /// Returns the opponent of the given mode whose group starts with
  /// [trainerId], or `null`.
  BattleSimulatorOpponent? opponent(int trainerId, {required bool hardcore}) =>
      opponentGroups(hardcore)
          .where((group) => group.trainerIds.first == trainerId)
          .firstOrNull;

  /// Returns the opponents of the given mode, grouped by name and sprite, in
  /// Trainer Dex order.
  List<BattleSimulatorOpponent> opponentGroups(bool hardcore) =>
      _opponents.putIfAbsent(hardcore, () {
        final catalog = data.source;
        final members = jsonInts(
          row['trainerPools']?[hardcore ? 'hardcore' : 'normal'],
        );
        final membership = members.toSet();
        final order = {
          for (final entry in catalog.trainerDexEntries)
            if (membership.contains(entry['trainerId']))
              entry['trainerId'] as int,
          ...members,
        };
        final stage = catalog.postgameStageId ?? 17;
        final groups = <(String, Object?), List<int>>{};
        for (final id in order) {
          final trainer = catalog.trainerRow(id);
          if (trainer == null ||
              !_trainers.hasTeamForMode(id, mode: _mode(hardcore))) {
            continue;
          }
          final name = areaTrainerName(
            (trainer['displayName'] ?? trainer['name']) as String,
          );
          (groups[(name, trainer['spriteId'])] ??= []).add(id);
        }
        return [
          for (final ids in groups.values)
            BattleSimulatorOpponent(ids, () => _teams(ids, hardcore, stage)),
        ];
      });

  static GameMode _mode(bool hardcore) =>
      hardcore ? GameMode.hardcore : GameMode.normal;

  List<TrainerDexEntry> _teams(List<int> ids, bool hardcore, int stage) {
    final entries = <TrainerDexEntry>[];
    for (final id in ids) {
      for (final (index, team)
          in _trainers.teamsForMode(id, mode: _mode(hardcore)).indexed) {
        final entryId = 'simulator:$id:$index';
        entries.add(
          TrainerDexEntry(
            id: entryId,
            areaId: areaId,
            areaName: areaName,
            stageId: stage,
            classification: 'standard',
            // The simulator runs its own battle script. Zone rules and partners
            // from the ordinary encounters do not belong to this preview.
            battle: AreaTrainerBattle(
              id: entryId,
              format: '',
              trainers: [team],
            ),
            conditions: const [],
          ),
        );
      }
    }
    return entries;
  }
}
