import 'dart:convert';
import 'dart:typed_data';

import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/settings.dart';

/// The save imported by the user, kept in the settings box.
///
/// The whole file is stored, so that later versions can read more of it
/// (party, boxes, bag) without a new import.
abstract final class ImportedSave {
  /// Whether the randomizers of the imported save change the catalog
  /// screens. On by default; off when the settings are closed.
  static bool get applyRandomizers =>
      Settings.isOpen &&
      Settings.flag(SettingKey.applySaveRandomizers, defaultValue: true);

  /// Whether the save enables a species randomizer that may affect the
  /// catalog. Available before the full catalog and its tables are loaded.
  static bool get hasSpeciesRandomizer {
    if (!applyRandomizers) return false;
    final summary = load()?.summary;
    return summary != null &&
        (summary.speciesRandomizer || summary.scaledRandomizer);
  }

  /// Turns the randomizers of the imported save on or off in the catalog.
  static Future<void> setApplyRandomizers(bool enabled) =>
      Settings.setFlag(SettingKey.applySaveRandomizers, enabled);

  static String? _cachedData;
  static RadicalRedSave? _cachedSave;

  /// The imported save, or `null` when there is none or it cannot be read.
  static RadicalRedSave? load() {
    if (!Settings.isOpen) return null;
    final data = Settings.read(SettingKey.importedSave);
    if (data == null) return null;
    if (identical(data, _cachedData)) return _cachedSave;
    RadicalRedSave? save;
    try {
      save = RadicalRedSave.parse(base64Decode(data));
    } on FormatException {
      save = null;
    } on SaveFormatException {
      save = null;
    }
    _cachedData = data;
    _cachedSave = save;
    return save;
  }

  /// The name of the imported file, or `null`.
  static String? get fileName => Settings.read(SettingKey.importedSaveName);

  /// Reads [bytes], stores them and applies the save's Hardcore and Minimal
  /// Grinding modes to the settings. Throws a [SaveFormatException] and
  /// changes nothing when the file cannot be read.
  static Future<SaveSummary> import(Uint8List bytes, String name) async {
    final save = RadicalRedSave.parse(bytes);
    final summary = save.summary;
    final data = base64Encode(bytes);
    await Settings.writeAll({
      SettingKey.importedSave: data,
      SettingKey.importedSaveName: name,
      SettingKey.hardcore: summary.hardcore ? '1' : '0',
      SettingKey.minimalGrinding: summary.minimalGrinding ? '1' : '0',
    });
    _cachedData = Settings.read(SettingKey.importedSave);
    _cachedSave = save;
    return summary;
  }

  /// Forgets the imported save. The settings keep their current values.
  static Future<void> clear() async {
    await Settings.delete([
      SettingKey.importedSave,
      SettingKey.importedSaveName,
    ]);
    _cachedData = null;
    _cachedSave = null;
  }
}
