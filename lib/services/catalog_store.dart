import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_cache.dart';
import 'package:radicaldex/services/catalog_metadata.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/startup_page_cache.dart' as page_cache;
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';

class _TrainerListLoad {
  _TrainerListLoad(Future<TrainerDexCatalog?> pending) {
    future = pending.then<TrainerDexCatalog?>(
      (catalog) => ready = catalog,
      onError: (Object error, StackTrace stackTrace) => null,
    );
  }

  late final Future<TrainerDexCatalog?> future;
  TrainerDexCatalog? ready;
}

/// Storage of the catalog: the cache files, the startup pages and the
/// record of the installed catalog (revision, signature, publication
/// number), kept in catalog.meta.json next to the catalog.
///
/// Also opens the Hive boxes of [Settings] and [CaughtPokemon]. A singleton:
/// every `CatalogStore()` call returns the same instance.
class CatalogStore {
  CatalogStore._();
  static final _instance = CatalogStore._();

  /// Returns the shared [CatalogStore] instance.
  factory CatalogStore() => _instance;

  /// Base name of the cache files of the catalog.
  static const String catalogName = 'catalog';

  /// Revision of the catalog import. Raise it when the import changes, so that
  /// the stored catalog and the startup pages are rebuilt once.
  static const int catalogRevision = 2;

  Future<void>? _catalogLoad;
  final _catalog = ValueNotifier<DexData?>(null);
  bool _catalogReady = false;

  /// Whether [setDexData] writes the cache file. False for in-memory test
  /// catalogs.
  bool _persistCatalog = false;

  /// Whether catalog.json holds the catalog in memory. False after
  /// [saveCatalogFile] stored an update for the next launch, and for
  /// in-memory catalogs.
  bool _fileHoldsCatalog = false;
  Future<bool>? _pagePreparation;

  /// First page restored from the startup page cache, or `null` when the full
  /// catalog must be loaded.
  page_cache.StartupPageData? startupPage;

  /// Whether the startup page cache can be used for this launch.
  bool startupPageCacheEnabled = false;

  /// Folder of the catalog cache files, or `null` before [open].
  String? _catalogFolder;

  /// Record of the stored catalog, read by [open].
  CatalogMetadata _metadata = const CatalogMetadata();

  /// Opens the storage: the catalog folder and its record, and the Hive
  /// boxes of the settings and caught Pokémon.
  ///
  /// When [useStartupPage] is true and a matching cache exists, restores
  /// [startupPage] and returns before the full catalog is loaded. Otherwise
  /// loads the catalog.
  Future<void> open({bool useStartupPage = false}) async {
    await StartupTrace.measureAsync('storage.path', Hive.initFlutter);
    _catalogFolder = await StartupTrace.measureAsync(
      'storage.catalog_path',
      _openCatalogFolder,
    );
    _metadata = await StartupTrace.measureAsync(
      'storage.catalog_metadata',
      () => CatalogMetadata.read(_metadataPath!),
    );
    if (!Hive.isBoxOpen(CaughtPokemon.boxName)) {
      // Storage opened again after Hive.close(): the catalog is read again
      // with it.
      _catalog.value = null;
      _catalogReady = false;
      _persistCatalog = false;
    }

    await StartupTrace.measureAsync('storage.catches', () async {
      await _openBox<bool>(CaughtPokemon.boxName);
      await _openBox<bool>(CaughtPokemon.shinyBoxName);
    });
    await StartupTrace.measureAsync(
      'storage.settings',
      () => _openBox<String>(Settings.boxName),
    );
    startupPage = null;
    startupPageCacheEnabled = useStartupPage && _catalogFolder != null;
    if (startupPageCacheEnabled && !_catalogReady && hasCurrentRevision) {
      final section = switch (Settings.lastCategory) {
        DexCategories.pokedex => page_cache.StartupSection.pokedex,
        DexCategories.trainers => page_cache.StartupSection.trainers,
        DexCategories.areas => page_cache.StartupSection.areas,
        _ => null,
      };
      if (section != null &&
          (section != page_cache.StartupSection.trainers ||
              !ImportedSave.hasSpeciesRandomizer)) {
        startupPage = await StartupTrace.measureAsync(
          'bootstrap.page_cache_read',
          () => page_cache.readStartupPage(
            _catalogPath!,
            catalogRevision,
            section,
            mode: Settings.gameMode,
          ),
        );
        if (startupPage != null) {
          StartupTrace.mark('bootstrap.page_cache_hit');
          return;
        }
      }
    }
    await ensureCatalogLoaded();
  }

