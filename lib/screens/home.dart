import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/screens/categories/abilitydex.dart';
import 'package:radicaldex/screens/categories/areadex.dart';
import 'package:radicaldex/screens/categories/battle_simulator.dart';
import 'package:radicaldex/screens/categories/care_packages.dart';
import 'package:radicaldex/screens/categories/codes.dart';
import 'package:radicaldex/screens/categories/trainerdex.dart';
import 'package:radicaldex/screens/categories/itemdex.dart';
import 'package:radicaldex/screens/categories/movedex.dart';
import 'package:radicaldex/screens/categories/naturedex.dart';
import 'package:radicaldex/screens/categories/pokedex.dart';
import 'package:radicaldex/screens/categories/raid_dex.dart';
import 'package:radicaldex/screens/categories/wonder_egg_pools.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/services/startup_page_cache.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/widgets/custom_drawer.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/load_failure.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/pokedex_modal.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/type_filter_columns.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';

/// Home screen: the drawer, the search bar and the selected category list.
class Home extends StatefulWidget {
  /// Creates the home screen.
  const Home({this.initialEggPoolId, super.key});

  /// ID of the Wonder Egg pool to open, when the screen is reached from an egg
  /// pool link.
  final String? initialEggPoolId;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final CatalogStore store;
  late final Api api;

  late Future<DexData> dexData;
  StartupPageData? _prepared;
  Completer<void>? _catalogStart;
  bool _presented = false;
  bool showSearch = false;
  late DexCategories lastCategory;

  bool get _showsPokemonList => lastCategory.listsPokemon;

  int filterType = -1;
  int secondFilterType = -1;
  int moveFilterType = -1;
  int moveFilterCategory = -1;

  final _searchBarFocusNode = FocusNode();
  final _searchBarController = TextEditingController();

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    api = Api();

