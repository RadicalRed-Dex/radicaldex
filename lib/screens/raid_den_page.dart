import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/raid_catalog.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';

/// A row of raid stars, such as ★★★ or a ★★–★★★★ range.
class RaidStars extends StatelessWidget {
  /// Creates a row of [stars] stars, or a range up to [endStars].
  const RaidStars(this.stars, {this.endStars, this.size = 16, super.key});

  /// Star count, or start of the range.
  final int stars;

  /// End of the range, if any.
  final int? endStars;

  /// Size of each star, in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final last = endStars ?? stars;
    final isRange = last > stars;
    final color = CustomThemeData.encounterYellow;
    final star = Icon(Icons.star_rounded, size: size, color: color);
    return Semantics(
      label: isRange
          ? '$stars to $last stars'
          : '$stars ${stars == 1 ? 'star' : 'stars'}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < stars; i++) star,
            if (isRange) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  '–',
                  style: TextStyle(color: color, fontSize: size),
                ),
              ),
              for (var i = 0; i < last; i++) star,
            ],
          ],
        ),
      ),
    );
  }
}

/// Detail page of a raid den: its star bands, bosses and drops.
class RaidDenPage extends StatefulWidget {
  /// Creates the page of [initialDen].
  const RaidDenPage({
    required this.data,
    required this.initialDen,
    this.initialSpeciesId,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// The den the page opens on.
  final RaidDen initialDen;

  /// ID of the boss selected when the page opens, if any.
  final int? initialSpeciesId;

  @override
  State<RaidDenPage> createState() => _RaidDenPageState();
}

class _RaidDenPageState extends State<RaidDenPage> {
  late final List<RaidBand> _bands = RaidCatalog.fromData(widget.data)
      .bandsFor(widget.initialDen.areaId);
  late RaidBand _band = _bands.firstWhere(
    (band) => band.contains(widget.initialDen.stars),
    orElse: () => _bands.first,
  );
  late int _bossIndex = _initialBossIndex();

  int _initialBossIndex() {
    final index = _band.bosses.indexWhere(
      (boss) => boss.species.id == widget.initialSpeciesId,
    );
    return index < 0 ? 0 : index;
  }

  void _selectBand(RaidBand band) {
    final speciesId = _band.bosses.elementAtOrNull(_bossIndex)?.species.id;
    final nextIndex = band.bosses.indexWhere(
      (boss) => boss.species.id == speciesId,
    );
    setState(() {
      _band = band;
      _bossIndex = nextIndex < 0 ? 0 : nextIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    final boss = _band.bosses.elementAtOrNull(_bossIndex);
    final area = areaLocationPath(
      widget.data,
      id: widget.initialDen.areaId,
      section: AreaSection.pokemon,
    );
    final router = GoRouter.maybeOf(context);
    final foreground = areaTextColor(context);
    final muted = areaMutedTextColor(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
              children: [
                InkWell(
                  onTap: area == null || router == null
                      ? null
                      : () => router.push(area),
                  child: Text(
                    widget.initialDen.areaName,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      decoration: area != null && router != null
                          ? TextDecoration.underline
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: RaidStars(
                    _band.minStars,
                    endStars: _band.maxStars,
                    key: const ValueKey('raid-rating'),
                  ),
                ),
                if (_bands.length > 1) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final band in _bands)
                        ChoiceChip(
                          key: ValueKey((
                            'raid-tier',
                            band.minStars,
                            band.maxStars,
                          )),
                          label: RaidStars(
                            band.minStars,
                            endStars: band.maxStars,
                            size: 13,
                          ),
                          showCheckmark: false,
                          selected: identical(band, _band),
                          backgroundColor: CustomThemeData.blackColorShade2,
                          selectedColor: CustomThemeData.selectedControlColor,
                          side: BorderSide(
                            color: foreground.withValues(alpha: .18),
                          ),
                          onSelected: (selected) {
                            if (selected) _selectBand(band);
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    for (final tier in _band.tiers)
                      Text(
                        '${_band.tiers.length > 1 ? '${tier.stars}★ · ' : ''}'
                        'Lv. ${tier.levelRange.$1}–${tier.levelRange.$2}',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pokémon',
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${_band.bosses.length}',
                      style: TextStyle(color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _bossSelector(),
                if (boss != null) ...[
                  const SizedBox(height: 12),
                  PokemonTile(
                    key: ValueKey(boss.species.id),
                    species: boss.species,
                    sprites: widget.data.sprites,
                    types: widget.data.types,
                  ),
                  if (boss.loot.isEmpty)
                    Text(
                      'No raid loot listed.',
                      style: TextStyle(color: muted),
                    ),
                  for (final loot in boss.loot)
                    ItemTile(
                      item: loot.item,
                      data: widget.data,
                      compact: true,
                      valueText: '${loot.probability}%',
                      probability: loot.probability,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bossSelector() => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 5.0;
      final columns = constraints.maxWidth < 270 ? 3 : 5;
      final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (index, boss) in _band.bosses.indexed)
            SizedBox(
              width: width,
              child: Semantics(
                label: boss.species.name,
                selected: index == _bossIndex,
                button: true,
                child: Material(
                  color: index == _bossIndex
                      ? CustomThemeData.selectedControlColor
                      : CustomThemeData.blackColorShade2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: InkWell(
                    key: ValueKey(('raid-boss', boss.species.id)),
                    borderRadius: BorderRadius.circular(7),
                    onTap: () => setState(() => _bossIndex = index),
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Center(
                        child: TrainerSprite(
                          widget.data.sprites['${boss.species.id}']?.image,
                          size: (width - 10).clamp(18.0, 42.0).toDouble(),
                        ),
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
