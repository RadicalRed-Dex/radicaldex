import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/trainer_detail.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/predictive_back_snapshot.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/trainer_choice_buttons.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Detail page of a trainer battle, with its teams and the team selector.
class TrainerPage extends StatefulWidget {
  /// Creates the page of the battle [entry].
  const TrainerPage({required this.data, required this.entry, super.key})
    : simulatorTeams = const [],
      simulatorHardcore = null;

  /// Creates the page of a Battle Simulator opponent, whose teams are
  /// [simulatorTeams].
  TrainerPage.simulator({
    required this.data,
    required this.simulatorTeams,
    required bool hardcore,
    super.key,
  }) : entry = simulatorTeams.first,
       simulatorHardcore = hardcore;

  /// The catalog.
  final DexData data;

  /// The battle shown when the page opens.
  final TrainerDexEntry entry;

  /// Teams of a Battle Simulator opponent. Empty for ordinary battles.
  final List<TrainerDexEntry> simulatorTeams;

  /// Mode of a Battle Simulator opponent, or `null` for ordinary battles.
  final bool? simulatorHardcore;

  @override
  State<TrainerPage> createState() => _TrainerPageState();
}

class _TrainerPageState extends State<TrainerPage> {
  late final List<TrainerFight> _fights;
  late final String _selectionLabel;
  late TrainerFight _fight;
  late final bool _hardcore;
  int _roundIndex = 0, _teamIndex = 0, _memberIndex = 0;

  DexData get _data => widget.data;

  @override
  void initState() {
    super.initState();
    final mode = Settings.gameMode;
    _hardcore = widget.simulatorHardcore ?? mode.isHardcore;
    if (widget.simulatorHardcore != null) {
      _fights = [
        for (final (index, entry) in widget.simulatorTeams.indexed)
          TrainerFight('Team ${index + 1}')..modes[_hardcore] = entry,
      ];
      _selectionLabel = 'Possible teams';
      _fight = _fights.first;
      return;
    }
    final details = TrainerDetailCatalog(
      _data,
      widget.entry,
      mode: GameMode.of(
        hardcore: _hardcore,
        minimalGrinding: mode.isMinimalGrinding,
      ),
    );
    _selectionLabel = details.selectionLabel;
    _fights = details.fights
        .where((fight) => fight.modes.containsKey(_hardcore))
        .toList(growable: false);
    _fight = details.initial ?? _fights.first;
  }

