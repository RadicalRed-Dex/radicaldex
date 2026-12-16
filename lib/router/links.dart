import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/raid_catalog.dart';

/// Returns the route of the area at [index] in the catalog, optionally opened
/// on [section].
String areaPath(int index, {AreaSection? section}) =>
    '/areas/$index${section == null ? '' : '?section=${section.name}'}';

/// Returns the route of an area found by [id] first, then by a unique [name],
/// or `null` when no area matches.
String? areaLocationPath(
  DexData data, {
  String? id,
  String? name,
  AreaSection? section,
}) {
  if (id != null) {
    final index = data.areas.indexWhere((area) => area.id == id);
    if (index >= 0) return areaPath(index, section: section);
  }
  final index = name == null ? null : AreaCatalog.uniqueAreaIndex(data, name);
  return index == null ? null : areaPath(index, section: section);
}

/// Returns the route of the cheat code page for [code], URL-encoded.
String codePath(String code) => '/codes/${Uri.encodeComponent(code)}';

/// Returns the Care Packages route, optionally filtered by area ID and item
/// name.
String carePackagesPath({String? areaId, String? item}) =>
    areaId == null && item == null
    ? '/care-packages'
    : Uri(
        path: '/care-packages',
        queryParameters: {'area': ?areaId, 'item': ?item},
      ).toString();

/// Returns the Battle Simulator route, optionally opened on the rewards tab or
/// in hardcore mode.
String battleSimulatorPath({bool rewards = false, bool hardcore = false}) =>
    !rewards && !hardcore
    ? '/battle-simulator'
    : Uri(
        path: '/battle-simulator',
        queryParameters: {
          if (rewards) 'tab': 'rewards',
          if (hardcore) 'mode': 'hardcore',
        },
      ).toString();

/// Returns the route of the Trainer Dex entry [id] of the area [areaId] in
/// [mode].
String trainerDexPath(String areaId, String id, GameMode mode) =>
    '/trainers/${Uri.encodeComponent(areaId)}/${Uri.encodeComponent(id)}'
    '?mode=${mode.name}';

/// Returns the route of the battle [battleId] of the area at [areaIndex], as
/// its area page lists it in [mode].
String areaTrainerPath(int areaIndex, String battleId, GameMode mode) =>
    '/areas/$areaIndex/trainers/${Uri.encodeComponent(battleId)}'
    '?mode=${mode.name}';

/// Returns the route of the Battle Simulator opponent whose group starts with
/// [trainerId].
String simulatorOpponentPath(int trainerId, {required bool hardcore}) =>
    '/battle-simulator/opponents/$trainerId'
    '${hardcore ? '?mode=hardcore' : ''}';

/// Returns the route of a raid den, optionally preselecting the boss
/// [speciesId].
String raidPath(RaidDen den, {int? speciesId}) =>
    '/raids/${den.areaId}/${den.stars}${speciesId == null ? '' : '?boss=$speciesId'}';

/// Returns the route of the raid den with [stars] in an area found by [areaId],
/// or by [areaName] when the ID is unknown.
///
/// Returns `null` when no den matches.
String? raidLocationPath(
  DexData data,
  String? areaId,
  String areaName,
  int stars, {
  int? speciesId,
}) {
  final den = RaidCatalog.fromData(data).entries
      .where(
        (den) =>
            (areaId == null
                ? den.areaName == areaName
                : den.areaId == areaId) &&
            den.stars == stars,
      )
      .firstOrNull;
  return den == null ? null : raidPath(den, speciesId: speciesId);
}
