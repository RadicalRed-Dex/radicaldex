import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/screens/raid_den_page.dart';
import 'package:radicaldex/services/raid_catalog.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';

/// List of every raid den.
class RaidDexPage extends StatelessWidget {
  /// Creates the raid den list.
  const RaidDexPage({required this.data, this.search, super.key});

  /// The catalog.
  final DexData data;

  /// Search text from the search bar.
  final String? search;

  @override
  Widget build(BuildContext context) {
    final byStars = <int, List<RaidDen>>{};
    for (final den in RaidCatalog.fromData(data).search(search)) {
      (byStars[den.stars] ??= []).add(den);
    }
    if (byStars.isEmpty) {
      return Center(
        child: Text(
          'No Raid Dens found.',
          style: TextStyle(color: areaMutedTextColor(context)),
        ),
      );
    }

    return CustomScrollView(
      key: const PageStorageKey('raid-dex-scroll'),
      slivers: [
        for (final entry in byStars.entries) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
              child: Semantics(
                header: true,
                child: Column(
                  spacing: 4,
                  children: [
                    RaidStars(entry.key, size: 26),
                    Text(
                      entry.value.first.requirement,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: areaMutedTextColor(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverList.builder(
            itemCount: entry.value.length,
            itemBuilder: (context, index) => _tile(context, entry.value[index]),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    );
  }

  Widget _tile(BuildContext context, RaidDen den) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    child: Material(
      color: CustomThemeData.blackColorShade2,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: ValueKey(('raid-den', den.areaId, den.stars)),
        borderRadius: BorderRadius.circular(8),
        onTap: () => unawaited(context.push(raidPath(den))),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      den.areaName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: areaTextColor(context),
                      ),
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        for (final boss in den.bosses)
                          Tooltip(
                            message: boss.species.name,
                            child: TrainerSprite(
                              data.sprites['${boss.species.id}']?.image,
                              size: 32,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: areaMutedTextColor(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