  /// Reads the catalog cache file once. Concurrent calls share the same
  /// pending load.
  Future<void> ensureCatalogLoaded() {
    final pending = _catalogLoad;
    if (pending != null) return pending;
    if (_catalogReady) return Future.value();
    return _catalogLoad = StartupTrace.measureAsync(
      'storage.catalog',
      _openCatalogCache,
    ).whenComplete(() => _catalogLoad = null);
  }

  /// Builds the startup page cache from the current catalog file in a
  /// background isolate.
  ///
  /// Returns `true` when the cache is ready, `false` when it is disabled or
  /// could not be written.
  Future<bool> prepareStartupPages() async {
    final path = _catalogPath;
    if (!startupPageCacheEnabled || path == null || !hasCurrentCatalog) {
      return false;
    }
    return _pagePreparation ??= page_cache
        .prepareStartupPages(path, catalogRevision)
        .whenComplete(() => _pagePreparation = null);
  }

  /// Returns the trainer list already prepared for [data] in [mode], or
  /// `null`.
  TrainerDexCatalog? preparedTrainerList(DexData data, GameMode mode) {
    final signature = _trainerListRandomizer(data)?.signature;
    return _trainerLists(data)[(mode, signature)]?.ready;
  }

  static SaveRandomizer? _trainerListRandomizer(DexData data) {
    final randomizer = SaveRandomizer.current(data);
    return randomizer?.speciesPool == null ? null : randomizer;
  }

  /// Prepares, in a background isolate, the trainer list of [data] for
  /// [mode].
  ///
  /// Returns `null` when the startup page cache is disabled. Concurrent calls
  /// for the same mode and randomizer share one load.
  Future<TrainerDexCatalog?>? prepareTrainerList(DexData data, GameMode mode) {
    if (!startupPageCacheEnabled || data.source.isPartial) return null;
    final randomizer = _trainerListRandomizer(data);
    final loads = _trainerLists(data);
    return loads.putIfAbsent((mode, randomizer?.signature), () {
      // The worker reads catalog.json itself rather than receive the JSON
      // tree, whose copy would block this thread.
      final path =
          identical(data, tryGetDexData()) &&
              hasCurrentCatalog &&
              _fileHoldsCatalog
          ? _catalogPath
          : null;
      return _TrainerListLoad(
        page_cache
            .prepareTrainerList(
              data,
              path: path,
              revision: catalogRevision,
              mode: mode,
              randomizer: randomizer,
            )
            .then(
              (catalog) => path == null || identical(data, tryGetDexData())
                  ? catalog
                  : null,
            ),
      );
    }).future;
  }

  static const _trainerListsView =
      ViewKey<Map<(GameMode, Object?), _TrainerListLoad>>('trainer list loads');
  static const _areaListsView = ViewKey<Map<GameMode, AreaList>>(
    'prepared area lists',
  );

  static Map<(GameMode, Object?), _TrainerListLoad> _trainerLists(
    DexData data,
  ) => data.views.of(_trainerListsView, () => {});

  static Map<GameMode, AreaList> _preparedAreaLists(DexData data) =>
      data.views.of(_areaListsView, () => <GameMode, AreaList>{});

  /// Returns the area list prepared by [warmAreaLists] for [mode], or `null`.
  AreaList? preparedAreas(DexData data, GameMode mode) =>
      _preparedAreaLists(data)[mode];

  /// Reads the area lists of every mode from the startup page cache so that
  /// mode switches are instant.
  Future<void> warmAreaLists(DexData data) async {
    if (!startupPageCacheEnabled || !hasCurrentCatalog) return;
    final path = _catalogPath;
    if (path == null) return;
    final lists = _preparedAreaLists(data);
    // The current mode first, then the others.
    for (final mode in {Settings.gameMode, ...GameMode.values}) {
      if (lists.containsKey(mode)) continue;
      final page = await page_cache.readStartupPage(
        path,
        catalogRevision,
        page_cache.StartupSection.areas,
        mode: mode,
      );
      final list = page?.areas;
      if (!identical(tryGetDexData(), data)) return;
      if (list != null) lists[mode] = list;
    }
  }

  Future<void> _openBox<T>(String name) async {
    if (Hive.isBoxOpen(name)) return;
    await Hive.openBox<T>(name);
  }

  Future<void> _openCatalogCache() async {
    if (_catalogReady) return;
    final directory = _catalogFolder;
    final cached = directory == null
        ? null
        : await loadCachedCatalog(directory, catalogName);
    StartupTrace.mark('cache.publish');
    _catalog.value = cached;
    _catalogReady = true;
    _persistCatalog = directory != null;
    _fileHoldsCatalog = cached != null;
  }

