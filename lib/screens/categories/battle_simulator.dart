import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/availability.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/battle_simulator.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_section_heading.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/item_value_pill.dart';
import 'package:radicaldex/widgets/trainer_choice_buttons.dart';

/// Battle Simulator page: opponents, BP shop and streak rewards.
class BattleSimulatorPage extends StatefulWidget {
  /// Creates the Battle Simulator page.
  const BattleSimulatorPage({
    required this.data,
    this.openRewards = false,
    this.openHardcore = false,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// Whether the page opens on the rewards tab.
  final bool openRewards;

  /// Whether the page opens in Hardcore mode.
  final bool openHardcore;

  @override
  State<BattleSimulatorPage> createState() => _BattleSimulatorPageState();
}

class _BattleSimulatorPageState extends State<BattleSimulatorPage> {
  late bool _showRewards = widget.openRewards;
  late bool _hardcore = widget.openHardcore;

  @override
  Widget build(BuildContext context) {
    final catalog = BattleSimulatorCatalog.read(widget.data);
    if (catalog == null) {
      return Center(
        child: Text(
          'No Battle Simulator data available.',
          style: TextStyle(color: areaMutedTextColor(context)),
        ),
      );
    }
    final area = areaLocationPath(widget.data, id: catalog.areaId);
    final router = GoRouter.maybeOf(context);
    return Column(
      children: [
        AreaSectionHeading(
          catalog.areaName,
          subtitle: catalog.unlock.isEmpty ? null : catalog.unlock,
          onTap: area == null || router == null
              ? null
              : () => router.push(area),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: TrainerChoiceButtons(
            labels: const ['Opponents', 'Rewards'],
            selected: _showRewards ? 1 : 0,
            onSelect: (index) => setState(() => _showRewards = index == 1),
          ),
        ),
        const Divider(height: 1, indent: 8, endIndent: 8),
        if (!_showRewards)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  'Simulator mode',
                  style: TextStyle(
                    fontSize: 12,
                    color: areaMutedTextColor(context),
                  ),
                ),
                TrainerChoiceButtons(
                  labels: const ['Normal', 'Hardcore'],
                  selected: _hardcore ? 1 : 0,
                  onSelect: (index) => setState(() => _hardcore = index == 1),
                ),
              ],
            ),
          ),
        Expanded(child: _showRewards ? _rewards(catalog) : _opponents(catalog)),
      ],
    );
  }

  Widget _opponents(BattleSimulatorCatalog catalog) {
    final opponents = catalog.opponentGroups(_hardcore);
    return ListView.builder(
      key: PageStorageKey(('simulator-opponents', _hardcore)),
      padding: const EdgeInsets.only(bottom: 20),
      itemCount: opponents.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return AreaSectionHeading(
            opponents.isEmpty ? 'No opponents listed.' : 'Possible opponents',
          );
        }
        final opponent = opponents[index - 1];
        final teams = opponent.teams;
        return AreaTrainerTile(
          key: ValueKey(teams.first.id),
          data: widget.data,
          battle: teams.first.battle,
          conditions: [if (teams.length > 1) '${teams.length} teams'],
          onTap: () => context.push(
            simulatorOpponentPath(
              opponent.trainerIds.first,
              hardcore: _hardcore,
            ),
          ),
        );
      },
    );
  }

  Widget _rewards(BattleSimulatorCatalog catalog) => ListView(
    key: const PageStorageKey('simulator-rewards'),
    padding: const EdgeInsets.only(bottom: 20),
    children: [
      if (catalog.streakRewards.isNotEmpty)
        const AreaSectionHeading('Win streak reward'),
      for (final reward in catalog.streakRewards)
        if (widget.data.species[reward.speciesId] != null)
          _streakReward(reward),
      if (catalog.shop.isNotEmpty) const AreaSectionHeading('BP Shop'),
      for (final source in catalog.shop.where(
        (row) => row.kind == AcquisitionKind.pokemon,
      ))
        if (widget.data.species[source.speciesId] case final species?)
          AreaPokemonTile(
            data: widget.data,
            encounter: AreaEncounter(species, fixedLevel: source.level),
            footer: Align(
              alignment: Alignment.centerRight,
              child: ItemValuePill(text: MoneyCost(source.price!, 'BP').text),
            ),
          ),
      for (final source in catalog.shop.where(
        (row) => row.kind == AcquisitionKind.item,
      ))
        if (widget.data.items[source.itemId] case final item?)
          ItemTile(
            item: item,
            data: widget.data,
            compact: true,
            valueText: MoneyCost(source.price!, 'BP').text,
          ),
    ],
  );

  Widget _streakReward(Acquisition source) {
    final lines = <String>{};
    final region = source.roamingRegion;
    if (region != null) lines.add('Roaming in $region');
    final alternatives = [
      for (final alternative in source.availability.alternatives)
        alternative.requirements,
    ];
    for (final mode in ['normal', 'hardcore']) {
      for (final requirements in alternatives) {
        if (!requirements.contains(SimulatorModeRequirement(mode))) continue;
        for (final r in requirements) {
          if (r is ConsecutiveWinsRequirement &&
              r.activity == 'battleSimulator') {
            final label = mode == 'normal' ? 'Normal' : 'Hardcore';
            lines.add('$label · ${r.value} consecutive wins');
          }
        }
      }
    }
    if (alternatives.isNotEmpty &&
        alternatives.every(
          (reqs) => reqs.any((r) => r is FreeRoamingSlotRequirement),
        )) {
      lines.add('Requires a free roaming slot');
    }
    return AreaPokemonTile(
      data: widget.data,
      encounter: AreaEncounter(
        widget.data.species[source.speciesId]!,
        fixedLevel: source.level,
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 3,
        children: [
          for (final line in lines)
            Text(
              line,
              style: TextStyle(
                fontSize: 13,
                color: Colors.black.withValues(alpha: .75),
              ),
            ),
        ],
      ),
    );
  }
}
