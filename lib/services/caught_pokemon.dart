import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/save_progress.dart';
import 'package:radicaldex/services/settings.dart';

/// The Pokémon marked as caught and the species shown shiny, each stored in
/// its own Hive box of species IDs.
///
/// The boxes are opened by `CatalogStore.open`. A singleton: every
/// `CaughtPokemon()` call returns the same instance.
class CaughtPokemon {
  CaughtPokemon._();
  static final _instance = CaughtPokemon._();

  /// Returns the shared [CaughtPokemon] instance.
  factory CaughtPokemon() => _instance;

  /// Name of the box of caught Pokémon.
  static const String boxName = 'pokedexBox';

  /// Name of the box of the species shown shiny.
  static const String shinyBoxName = 'shinyBox';

  static Box<bool> get _caught => Hive.box<bool>(boxName);
  static Box<bool> get _shiny => Hive.box<bool>(shinyBoxName);

  /// Notifies when the caught mark or the shiny choice of species [key]
  /// changes, or when the imported save's progress changes.
  Listenable watch(int key) => Listenable.merge([
    _caught.listenable(keys: [key]),
    _shiny.listenable(keys: [key]),
    if (Settings.isOpen)
      Settings.listenable(const [
        SettingKey.importedSave,
        SettingKey.applySaveProgress,
        SettingKey.hideNotCaught,
      ]),
  ]);

  /// Whether the species [key] is marked as caught, or caught in the
  /// imported save when its progress is applied.
  bool isCaught(int key) =>
      _caught.containsKey(key) ||
      SaveProgress.isCaught(CatalogStore().tryGetDexData(), key);

  /// How the sprite of species [key] is shown.
  ///
  /// Only "Hide not caught" makes silhouettes. With it and the progress of
  /// the imported save, a species seen or caught is shown and a species
  /// never seen is a silhouette; without save progress, every species that
  /// is not marked caught is a silhouette. Without it, every species is
  /// shown and only the caught mark differs.
  SpriteVisibility spriteVisibility(int key) {
    if (!Settings.flag(SettingKey.hideNotCaught) || isCaught(key)) {
      return SpriteVisibility.shown;
    }
    final seen =
        SaveProgress.save != null &&
        SaveProgress.isSeen(CatalogStore().tryGetDexData(), key);
    return seen ? SpriteVisibility.shown : SpriteVisibility.silhouette;
  }

  /// Whether the species [key] is shown shiny. This choice is independent of
  /// the caught mark.
  bool isShiny(int key) => _shiny.get(key) ?? false;

  /// Shows the species [key] shiny or not, without changing its caught mark.
  Future<void> setShiny(int key, bool isShiny) =>
      isShiny ? _shiny.put(key, true) : _shiny.delete(key);

  /// Marks the species [key] as caught, or removes the mark.
  Future<void> setCaught(int key, bool caught) =>
      caught ? _caught.put(key, true) : _caught.delete(key);
}
