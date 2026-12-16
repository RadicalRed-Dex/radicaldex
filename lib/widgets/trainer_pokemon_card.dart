import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/services/trainer_detail.dart';
import 'package:radicaldex/widgets/ability_modal.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/move_modal.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';
import 'package:radicaldex/models/stat.dart';

/// Returns [background] tinted red when the Pokémon has a [status].
Color trainerStatusSurface(Color background, String? status) => status == null
    ? background
    : Color.alphaBlend(
        CustomThemeData.encounterRed.withValues(alpha: .19),
        background,
      );

/// Sprite of a trainer or a Pokémon, with a status badge.
class TrainerSprite extends StatelessWidget {
  /// Creates a sprite from PNG [bytes].
  const TrainerSprite(
    this.bytes, {
    required this.size,
    this.status,
    this.fallback = Icons.catching_pokemon,
    super.key,
  });

  /// PNG bytes, or `null` to show [fallback].
  final Uint8List? bytes;

  /// Size of the sprite, in logical pixels.
  final double size;

  /// Status shown as a badge, such as `burn`.
  final String? status;

  /// Icon shown when there is no sprite.
  final IconData fallback;

  @override
  Widget build(BuildContext context) {
    final badge = switch (status) {
      'burn' => ('BRN', 'Burned', const Color(0xff873c3f)),
      'poison' => ('PSN', 'Poisoned', const Color(0xff6a3b7a)),
      'toxicPoison' => ('PSN', 'Badly poisoned', const Color(0xff6a3b7a)),
      'frostbite' => ('FRB', 'Frostbitten', const Color(0xff2e6677)),
      'paralysis' => ('PAR', 'Paralyzed', const Color(0xff775b2b)),
      'sleep' => ('SLP', 'Asleep', const Color(0xff4b5671)),
      'freeze' => ('FRZ', 'Frozen', const Color(0xff2e6677)),
      final value? => ('!', value, const Color(0xff594751)),
      null => null,
    };
    final placeholder = Icon(
      fallback,
      size: size * .68,
      color: areaMutedTextColor(context),
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: bytes == null || bytes!.isEmpty
                ? Center(child: placeholder)
                : PixelSnap(
                    child: Image.memory(
                      bytes!,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.none,
                      frameBuilder: AnimatedImage.fadeOnDecode,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => Center(child: placeholder),
                    ),
                  ),
          ),
          if (badge != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Semantics(
                label: badge.$2,
                excludeSemantics: true,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: badge.$3,
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 1,
                    ),
                    child: Text(
                      badge.$1,
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        height: 1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Returns the sprite of a trainer's Pokémon, shiny when it is, or `null` when
/// unknown.
Uint8List? trainerPokemonSprite(TrainerPokemonDetails pokemon) {
  final sprite = pokemon.data.sprites['${pokemon.member.displaySpeciesId}'];
  if (sprite == null) return null;
  return pokemon.member.shiny && sprite.shiny.isNotEmpty
      ? sprite.shiny
      : sprite.image;
}

/// Icon of a move type, from the trainer move type assets.
class TrainerMoveTypeIcon extends StatelessWidget {
  /// Creates the icon of [type].
  const TrainerMoveTypeIcon(this.type, {this.size = 18, super.key});

  /// Type name in lowercase, such as `fire`.
  final String? type;

  /// Size of the icon, in logical pixels.
  final double size;

  /// The types that have an icon in `assets/trainer_move_types`.
  static const types = {
    'normal',
    'fighting',
    'flying',
    'poison',
    'ground',
    'rock',
    'bug',
    'ghost',
    'steel',
    'fire',
    'water',
    'grass',
    'electric',
    'psychic',
    'ice',
    'dragon',
    'dark',
    'fairy',
  };

  @override
  Widget build(BuildContext context) {
    final name = type?.toLowerCase();
    final unknown = Semantics(
      label: 'Variable type',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: CustomThemeData.greyColor,
          shape: BoxShape.circle,
        ),
        child: FittedBox(
          child: Text(
            '?',
            style: TextStyle(fontSize: 12, color: areaTextColor(context)),
          ),
        ),
      ),
    );
    return types.contains(name)
        ? Image.asset(
            'assets/trainer_move_types/$name.png',
            width: size,
            height: size,
            semanticLabel: type,
            errorBuilder: (_, _, _) => unknown,
          )
        : unknown;
  }
}

/// Card of a trainer's Pokémon: sprite, level, item, ability, nature, moves and
/// stats.
class TrainerPokemonCard extends StatefulWidget {
  /// Creates the card of [pokemon].
  const TrainerPokemonCard({required this.pokemon, super.key});

  /// The Pokémon shown.
  final TrainerPokemonDetails pokemon;

  @override
  State<TrainerPokemonCard> createState() => _TrainerPokemonCardState();
}

enum _StatView { stats, iv, ev }

class _TrainerPokemonCardState extends State<TrainerPokemonCard> {
  _StatView _statView = _StatView.stats;

  TrainerPokemonDetails get pokemon => widget.pokemon;

  @override
  Widget build(BuildContext context) {
    return PixelSnap(
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: trainerStatusSurface(
          CustomThemeData.blackColorShade2,
          pokemon.member.initialStatus,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: CustomThemeData.tileBorderColor),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: areaTextColor(context)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(context),
                const SizedBox(height: 12),
                _attributes(context),
                const SizedBox(height: 12),
                _moves(context),
                _stats(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    final species = pokemon.species;
    final foreground = areaTextColor(context);
    final header = Row(
      spacing: 10,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 5,
            children: [
              Text(
                pokemon.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (pokemon.nickname != null && pokemon.nickname != pokemon.name)
                Text(
                  pokemon.name,
                  style: TextStyle(
                    fontSize: 12,
                    color: areaMutedTextColor(context),
                  ),
                ),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    pokemon.levelLabel,
                    style: TextStyle(
                      fontSize: 12,
                      color: areaMutedTextColor(context),
                    ),
                  ),
                  if (species != null)
                    for (final id in species.type)
                      if (pokemon.data.types[id] case final type?)
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: Color.alphaBlend(
                              type.colors.withValues(alpha: .19),
                              CustomThemeData.blackColorShade2,
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 3,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 4,
                              children: [
                                TrainerMoveTypeIcon(type.name, size: 14),
                                Text(
                                  type.name,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: foreground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: const BoxDecoration(),
          child: TrainerSprite(
            trainerPokemonSprite(pokemon),
            size: 52,
            status: pokemon.member.initialStatus,
          ),
        ),
      ],
    );
    if (species == null || router == null) return header;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => router.push('/pokemons/${species.id}'),
      child: header,
    );
  }

  Widget _attributes(BuildContext context) {
    final random = pokemon.randomAbility;
    final abilities = pokemon.abilities;
    final item = pokemon.item;
    const valueStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w700);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              _caption(context, random ? 'Random ability' : 'Ability'),
              if (!random) ...[
                if (abilities.isEmpty) const Text('Unknown', style: valueStyle),
                for (final ability in abilities)
                  InkWell(
                    onTap: () => showAbilityModal(
                      context,
                      data: pokemon.data,
                      entry: ability,
                    ),
                    child: Text(ability.name, style: valueStyle),
                  ),
                if (pokemon.hiddenAbility) _caption(context, 'Hidden'),
              ],
            ],
          ),
        ),
        Expanded(
          child: item == null
              ? const SizedBox.shrink()
              : Container(
                  padding: const EdgeInsets.only(left: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: areaTextColor(context).withValues(alpha: .15),
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      _caption(context, 'Held item'),
                      InkWell(
                        onTap: () => showItemModal(
                          context,
                          data: pokemon.data,
                          item: item,
                        ),
                        child: Row(
                          spacing: 5,
                          children: [
                            if (item.sprite.isNotEmpty)
                              PixelSnap(
                                child: Image.memory(
                                  item.sprite,
                                  width: 17,
                                  height: 17,
                                  filterQuality: FilterQuality.none,
                                  excludeFromSemantics: true,
                                ),
                              ),
                            Flexible(child: Text(item.name, style: valueStyle)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }

  Widget _caption(BuildContext context, String label) => Text(
    label,
    style: TextStyle(fontSize: 11, color: areaMutedTextColor(context)),
  );

  Widget _moves(BuildContext context) {
    final moves = pokemon.movesWithPp;
    if (moves.isEmpty) return _caption(context, 'Moves not specified');
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 6.0;
        final largeText = MediaQuery.textScalerOf(context).scale(12) > 17;
        final width = largeText
            ? constraints.maxWidth
            : (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (move, pp) in moves)
              SizedBox(
                width: width,
                child: Material(
                  color: CustomThemeData.blackColorShade3,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                    side: BorderSide(
                      color: areaMutedTextColor(context).withValues(alpha: .45),
                      width: 1.25,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(5),
                    onTap: () =>
                        showMoveModal(context, data: pokemon.data, move: move),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 38),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 5,
                        ),
                        child: Row(
                          spacing: 6,
                          children: [
                            TrainerMoveTypeIcon(
                              move.hasVariableType
                                  ? null
                                  : pokemon.data.types[move.type]?.name,
                            ),
                            Expanded(
                              child: Text(
                                move.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: areaTextColor(context),
                                ),
                              ),
                            ),
                            if (pp != null)
                              Text(
                                '$pp PP',
                                key: ValueKey(('move-pp', move.id)),
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: areaMutedTextColor(context),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _stats(BuildContext context) {
    final values = switch (_statView) {
      _StatView.stats => pokemon.stats,
      _StatView.iv => pokemon.ivs,
      _StatView.ev => pokemon.evs,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 20),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            SegmentedButton<_StatView>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: _StatView.stats, label: Text('Stats')),
                ButtonSegment(value: _StatView.iv, label: Text('IV')),
                ButtonSegment(value: _StatView.ev, label: Text('EV')),
              ],
              selected: {_statView},
              onSelectionChanged: (selection) =>
                  setState(() => _statView = selection.single),
              style: SegmentedButton.styleFrom(
                textStyle: const TextStyle(fontSize: 11),
                padding: const EdgeInsets.symmetric(horizontal: 7),
                visualDensity: const VisualDensity(vertical: -2),
                foregroundColor: areaMutedTextColor(context),
                selectedForegroundColor: areaTextColor(context),
                selectedBackgroundColor: CustomThemeData.selectedControlColor,
              ),
            ),
            if (_statView == _StatView.stats)
              Tooltip(
                message: pokemon.relative
                    ? 'Assumes your highest-level Pokémon is at the level cap.'
                    : pokemon.statsLevelLabel,
                child: _caption(context, pokemon.statsLevelLabel),
              ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 4.0;
            final minWidth =
                MediaQuery.textScalerOf(context).scale(14) * 2.5 + 2;
            final count = constraints.maxWidth >= 6 * minWidth + 5 * gap
                ? 6
                : 3;
            final cell = (constraints.maxWidth - (count - 1) * gap) / count;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final stat in Stat.displayOrder)
                  Container(
                    width: cell,
                    constraints: const BoxConstraints(minHeight: 56),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: CustomThemeData.blackColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        _caption(context, stat.shortLabel),
                        Text(
                          values[stat.key]?.toString() ?? '—',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: _statColor(context, stat.key),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        if (pokemon.natureName case final String nature)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _caption(context, 'Nature · $nature'),
          ),
      ],
    );
  }

  Color _statColor(BuildContext context, String stat) {
    if (_statView == _StatView.stats) {
      final modifier = pokemon.natureModifier(stat);
      if (modifier > 1) return const Color(0xffa8c498);
      if (modifier < 1) return const Color(0xffd3a0a0);
    }
    return areaTextColor(context);
  }
}

/// The sprites of a team, to pick the Pokémon shown below in the compact
/// layout of the trainer page.
class TrainerTeamLineup extends StatelessWidget {
  /// Creates the lineup of [members], with [selected] highlighted.
  const TrainerTeamLineup({
    required this.members,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  /// The team.
  final List<TrainerPokemonDetails> members;

  /// Index of the Pokémon shown.
  final int selected;

  /// Called with the index of a tapped Pokémon.
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        final scale = MediaQuery.textScalerOf(context).scale(11);
        final columns = constraints.maxWidth < 285 || scale > 16 ? 3 : 6;
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (index, pokemon) in members.indexed)
              SizedBox(
                width: width,
                child: Semantics(
                  label: pokemon.title,
                  selected: selected == index,
                  button: true,
                  child: Material(
                    color: trainerStatusSurface(
                      selected == index
                          ? const Color(0xff424242)
                          : CustomThemeData.blackColorShade2,
                      pokemon.member.initialStatus,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: BorderSide(
                        color: selected == index
                            ? CustomThemeData.darkWhiteColor.withValues(
                                alpha: .65,
                              )
                            : areaTextColor(context).withValues(alpha: .12),
                      ),
                    ),
                    child: InkWell(
                      key: ValueKey(('trainer-member', index)),
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 5,
                          horizontal: 2,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TrainerSprite(
                              trainerPokemonSprite(pokemon),
                              size: (width - 4).clamp(20.0, 40.0).toDouble(),
                              status: pokemon.member.initialStatus,
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                pokemon.levelLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: areaMutedTextColor(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