  void _selectFight(TrainerFight fight) {
    _fight = fight;
    _roundIndex = _teamIndex = _memberIndex = 0;
  }

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: Settings.listenable([SettingKey.trainerPageLayout]),
          builder: (context, _, _) => _buildPage(
            context,
            compact: Settings.trainerPageLayout == TrainerPageLayout.compact,
          ),
        ),
      ),
    );
    if (usesPredictiveBackSnapshot(context)) {
      return PredictiveBackSnapshot(child: page);
    }
    return page;
  }

  Widget _buildPage(BuildContext context, {required bool compact}) {
    final entry = _fight.forMode(_hardcore);
    final rounds = entry.battle.sequence;
    final round = rounds[_roundIndex];
    final leader = round.trainers.first;
    final party = round.trainers[_teamIndex];
    final cap = _data.caps.where((c) => c.id == entry.stageId).firstOrNull;
    final capLevel = widget.simulatorHardcore != null
        ? null
        : _hardcore
        ? cap?.hardcoreCap
        : cap?.normalCap;
    final postGame =
        _data.source.milestones
                .where((m) => m['id'] == _data.source.postgameMilestoneId)
                .firstOrNull?['afterStageId']
            as int? ??
        17;
    final mons = [
      for (final member in party.pokemon)
        TrainerPokemonDetails(
          _data,
          member,
          cap: capLevel,
          postGame: entry.stageId >= postGame,
        ),
    ];
    final effects = trainerBattleLines(
      _data,
      round,
      sequence: rounds.length > 1,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: areaTextColor(context)),
          child: ListView(
            key: const ValueKey('trainer-page-scroll'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _identity(context, entry, leader, capLevel),
              if (_fights.length > 1)
                _picker(
                  context,
                  _selectionLabel,
                  _fights.map((fight) => fight.label).toList(),
                  _fights.indexOf(_fight),
                  (index) => setState(() => _selectFight(_fights[index])),
                ),
              if (rounds.length > 1)
                _picker(
                  context,
                  'Battle',
                  [
                    for (var i = 1; i <= rounds.length; i++)
                      'Battle $i of ${rounds.length}',
                  ],
                  _roundIndex,
                  (index) => setState(() {
                    _roundIndex = index;
                    _teamIndex = _memberIndex = 0;
                  }),
                ),
              if (effects.isNotEmpty) _effects(context, effects),
              if (round.trainers.length > 1)
                _picker(
                  context,
                  'Teams',
                  round.trainers
                      .map((t) => _teamLabel(t, round.trainers))
                      .toList(),
                  _teamIndex,
                  (index) => setState(() {
                    _teamIndex = index;
                    _memberIndex = 0;
                  }),
                ),
              const SizedBox(height: 12),
              _teamHeading(context, round, party, mons.length),
              if (party.equipmentIds.isNotEmpty)
                _equipment(context, party.equipmentIds),
              const SizedBox(height: 8),
              if (mons.isEmpty)
                Text(
                  'Team not specified.',
                  style: TextStyle(color: areaMutedTextColor(context)),
                )
              else if (compact) ...[
                TrainerTeamLineup(
                  members: mons,
                  selected: _memberIndex,
                  onSelect: (index) => setState(() => _memberIndex = index),
                ),
                const SizedBox(height: 10),
                _card(mons[_memberIndex], _memberIndex, compact: true),
              ] else
                for (final (index, member) in mons.indexed) ...[
                  if (index > 0) const SizedBox(height: 12),
                  _card(member, index, compact: false),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(
    TrainerPokemonDetails pokemon,
    int index, {
    required bool compact,
  }) => TrainerPokemonCard(
    key: ValueKey((_fight, _roundIndex, _teamIndex, index, compact)),
    pokemon: pokemon,
  );

  Widget _identity(
    BuildContext context,
    TrainerDexEntry entry,
    AreaTrainerPreview leader,
    int? cap,
  ) {
    final locationPath = widget.simulatorHardcore == null
        ? areaLocationPath(
            _data,
            id: entry.areaId,
            name: entry.areaName,
            section: AreaSection.trainers,
          )
        : battleSimulatorPath(hardcore: _hardcore);
    final router = GoRouter.maybeOf(context);
    final capText = TextStyle(fontSize: 11, color: areaMutedTextColor(context));
    return Row(
      spacing: 10,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: CustomThemeData.blackColorShade2,
            borderRadius: BorderRadius.circular(8),
          ),
          child: TrainerSprite(
            leader.sprite,
            size: 48,
            fallback: Icons.person_outline,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                leader.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  fontFamilyFallback: ['RadicalDexSymbols'],
                ),
              ),
              InkWell(
                onTap: router == null || locationPath == null
                    ? null
                    : () => router.push(locationPath),
                child: Text(
                  widget.simulatorHardcore == null
                      ? entry.areaName
                      : 'Battle Simulator · ${_hardcore ? 'Hardcore' : 'Normal'}',
                  style: TextStyle(
                    fontSize: 13,
                    color: areaMutedTextColor(context),
                    decoration: router != null && locationPath != null
                        ? TextDecoration.underline
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (cap != null && entry.badge != 'Puzzle' || entry.badge != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (cap != null && entry.badge != 'Puzzle') ...[
                Text('Level cap', style: capText),
                Text(
                  '$cap',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ],
              if (entry.badge case final String badge)
                _tag(
                  badge,
                  color: badge == 'Puzzle' ? const Color(0xff4b402c) : null,
                ),
            ],
          ),
      ],
    );
  }

  String _teamLabel(AreaTrainerPreview team, List<AreaTrainerPreview> teams) {
    if (team.isPartner) return 'Partner';
    return teams.where((t) => !t.isPartner).length > 1 ? team.name : 'Opponent';
  }

  Widget _teamHeading(
    BuildContext context,
    AreaTrainerBattle round,
    AreaTrainerPreview party,
    int size,
  ) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 10,
    runSpacing: 3,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      if (round.trainers.length == 1)
        const Text('Team', style: TextStyle(fontWeight: FontWeight.bold))
      else
        Wrap(
          spacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TrainerSprite(
              party.sprite,
              size: 25,
              fallback: Icons.person_outline,
            ),
            Text(
              party.name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontFamilyFallback: ['RadicalDexSymbols'],
              ),
            ),
            if (party.isPartner) _tag('Partner'),
          ],
        ),
      Text(
        '$size Pokémon',
        style: TextStyle(fontSize: 12, color: areaMutedTextColor(context)),
      ),
    ],
  );

  Widget _tag(String label, {Color? color, DexItems? item}) => DecoratedBox(
    decoration: BoxDecoration(
      color: color ?? CustomThemeData.blackColorShade3,
      borderRadius: BorderRadius.circular(5),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      child: Wrap(
        spacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (item != null && item.sprite.isNotEmpty)
            PixelSnap(
              child: Image.memory(
                item.sprite,
                width: 15,
                height: 15,
                excludeFromSemantics: true,
                filterQuality: FilterQuality.none,
              ),
            ),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
    ),
  );

  Widget _equipment(BuildContext context, List<int> ids) => Padding(
    padding: const EdgeInsets.only(top: 7),
    child: Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Equipment',
          style: TextStyle(fontSize: 11, color: areaMutedTextColor(context)),
        ),
        for (final id in ids)
          if (_data.items[id] case final DexItems item)
            InkWell(
              onTap: () => showItemModal(context, data: _data, item: item),
              child: _tag(item.name, item: item),
            ),
      ],
    ),
  );

  Widget _effects(BuildContext context, List<String> effects) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 9),
    decoration: BoxDecoration(
      color: Color.alphaBlend(
        CustomThemeData.progressionColor.withValues(alpha: .09),
        areaCardColor(context),
      ),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(
        color: CustomThemeData.progressionColor.withValues(alpha: .25),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        for (final (index, line) in effects.indexed)
          Text(
            line,
            style: TextStyle(
              fontSize: 12,
              fontWeight: index == 0 ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
      ],
    ),
  );

  Widget _picker(
    BuildContext context,
    String label,
    List<String> options,
    int selected,
    ValueChanged<int> onSelect,
  ) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: areaMutedTextColor(context)),
        ),
        TrainerChoiceButtons(
          labels: options,
          selected: selected,
          onSelect: onSelect,
        ),
      ],
    ),
  );
}
