import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/screens/categories/battle_simulator.dart';
import 'package:radicaldex/screens/categories/care_packages.dart';
import 'package:radicaldex/screens/categories/codes.dart';
import 'package:radicaldex/screens/raid_den_page.dart';
import 'package:radicaldex/screens/trainer_page.dart';
import 'package:radicaldex/services/battle_simulator.dart';
import 'package:radicaldex/services/trainer_detail.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/services/raid_catalog.dart';
import 'package:radicaldex/screens/home.dart';
import 'package:radicaldex/screens/area_page.dart';
import 'package:radicaldex/screens/pokemon_page.dart';
import 'package:radicaldex/screens/save_page.dart';
import 'package:radicaldex/screens/settings_page.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/widgets/catalog_content.dart';
import 'package:radicaldex/widgets/predictive_back_snapshot.dart';

/// Declares every route of the app with go_router.
class AppRouter {
  /// A page with an app bar titled [title], built by [content] once the
  /// catalog is loaded.
  Widget _catalogPage(String title, Widget Function(DexData) content) =>
      CatalogContent(
        content: (data) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: content(data),
        ),
      );

  /// A page of sprites. With [paintSpriteFirst], the route transition never
  /// uses a snapshot, so the sprite is painted as soon as its first frame is
  /// decoded.
  MaterialPage<void> _spritePage(
    BuildContext context,
    GoRouterState state,
    Widget child, {
    bool paintSpriteFirst = false,
  }) {
    final android = usesPredictiveBackSnapshot(context);
    return MaterialPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      allowSnapshotting: !android && !paintSpriteFirst,
      child: android ? PredictiveBackSnapshot(child: child) : child,
    );
  }

  /// A page that says that [what] does not exist, for example after a mode
  /// change or from an old link.
  Widget _notFound(String what) => Scaffold(
    appBar: AppBar(),
    body: Center(child: Text('$what not found.')),
  );

  /// The game mode named by the `mode` query parameter of [state].
  static GameMode _mode(GoRouterState state) =>
      GameMode.values
          .where((mode) => mode.name == state.uri.queryParameters['mode'])
          .firstOrNull ??
      GameMode.normal;

  /// The app's [GoRouter], opened on the Pokédex list.
  late final router = GoRouter(
    initialLocation: '/pokemons',
    observers: [if (FrameProbe.enabled) FrameProbeNavigatorObserver()],
    routes: [
      GoRoute(
        name: 'pokedex',
        path: '/pokemons',
        builder: (context, state) => const Home(),
        routes: [
          GoRoute(
            name: 'pokemon',
            path: ':id',
            pageBuilder: (context, state) => _spritePage(
              context,
              state,
              paintSpriteFirst: true,
              CatalogContent(
                content: (data) {
                  // An invalid or unknown ID, for example from an old
                  // link, shows a message instead of throwing.
                  final id = int.tryParse(state.pathParameters['id'] ?? '');
                  if (id == null || !data.species.containsKey(id)) {
                    return Scaffold(
                      appBar: AppBar(),
                      body: const Center(child: Text('Pokémon not found.')),
                    );
                  }
                  return PokemonPage(speciesId: id);
                },
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        name: 'area',
        path: '/areas/:id',
        pageBuilder: (context, state) => _spritePage(
          context,
          state,
          CatalogContent(
            content: (_) => AreaPage(
              key: state.pageKey,
              areaIndex: int.tryParse(state.pathParameters['id'] ?? '') ?? -1,
              initialSection: AreaSection.values
                  .where(
                    (section) =>
                        section.name == state.uri.queryParameters['section'],
                  )
                  .firstOrNull,
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: 'trainers/:battleId',
            pageBuilder: (context, state) => _spritePage(
              context,
              state,
              paintSpriteFirst: true,
              CatalogContent(
                content: (data) {
                  final index =
                      int.tryParse(state.pathParameters['id'] ?? '') ?? -1;
                  final entry = index < 0 || index >= data.areas.length
                      ? null
                      : TrainerDetailCatalog.findAreaBattle(
                          data,
                          data.areas[index],
                          state.pathParameters['battleId'] ?? '',
                          mode: _mode(state),
                        );
                  return entry == null
                      ? _notFound('Battle')
                      : TrainerPage(data: data, entry: entry);
                },
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/raids/:areaId/:stars',
        pageBuilder: (context, state) => _spritePage(
          context,
          state,
          CatalogContent(
            content: (data) {
              final stars = int.tryParse(state.pathParameters['stars'] ?? '');
              final den = RaidCatalog.fromData(data).entries
                  .where(
                    (den) =>
                        den.areaId == state.pathParameters['areaId'] &&
                        den.stars == stars,
                  )
                  .firstOrNull;
              if (den == null) {
                return Scaffold(
                  appBar: AppBar(title: const Text('Raid Dens')),
                  body: const Center(child: Text('Raid Den not found.')),
                );
              }
              return RaidDenPage(
                data: data,
                initialDen: den,
                initialSpeciesId: int.tryParse(
                  state.uri.queryParameters['boss'] ?? '',
                ),
              );
            },
          ),
        ),
      ),
      GoRoute(
        path: '/trainers/:areaId/:id',
        pageBuilder: (context, state) => _spritePage(
          context,
          state,
          paintSpriteFirst: true,
          CatalogContent(
            content: (data) {
              final entry = TrainerDexCatalog.find(
                data,
                state.pathParameters['areaId'] ?? '',
                state.pathParameters['id'] ?? '',
                mode: _mode(state),
              );
              return entry == null
                  ? _notFound('Battle')
                  : TrainerPage(data: data, entry: entry);
            },
          ),
        ),
      ),
      GoRoute(
        path: '/codes/:code',
        builder: (context, state) => _catalogPage(
          'Codes',
          (data) => CodesPage(data: data, code: state.pathParameters['code']),
        ),
      ),
      GoRoute(
        path: '/care-packages',
        builder: (context, state) => _catalogPage(
          'Care Packages',
          (data) => CarePackagesPage(
            data: data,
            search: state.uri.queryParameters['item'] ?? '',
            onlyAreaId: state.uri.queryParameters['area'],
            openCodes: () {
              final code = data.source.carePackageCode;
              if (code != null) unawaited(context.push(codePath(code)));
            },
          ),
        ),
      ),
      GoRoute(
        path: '/battle-simulator',
        builder: (context, state) => _catalogPage(
          'Battle Simulator',
          (data) => BattleSimulatorPage(
            data: data,
            openRewards: state.uri.queryParameters['tab'] == 'rewards',
            openHardcore: state.uri.queryParameters['mode'] == 'hardcore',
          ),
        ),
        routes: [
          GoRoute(
            path: 'opponents/:trainerId',
            pageBuilder: (context, state) => _spritePage(
              context,
              state,
              paintSpriteFirst: true,
              CatalogContent(
                content: (data) {
                  final hardcore = _mode(state).isHardcore;
                  final opponent = BattleSimulatorCatalog.read(data)?.opponent(
                    int.tryParse(state.pathParameters['trainerId'] ?? '') ?? -1,
                    hardcore: hardcore,
                  );
                  return opponent == null || opponent.teams.isEmpty
                      ? _notFound('Opponent')
                      : TrainerPage.simulator(
                          data: data,
                          simulatorTeams: opponent.teams,
                          hardcore: hardcore,
                        );
                },
              ),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/egg-pools/:id',
        builder: (context, state) =>
            Home(initialEggPoolId: state.pathParameters['id']),
      ),
      GoRoute(
        name: 'save',
        path: '/save',
        builder: (context, state) => CatalogContent(
          content: (data) {
            final save = ImportedSave.load();
            if (save == null) {
              return Scaffold(
                appBar: AppBar(title: const Text('Save')),
                body: const Center(child: Text('No save imported.')),
              );
            }
            return SavePage(save: save, data: data);
          },
        ),
      ),
      GoRoute(
        name: 'settings',
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
        routes: [
          GoRoute(
            path: 'licenses',
            builder: (context, state) => const AppLicensePage(),
          ),
        ],
      ),
    ],
  );
}
