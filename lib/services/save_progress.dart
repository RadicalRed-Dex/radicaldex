import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/settings.dart';

/// How the catalog shows the sprite of a species.
enum SpriteVisibility {
  /// The sprite in colour.
  shown,

  /// A silhouette, with "Hide not caught": never seen in the imported save,
  /// or not caught without save progress.
  silhouette,
}

/// The progress of the imported save shown in the catalog: the Pokédex
/// seen and caught, and the defeated trainers.
abstract final class SaveProgress {
  /// Whether the catalog shows the progress of the imported save. On by
  /// default; off when the settings are closed.
  static bool get apply =>
      Settings.isOpen &&
      Settings.flag(SettingKey.applySaveProgress, defaultValue: true);

  /// Turns the progress of the imported save on or off in the catalog.
  static Future<void> setApply(bool enabled) =>
      Settings.setFlag(SettingKey.applySaveProgress, enabled);

  /// The imported save when its progress is applied, or `null`.
  static RadicalRedSave? get save => apply ? ImportedSave.load() : null;

  /// Whether species [speciesId] is caught in the save. Forms share the bit
  /// of their National Pokédex number.
  static bool isCaught(DexData? data, int speciesId) {
    final caught = save?.pokedexCaught;
    if (caught == null || data == null) return false;
    return caught.contains(data.source.nationalDexId(speciesId));
  }

  /// Whether species [speciesId] is seen or caught in the save.
  static bool isSeen(DexData? data, int speciesId) {
    final current = save;
    if (current == null || data == null) return false;
    final number = data.source.nationalDexId(speciesId);
    return current.pokedexSeen.contains(number) ||
        current.pokedexCaught.contains(number);
  }

  /// Whether trainer [trainerId] is defeated in the save.
  static bool isTrainerDefeated(int trainerId) =>
      save?.isTrainerDefeated(trainerId) ?? false;
}
