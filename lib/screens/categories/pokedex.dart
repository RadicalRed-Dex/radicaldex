import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/pokedex_forms.dart';
import 'package:radicaldex/services/startup_trace.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';

/// Pokédex list, searched, filtered by type and sorted.
class PokedexPage extends StatelessWidget {
  /// Creates the Pokédex list.
  const PokedexPage({
    required this.search,
    required this.sortType,
    required this.sortOrder,
    required this.filterType,
    this.secondFilterType = -1,
    this.data,
    this.speciesIds,
    this.preparedForms,
    super.key,
  });

  /// Search text from the search bar.
  final String? search;

  /// Sort criterion.
  final SortType sortType;

  /// Sort order.
  final SortOrder sortOrder;

  /// Type ID filter, or -1 for every type.
  final int filterType;

  /// Second type ID filter, or -1. With [filterType], only Pokémon that have
  /// both types are listed, in either order.
  final int secondFilterType;

  /// Catalog to display. Defaults to the stored catalog.
  final DexData? data;

  /// Species to list instead of the whole Pokédex. The Hide Mega and Hide
  /// Alternate Forms settings do not apply to it.
  final Set<int>? speciesIds;

  /// Form classification restored from the startup page cache, if any.
  final PokedexForms? preparedForms;

  @override
  Widget build(BuildContext context) {
    final store = CatalogStore();
    final catalog = data ?? store.getDexData();
    if (speciesIds != null || !Settings.isOpen) {
      return _list(catalog);
    }
    return ValueListenableBuilder(
      valueListenable: Settings.listenable([
        SettingKey.hideMega,
        SettingKey.hideAltForms,
      ]),
      builder: (context, _, _) => _list(
        catalog,
        hideMega: Settings.flag(SettingKey.hideMega),
        hideAltForms: Settings.flag(SettingKey.hideAltForms),
      ),
    );
  }

  Widget _list(
    DexData data, {
    bool hideMega = false,
    bool hideAltForms = false,
  }) {
    final showSpecies = StartupTrace.measure(
      'pokedex.filter_sort',
      () =>
          _visibleSpecies(data, hideMega: hideMega, hideAltForms: hideAltForms),
    );
    return ListView.builder(
      itemCount: showSpecies.length,
      itemBuilder: (context, index) {
        final measureSprite =
            index == 0 && speciesIds == null && StartupTrace.isRecording;
        if (measureSprite) StartupTrace.mark('pokedex.first_row_build');
        final species = showSpecies[index];
        return PokemonTile(
          key: ValueKey(species.id),
          species: species,
          sprites: data.sprites,
          types: data.types,
          spriteFadeDuration: speciesIds == null
              ? const Duration(milliseconds: 80)
              : null,
          measureStartupSprite: measureSprite,
          shownStat: sortType.statLabel == null ? null : sortType,
        );
      },
    );
  }

  List<DexSpecies> _visibleSpecies(
    DexData data, {
    required bool hideMega,
    required bool hideAltForms,
  }) {
    final subset = speciesIds;
    final query = search?.trim().toLowerCase() ?? '';
    final forms = hideMega || hideAltForms
        ? preparedForms ?? PokedexForms.fromData(data)
        : null;
    final showSpecies = data.catalogSpecies
        .where(
          (species) =>
              (subset == null || subset.contains(species.id)) &&
              (!hideMega || forms!.of(species.id) != PokedexForm.mega) &&
              (!hideAltForms ||
                  forms!.of(species.id) != PokedexForm.alternate) &&
              (filterType == -1 || species.type.contains(filterType)) &&
              (secondFilterType == -1 ||
                  species.type.contains(secondFilterType)) &&
              (species.name.toLowerCase().contains(query) ||
                  species.dexID.toString().startsWith(query)),
        )
        .toList();
    showSpecies.sort((a, b) {
      final sort = switch (sortType) {
        SortType.id => 2 * (a.dexID - b.dexID) + (a.name.compareTo(b.name)),
        SortType.alphabet => a.name.compareTo(b.name),
        _ => sortType.statOf(a)! - sortType.statOf(b)!,
      };
      return (sortOrder == SortOrder.descending) ? -sort : sort;
    });

    return showSpecies;
  }
}