  /// Returns the folder of the catalog cache files: Application Support, as
  /// the catalog can be downloaded again. The settings and caught Pokémon stay
  /// in Documents with Hive.
  static Future<String> _openCatalogFolder() async {
    final folder = await getApplicationSupportDirectory();
    await folder.create(recursive: true);
    return folder.path;
  }

  String? get _metadataPath {
    final directory = _catalogFolder;
    return directory == null
        ? null
        : '$directory${Platform.pathSeparator}catalog.meta.json';
  }

  String? get _catalogPath {
    final directory = _catalogFolder;
    return directory == null
        ? null
        : '$directory${Platform.pathSeparator}catalog.json';
  }

  /// Returns the current catalog. Throws a [StateError] when it is not loaded.
  DexData getDexData() =>
      _catalog.value ?? (throw StateError('The catalog is not loaded.'));

  /// Returns the current catalog, or `null` when it is not loaded.
  DexData? tryGetDexData() => _catalog.value;

  /// The current catalog, for widgets that rebuild when it is replaced.
  ValueListenable<DexData?> get catalogListenable => _catalog;

  /// Whether the catalog cache has been read, even if it was empty.
  bool get isCatalogLoaded => _catalogReady;

  /// Uses [data] as the catalog, in memory only, without reading or writing
  /// the cache file.
  @visibleForTesting
  void useMemoryCatalog([DexData? data]) {
    _catalog.value = data;
    _catalogReady = true;
    _persistCatalog = false;
    _fileHoldsCatalog = false;
  }

  /// Stores [data] as the current catalog, in the cache files and in
  /// memory.
  ///
  /// [bytes] are the data.json bytes [data] was read from. When omitted, the
  /// catalog is encoded again.
  ///
  /// Throws an [ArgumentError] for the partial catalog of the startup page
  /// cache, which has no data.json source.
  Future<void> setDexData(DexData data, {Uint8List? bytes}) async {
    final directory = _persistCatalog ? _catalogFolder : null;
    if (directory != null) {
      await _save(directory, data, bytes);
    }
    _catalog.value = data;
    _catalogReady = true;
    _fileHoldsCatalog = directory != null;
  }

  /// Whether the stored catalog was imported with the current import
  /// revision. Unlike [hasCurrentCatalog], the catalog does not need to be
  /// loaded.
  bool get hasCurrentRevision => _metadata.revision == catalogRevision;

  /// Whether the stored catalog uses the current import revision, and is
  /// loaded.
  bool get hasCurrentCatalog => hasCurrentRevision && tryGetDexData() != null;

  /// Saves [data], read from the data.json [bytes], to the cache file without
  /// replacing the catalog in memory. The screens use it from the next launch.
  Future<void> saveCatalogFile(DexData data, {Uint8List? bytes}) async {
    final directory = _catalogFolder;
    if (directory == null) return setDexData(data, bytes: bytes);
    await _save(directory, data, bytes);
    _fileHoldsCatalog = false;
  }

  static Future<void> _save(String directory, DexData data, Uint8List? bytes) {
    if (data.source.isPartial) {
      throw ArgumentError('The partial startup catalog cannot be saved.');
    }
    return saveCachedCatalog(
      directory,
      catalogName,
      bytes ?? utf8.encode(jsonEncode(data.source.json)),
      data.source.sprites.bytes,
    );
  }

  /// Records that the stored catalog uses [revision], the current import
  /// revision by default.
  @visibleForTesting
  Future<void> markCurrentRevision({int revision = catalogRevision}) =>
      _saveMetadata(_metadata.copyWith(revision: revision));

  /// Records the [signature] and publication [version] of the catalog that
  /// was just saved with the current import revision.
  Future<void> recordInstalledCatalog({
    required String signature,
    required int version,
  }) => _saveMetadata(
    _metadata.copyWith(
      revision: catalogRevision,
      signature: signature,
      version: version,
    ),
  );

  /// The signature of the stored catalog, or `null` before the first download.
  String? getCatalogSignature() => _metadata.signature;

  /// The publication number of the stored catalog, or 0 when none was
  /// recorded.
  int getCatalogVersion() => _metadata.version;

  /// The last refused catalog signature, or `null`.
  String? getRejectedSignature() => _metadata.rejectedSignature;

  /// Stores [signature] as the last refused catalog signature.
  Future<void> setRejectedSignature(String signature) =>
      _saveMetadata(_metadata.copyWith(rejectedSignature: signature));

  /// Forgets what was recorded about the stored catalog.
  @visibleForTesting
  Future<void> clearCatalogMetadata() => _saveMetadata(const CatalogMetadata());

  Future<void> _saveMetadata(CatalogMetadata metadata) async {
    _metadata = metadata;
    final path = _metadataPath;
    if (path != null) await metadata.write(path);
  }
}