    lastCategory = widget.initialEggPoolId == null
        ? Settings.lastCategory
        : DexCategories.wonderEggPools;
    if (widget.initialEggPoolId == null) _prepared = store.startupPage;
    if (_prepared != null) _catalogStart = Completer<void>();
    dexData = _loadCatalog();
  }

  Future<DexData> _loadCatalog() async {
    final start = _catalogStart;
    if (start != null) {
      await start.future;
      StartupTrace.event('bootstrap.background_catalog_start');
    }
    final data = await api.getDataDex();
    if (start != null) StartupTrace.event('bootstrap.background_catalog_ready');
    return data;
  }

  StartupPageData? get _preparedForPage {
    final preview = _prepared;
    if (preview == null) return null;
    if (lastCategory == DexCategories.pokedex && preview.forms != null) {
      return preview;
    }
    if (lastCategory == DexCategories.areas && preview.areas != null) {
      return preview;
    }
    final trainers = preview.trainers;
    if (lastCategory == DexCategories.trainers &&
        trainers != null &&
        trainers.mode == Settings.gameMode) {
      return preview;
    }
    return null;
  }

  void _contentWillRender() {
    final category = lastCategory;
    StartupTrace.firstContent(
      category.name,
      onBenchmarkSwitch: (name) {
        final destination = DexCategories.values
            .where((page) => page.name == name)
            .firstOrNull;
        if (mounted && destination != null && destination != lastCategory) {
          _selectCategory(destination);
        }
      },
    );
    if (_presented && !StartupTrace.enabled) return;
    final first = !_presented;
    _presented = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && lastCategory == category) {
        StartupTrace.endPageSwitch(category.name);
      }
      if (first) {
        // Submit the first content frame before starting I/O and isolate work
        // for the full catalog. The same future is shared by every page.
        unawaited(Future<void>(_warmup));
      }
    });
  }

  Future<void> _warmup() async {
    final start = _catalogStart;
    if (start != null && !start.isCompleted) start.complete();
    if (_prepared != null) {
      StartupTrace.event('bootstrap.page_cache_ready');
    }
    final prepare = _prepared == null && store.startupPageCacheEnabled;
    if (!store.startupPageCacheEnabled && !FrameProbe.enabled) return;
    try {
      final data = await dexData;
      if (prepare && await store.prepareStartupPages()) {
        StartupTrace.event('bootstrap.page_cache_ready');
      }
      try {
        final mode = Settings.gameMode;
        final trainers = _prepared?.trainers?.mode == mode
            ? null
            : store.prepareTrainerList(data, mode);
        await Future.wait<void>([
          store.warmAreaLists(data),
          if (trainers != null) trainers.then<void>((_) {}),
        ]);
      } finally {
        FrameProbe.startupFinished();
      }
    } catch (_) {
      // The active page owns the catalog loading error and its retry UI.
    }
  }

  @override
  void dispose() {
    _searchBarFocusNode.dispose();
    _searchBarController.dispose();
    super.dispose();
  }

  void _selectCategory(DexCategories category) {
    FrameProbe.mark('category.select', category.name);
    StartupTrace.beginPageSwitch(
      category.name,
      waited: store.tryGetDexData() == null,
    );
    setState(() {
      _searchBarController.clear();
      showSearch = false;
      lastCategory = category;
    });
  }

  Future<void> showPokedexModal() async {
    final sort = await showModalBottomSheet<PokedexSort>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => PokedexModal(),
    );
    if (sort == null) return;
    await Settings.setPokedexSortOrder(sort.order);
    await Settings.setPokedexSortType(sort.type);
    if (mounted) setState(() {});
  }

  Future<void> showTypeModal() async {
    final forMoves = lastCategory == DexCategories.moves;
    final value = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => CustomModal(
        title: 'Select type',
        less: true,
        child: FutureBuilder(
          future: _preparedForPage?.forms == null
              ? dexData
              : Future.value(_preparedForPage!.data),
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              final data = snapshot.data!;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  16 + MediaQuery.paddingOf(context).bottom,
                ),
                child: !forMoves
                    ? TypeFilterColumns(
                        // The ROM's typeless slot, used by Struggle, is not
                        // a selectable standard type.
                        types: data.types.values
                            .where((type) => type.id != 9)
                            .toList(),
                        first: filterType,
                        second: secondFilterType,
                        onChanged: (first, second) {
                          if (!mounted) return;
                          setState(() {
                            filterType = first;
                            secondFilterType = second;
                          });
                        },
                      )
                    : Column(
                        children:
                            [
                                  DexTypes(
                                    id: -1,
                                    name: 'All Types',
                                    color: '#595959',
                                    matchup: [],
                                  ),
                                  // The ROM's typeless slot, used by Struggle,
                                  // is not a selectable standard type.
                                  ...data.types.values.where(
                                    (type) => type.id != 9,
                                  ),
                                ]
                                .map(
                                  (type) => GestureDetector(
                                    onTap: () {
                                      context.pop<int>(type.id);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: type.colors,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.all(
                                                6.0,
                                              ),
                                              child: Text(
                                                type.name.toUpperCase(),
                                                style: TextStyle(
                                                  color: CustomThemeData
                                                      .whiteColor,
                                                  fontWeight: FontWeight.w500,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                      ),
              );
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'The catalog is unavailable.',
                  style: TextStyle(color: CustomThemeData.whiteColor),
                ),
              );
            }
            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
    if (value != null && mounted) {
      setState(() {
        if (forMoves) {
          moveFilterType = value;
        } else {
          filterType = value;
        }
      });
    }
  }

  Future<void> showMoveCategoryModal() async {
    final value = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => CustomModal(
        title: 'Select category',
        less: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              // Category names from `damageCategories` of data.json.
              for (final entry in [
                (-1, 'All Categories'),
                ...?store.tryGetDexData()?.splits.indexed,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(entry.$1),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: entry.$1 == -1
                            ? CustomThemeData.greyColor
                            : moveCategoryColors[entry.$1],
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        entry.$2.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: CustomThemeData.whiteColor,
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (value != null && mounted) setState(() => moveFilterCategory = value);
  }

  Widget _speedDialLabel(String label) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    constraints: BoxConstraints(
      maxWidth: (MediaQuery.sizeOf(context).width - 120)
          .clamp(48.0, 200.0)
          .toDouble(),
    ),
    decoration: BoxDecoration(
      color: CustomThemeData.blackColorShade1,
      borderRadius: BorderRadius.circular(6),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withAlpha(50),
          blurRadius: 1,
          spreadRadius: 1,
          offset: const Offset(2, 2),
        ),
      ],
    ),
    child: Text(label, style: const TextStyle(color: Colors.white)),
  );

  /// Closes the search bar and clears its text, showing the whole list again.
  void _closeSearch() {
    setState(() {
      showSearch = false;
      _searchBarController.clear();
    });
  }

  /// Opens the search bar, or closes and clears it when it is open.
  void _toggleSearch() {
    if (showSearch) {
      _closeSearch();
    } else {
      setState(() => showSearch = true);
      // Autofocus alone is not reliable when the field comes back, so the
      // keyboard is requested once the field is built.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && showSearch) _searchBarFocusNode.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsFlutterBinding.ensureInitialized();
    // The system back button first closes an open or applied search, and only
    // leaves the app when the full list is shown.
    return PopScope(
      canPop: !showSearch && _searchBarController.text.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: Builder(
            builder: (BuildContext context) {
              return IconButton(
                icon: showSearch
                    ? const Icon(Icons.arrow_back)
                    : const Icon(Icons.menu),
                onPressed: () {
                  if (showSearch) {
                    _closeSearch();
                  } else {
                    Scaffold.of(context).openDrawer();
                  }
                },
                tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
              );
            },
          ),
          title: showSearch
              ? Container(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: CustomThemeData.controlOutlineColor,
                      ),
                    ),
                  ),
                  child: TextField(
                    focusNode: _searchBarFocusNode,
                    autofocus: true,
                    controller: _searchBarController,
                    onChanged: (value) {
                      setState(() {
                        _searchBarController.text = value;
                      });
                    },
                    style: TextStyle(color: CustomThemeData.whiteColor),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      hintText: lastCategory.searchHint,
                      hintStyle: TextStyle(color: CustomThemeData.whiteColor),
                      suffixIcon: _searchBarController.value.text.isEmpty
                          ? null
                          : GestureDetector(
                              onTap: () {
                                setState(() {
                                  _searchBarController.text = '';
                                });
                              },
                              child: Icon(
                                Icons.close,
                                color: CustomThemeData.darkWhiteColor,
                              ),
                            ),
                      suffixIconConstraints: BoxConstraints(maxWidth: 40),
                    ),
                    cursorColor: CustomThemeData.darkWhiteColor,
                  ),
                )
              : Text(
                  lastCategory.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          actions: [
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              // Settings can change what the list shows, so it is rebuilt on
              // return.
              onPressed: () => context.push<void>('/settings').then((_) {
                if (mounted) setState(() {});
              }),
            ),
          ],
        ),
        drawer: CustomDrawer(
          category: lastCategory,
          onCategorySelected: _selectCategory,
        ),
        body: DefaultTextStyle.merge(
          style: TextStyle(color: Colors.black.withValues(alpha: 0.5)),
          child: FutureBuilder(
            future: dexData,
            builder: (context, snapshot) {
              final preview = _preparedForPage;
              if (preview != null) {
                _contentWillRender();
                if (preview.areas case final areas?) {
                  return AreaDexPage(
                    data: snapshot.data,
                    prepared: areas,
                    search: _searchBarController.text,
                  );
                }
                return _buildContent(
                  preview.data!,
                  preview: preview,
                  full: snapshot.data,
                );
              }
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return LoadFailure(
                  message: 'Could not load the catalog. Check your connection.',
                  onRetry: () => setState(() {
                    dexData = _loadCatalog();
                  }),
                );
              }
              StartupTrace.mark('home.catalog_ready');
              _contentWillRender();
              return _buildContent(snapshot.data!);
            },
          ),
        ),
        floatingActionButton:
            _showsPokemonList || lastCategory == DexCategories.moves
            ? SpeedDial(
                overlayOpacity: 0,
                childrenButtonSize: Size(48, 40),
                childMargin: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 16,
                ),
                childPadding: const EdgeInsets.only(right: 8),
                spacing: 16,
                children: [
                  SpeedDialChild(
                    child: const Icon(
                      Icons.search,
                      color: Colors.white,
                      size: 22,
                    ),
                    backgroundColor: CustomThemeData.blackColorShade1,
                    labelWidget: _speedDialLabel('Search'),
                    onTap: _toggleSearch,
                  ),

                  SpeedDialChild(
                    child: lastCategory == DexCategories.moves
                        ? const Icon(
                            Icons.category_outlined,
                            color: Colors.white,
                            size: 20,
                          )
                        : SvgPicture.asset(
                            'assets/sort.svg',
                            width: 20,
                            colorFilter: ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcATop,
                            ),
                          ),
                    backgroundColor: CustomThemeData.blackColorShade1,
                    foregroundColor: Colors.white,
                    labelWidget: _speedDialLabel(
                      lastCategory == DexCategories.moves
                          ? 'Filter by category'
                          : 'Sort by...',
                    ),
                    onTap: () => unawaited(
                      lastCategory == DexCategories.moves
                          ? showMoveCategoryModal()
                          : showPokedexModal(),
                    ),
                  ),
                  SpeedDialChild(
                    child: Icon(Icons.water_drop_outlined),
                    backgroundColor: CustomThemeData.blackColorShade1,
                    foregroundColor: Colors.white,
                    labelWidget: _speedDialLabel('Filter by type'),
                    onTap: () => unawaited(showTypeModal()),
                  ),
                ],
                activeChild: Center(
                  child: Icon(Icons.unfold_less, size: 28, color: Colors.white),
                ),
                child: Center(
                  child: SvgPicture.asset(
                    'assets/pokeball.svg',
                    width: 20,
                    colorFilter: ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcATop,
                    ),
                  ),
                ),
              )
            : lastCategory == DexCategories.battleSimulator
            ? null
            : FloatingActionButton(
                tooltip: 'Search',
                onPressed: _toggleSearch,
                child: const Icon(Icons.search, color: Colors.white, size: 26),
              ),
      ),
    );
  }

  Widget _buildContent(
    DexData data, {
    StartupPageData? preview,
    DexData? full,
  }) {
    final search = _searchBarController.text;
    return switch (lastCategory) {
      DexCategories.pokedex => PokedexPage(
        data: data,
        preparedForms: preview?.forms,
        search: search,
        sortOrder: Settings.pokedexSortOrder,
        sortType: Settings.pokedexSortType,
        filterType: filterType,
        secondFilterType: secondFilterType,
      ),
      DexCategories.items => ItemDexPage(search: search),
      DexCategories.natures => NatureDexPage(search: search),
      DexCategories.abilities => AbilityDexPage(search: search),
      DexCategories.moves => MoveDexPage(
        search: search,
        type: moveFilterType,
        category: moveFilterCategory,
      ),
      DexCategories.areas => AreaDexPage(data: data, search: search),
      DexCategories.trainers => TrainerDexPage(
        data: preview == null ? data : full,
        prepared: preview?.trainers,
        search: search,
      ),
      DexCategories.codes => CodesPage(data: data),
      DexCategories.battleSimulator => BattleSimulatorPage(data: data),
      DexCategories.carePackages => CarePackagesPage(
        data: data,
        search: search,
        openCodes: () {
          final code = data.source.carePackageCode;
          if (code != null) unawaited(context.push(codePath(code)));
        },
      ),
      DexCategories.raidDens => RaidDexPage(data: data, search: search),
      DexCategories.wonderEggPools => WonderEggPoolsPage(
        data: data,
        initialPoolId: widget.initialEggPoolId,
        search: search,
        sortOrder: Settings.pokedexSortOrder,
        sortType: Settings.pokedexSortType,
        filterType: filterType,
        secondFilterType: secondFilterType,
      ),
    };
  }
}
