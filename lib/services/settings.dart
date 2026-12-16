import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/models/game_mode.dart';

/// The entries of the settings box. Each value is stored under its [name].
enum SettingKey {
  /// ID of the selected level cap.
  levelCap,

  /// The Hardcore switch.
  hardcore,

  /// The Minimal Grinding switch.
  minimalGrinding,

  /// Whether optional trainers are shown in the trainer list.
  showAllTrainers,

  /// The "Send crash reports" option.
  crashReports,

  /// The "Hide Mega Evolutions" option.
  hideMega,

  /// The "Hide Alternate Forms" option.
  hideAltForms,

  /// The "Hide not caught" option.
  hideNotCaught,

  /// The trainer page layout.
  trainerPageLayout,

  /// The saved scroll position of the trainer list.
  trainerDexPosition,

  /// The last opened category.
  lastCategory,

  /// The Pokédex sort criterion.
  pokedexSortType,

  /// The Pokédex sort order.
  pokedexSortOrder,

  /// The "Use the save's progress" switch.
  applySaveProgress,

  /// The "Apply the randomizers" switch.
  applySaveRandomizers,

  /// The imported save file, in base64.
  importedSave,

  /// The name of the imported save file.
  importedSaveName,
}

/// The user settings, stored as strings in a Hive box.
///
/// The box is opened by `CatalogStore.open`. Screens read the settings and
/// listen to them through this class, never through Hive.
abstract final class Settings {
  /// Name of the box that stores the settings.
  static const String boxName = 'userSettingsBox';

  /// The settings that change the game mode.
  static const gameModeKeys = [SettingKey.hardcore, SettingKey.minimalGrinding];

  /// The settings that change the levels and stats shown: the game mode and
  /// the level cap.
  static const levelKeys = [...gameModeKeys, SettingKey.levelCap];

  static Box<String> get _box => Hive.box<String>(boxName);

  /// Whether the settings box is open.
  static bool get isOpen => Hive.isBoxOpen(boxName);

  /// Notifies when one of [keys], or any setting when `null`, changes.
  static ValueListenable<Object> listenable([Iterable<SettingKey>? keys]) =>
      _box.listenable(keys: keys?.map((key) => key.name).toList());

  /// The stored value of [key], or `null`.
  static String? read(SettingKey key) => _box.get(key.name);

  /// Stores [value] under [key].
  static Future<void> write(SettingKey key, String value) =>
      _box.put(key.name, value);

  /// Stores every value of [values].
  static Future<void> writeAll(Map<SettingKey, String> values) =>
      _box.putAll({for (final e in values.entries) e.key.name: e.value});

  /// Removes [keys].
  static Future<void> delete(Iterable<SettingKey> keys) =>
      _box.deleteAll(keys.map((key) => key.name));

  /// The switch [key], or [defaultValue] when it was never set or the box is
  /// closed.
  static bool flag(SettingKey key, {bool defaultValue = false}) {
    if (!isOpen) return defaultValue;
    final value = read(key);
    return value == null ? defaultValue : value == '1';
  }

  /// Turns the switch [key] on or off.
  static Future<void> setFlag(SettingKey key, bool enabled) =>
      write(key, enabled ? '1' : '0');

  static T _choice<T extends Enum>(SettingKey key, List<T> values, T fallback) {
    final name = read(key);
    return values.where((value) => value.name == name).firstOrNull ?? fallback;
  }

  /// The stored level cap ID, or 0 when none is set.
  static int get levelCap => int.tryParse(read(SettingKey.levelCap) ?? '') ?? 0;

  /// Stores the selected level cap ID.
  static Future<void> setLevelCap(int id) =>
      write(SettingKey.levelCap, id.toString());

  /// The mode of the Hardcore and Minimal Grinding switches. Screens read
  /// this, not the switches.
  static GameMode get gameMode => GameMode.of(
    hardcore: flag(SettingKey.hardcore),
    minimalGrinding: flag(SettingKey.minimalGrinding),
  );

  /// Whether crash reports may be sent. Off until the user turns them on, and
  /// also when the settings cannot be read: nothing leaves the device without
  /// the user's consent.
  static bool get crashReportsEnabled => flag(SettingKey.crashReports);

  /// The trainer page layout. Defaults to [TrainerPageLayout.compact].
  static TrainerPageLayout get trainerPageLayout => _choice(
    SettingKey.trainerPageLayout,
    TrainerPageLayout.values,
    TrainerPageLayout.compact,
  );

  /// Stores the trainer page layout.
  static Future<void> setTrainerPageLayout(TrainerPageLayout layout) =>
      write(SettingKey.trainerPageLayout, layout.name);

  /// The saved scroll position of the trainer list.
  ///
  /// An empty anchor and a zero offset when nothing is saved or the value is
  /// invalid.
  static ({String? anchor, double offset, int? stageId})
  get trainerDexPosition {
    try {
      final value =
          jsonDecode(read(SettingKey.trainerDexPosition) ?? '{}') as Map;
      final offset = (value['offset'] as num?)?.toDouble() ?? 0;
      return (
        anchor: value['anchor'] as String?,
        offset: offset.isFinite ? offset : 0,
        stageId: value['stageId'] as int?,
      );
    } catch (_) {
      return (anchor: null, offset: 0, stageId: null);
    }
  }

  /// Saves the scroll position of the trainer list: the [anchor] row, its
  /// [offset] and the visible [stageId].
  static Future<void> setTrainerDexPosition(
    String anchor,
    double offset, {
    int? stageId,
  }) => write(
    SettingKey.trainerDexPosition,
    jsonEncode({
      'anchor': anchor,
      'offset': offset.isFinite ? offset : 0,
      'stageId': stageId,
    }),
  );

  /// The last opened category. Defaults to [DexCategories.pokedex].
  static DexCategories get lastCategory => _choice(
    SettingKey.lastCategory,
    DexCategories.values,
    DexCategories.pokedex,
  );

  /// Stores the last opened category.
  static Future<void> setLastCategory(DexCategories category) =>
      write(SettingKey.lastCategory, category.name);

  /// The Pokédex sort criterion. Defaults to [SortType.id].
  static SortType get pokedexSortType =>
      _choice(SettingKey.pokedexSortType, SortType.values, SortType.id);

  /// Stores the Pokédex sort criterion.
  static Future<void> setPokedexSortType(SortType type) =>
      write(SettingKey.pokedexSortType, type.name);

  /// The Pokédex sort order. Defaults to [SortOrder.ascending].
  static SortOrder get pokedexSortOrder => _choice(
    SettingKey.pokedexSortOrder,
    SortOrder.values,
    SortOrder.ascending,
  );

  /// Stores the Pokédex sort order.
  static Future<void> setPokedexSortOrder(SortOrder order) =>
      write(SettingKey.pokedexSortOrder, order.name);
}
