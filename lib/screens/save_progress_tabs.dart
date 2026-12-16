import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/save_pokemon.dart';
import 'package:radicaldex/screens/save_page.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/widgets/area_section_heading.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

const _gold = CustomThemeData.encounterYellow;

/// Rounded dark panel used by the Progress and Hall of Fame tabs.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = 14});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: CustomThemeData.blackColorShade2,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: CustomThemeData.tileBorderColor),
    ),
    child: Padding(padding: EdgeInsets.all(padding), child: child),
  );
}

/// A large value with its label under it.
class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.icon, this.valueKey});

  final String label;
  final String value;
  final IconData? icon;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 6,
          children: [
            if (icon != null)
              Icon(icon, size: 16, color: areaMutedTextColor(context)),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: areaMutedTextColor(context),
                ),
              ),
            ),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            key: valueKey,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: areaTextColor(context),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Kanto Gym Leaders and their city, in badge order.
const _gyms = [
  ('Brock', 'Pewter'),
  ('Misty', 'Cerulean'),
  ('Lt. Surge', 'Vermilion'),
  ('Erika', 'Celadon'),
  ('Koga', 'Fuchsia'),
  ('Sabrina', 'Saffron'),
  ('Blaine', 'Cinnabar'),
  ('Giovanni', 'Viridian'),
];

/// Money, badges and Battle Simulator.
class SaveProgressTab extends StatelessWidget {
  /// Creates the tab for [save].
  const SaveProgressTab({required this.save, required this.names, super.key});

  /// The imported save.
  final RadicalRedSave save;

  /// The catalog lookups.
  final SaveNames names;

  @override
  Widget build(BuildContext context) {
    final simulator = save.battleSimulator;
    final badges = save.summary.badges.toSet();
    Widget pair(Widget left, Widget right) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Expanded(child: left),
          Expanded(child: right),
        ],
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        const AreaSectionHeading('Trainer'),
        pair(
          _Figure(
            'Money',
            '₽${formatAmount(save.money)}',
            icon: Icons.payments_outlined,
            valueKey: const ValueKey('save-money'),
          ),
          _Figure(
            'Badges',
            '${badges.length}/8',
            icon: Icons.military_tech_outlined,
          ),
        ),
        const SizedBox(height: 10),
        _Panel(
          padding: 10,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 320 ? 2 : 4;
              final width =
                  (constraints.maxWidth - (columns - 1) * 6) / columns;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (index, (leader, city)) in _gyms.indexed)
                    SizedBox(
                      width: width,
                      child: _Badge(
                        number: index + 1,
                        leader: leader,
                        city: city,
                        obtained: badges.contains(index + 1),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const AreaSectionHeading('Battle Simulator'),
        _Figure(
          'Battle Points',
          formatAmount(simulator.battlePoints),
          icon: Icons.stars_outlined,
          valueKey: const ValueKey('save-bp'),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(
                child: _Figure('Current streak', '${simulator.currentStreak}'),
              ),
              Expanded(
                child: _Figure('Best, Normal', '${simulator.bestNormalStreak}'),
              ),
              Expanded(
                child: _Figure(
                  'Best, Hardcore',
                  '${simulator.bestHardcoreStreak}',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.number,
    required this.leader,
    required this.city,
    required this.obtained,
  });

  final int number;
  final String leader;
  final String city;
  final bool obtained;

  @override
  Widget build(BuildContext context) {
    final muted = areaMutedTextColor(context);
    return Tooltip(
      message: obtained ? '$leader: badge obtained' : '$leader: not yet',
      child: Opacity(
        opacity: obtained ? 1 : .45,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            spacing: 4,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: obtained
                      ? _gold.withValues(alpha: .18)
                      : Colors.transparent,
                  border: Border.all(color: obtained ? _gold : muted),
                ),
                child: obtained
                    ? const Icon(Icons.military_tech, size: 20, color: _gold)
                    : Text('$number', style: TextStyle(color: muted)),
              ),
              Text(
                leader,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: areaTextColor(context),
                ),
              ),
              Text(
                city,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The teams of the Hall of Fame, newest first.
class SaveHallOfFameTab extends StatelessWidget {
  /// Creates the tab for [save].
  const SaveHallOfFameTab({required this.save, required this.names, super.key});

  /// The imported save.
  final RadicalRedSave save;

  /// The catalog lookups.
  final SaveNames names;

  @override
  Widget build(BuildContext context) {
    final teams = save.hallOfFame ?? const [];
    if (teams.isEmpty) {
      return const Center(child: Text('No team in the Hall of Fame yet.'));
    }
    final muted = areaMutedTextColor(context);
    // Newest first: the game appends each team after the previous ones.
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      itemCount: teams.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final i = teams.length - 1 - index;
        return _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Row(
                spacing: 8,
                children: [
                  Icon(
                    Icons.emoji_events,
                    size: 20,
                    color: i == teams.length - 1 ? _gold : muted,
                  ),
                  Expanded(
                    child: Text(
                      'Entry ${i + 1}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: areaTextColor(context),
                      ),
                    ),
                  ),
                  if (i == teams.length - 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _gold.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Latest',
                        style: TextStyle(fontSize: 11, color: _gold),
                      ),
                    ),
                ],
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth < 300 ? 2 : 3;
                  final width =
                      (constraints.maxWidth - (columns - 1) * 6) / columns;
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final pokemon in teams[i])
                        SizedBox(
                          width: width,
                          child: _HallOfFameMember(
                            pokemon: pokemon,
                            names: names,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HallOfFameMember extends StatelessWidget {
  const _HallOfFameMember({required this.pokemon, required this.names});

  final HallOfFamePokemon pokemon;
  final SaveNames names;

  @override
  Widget build(BuildContext context) {
    final species = names.species(pokemon.speciesId);
    final nickname = pokemon.nickname;
    final named = nickname.toUpperCase() != species.toUpperCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CustomThemeData.blackColorShade1,
        borderRadius: BorderRadius.circular(6),
        border: pokemon.isShiny ? Border.all(color: _gold, width: .8) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
        child: Column(
          children: [
            names.speciesSprite(
              pokemon.speciesId,
              shiny: pokemon.isShiny,
              size: 52,
            ),
            Text(
              named ? nickname : species,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: areaTextColor(context),
              ),
            ),
            for (final line in [if (named) species, 'Lv. ${pokemon.level}'])
              Text(
                line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: areaMutedTextColor(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
