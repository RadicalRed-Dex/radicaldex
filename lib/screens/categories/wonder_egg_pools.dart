import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/categories/pokedex.dart';
import 'package:radicaldex/services/wonder_egg_pools.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/models/display_options.dart';

/// Wonder Egg pools page: the species of each pool.
class WonderEggPoolsPage extends StatefulWidget {
  /// Creates the Wonder Egg pools page.
  const WonderEggPoolsPage({
    required this.data,
    required this.search,
    required this.sortType,
    required this.sortOrder,
    required this.filterType,
    this.secondFilterType = -1,
    this.initialPoolId,
    super.key,
  });

  /// The catalog.
  final DexData data;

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

  /// Pool shown when the page opens, if any.
  final String? initialPoolId;

  @override
  State<WonderEggPoolsPage> createState() => _WonderEggPoolsPageState();
}

class _WonderEggPoolsPageState extends State<WonderEggPoolsPage> {
  late String? _selectedId = widget.initialPoolId;

  @override
  Widget build(BuildContext context) {
    final pools = WonderEggPool.read(widget.data);
    if (pools.isEmpty) {
      return const Center(child: Text('No Wonder Egg pools available.'));
    }
    final selected =
        pools.where((pool) => pool.id == _selectedId).firstOrNull ??
        pools.first;
    final foreground = areaTextColor(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: IntrinsicHeight(
            child: Row(
              spacing: 6,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final pool in pools)
                  Expanded(
                    child: Semantics(
                      selected: pool.id == selected.id,
                      child: Tooltip(
                        message: pool.name,
                        child: OutlinedButton(
                          key: ValueKey(('wonder-egg-pool', pool.id)),
                          onPressed: () =>
                              setState(() => _selectedId = pool.id),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: foreground,
                            backgroundColor: pool.id == selected.id
                                ? CustomThemeData.selectedControlColor
                                : CustomThemeData.blackColorShade1,
                            side: BorderSide(
                              color: foreground.withValues(alpha: 0.22),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 3,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 44),
                          ),
                          child: Text(
                            pool.label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PokedexPage(
            key: ValueKey(selected.id),
            data: widget.data,
            speciesIds: selected.speciesIds,
            search: widget.search,
            sortType: widget.sortType,
            sortOrder: widget.sortOrder,
            filterType: widget.filterType,
            secondFilterType: widget.secondFilterType,
          ),
        ),
      ],
    );
  }
}
