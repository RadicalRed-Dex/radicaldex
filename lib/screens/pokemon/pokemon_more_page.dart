import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/widgets/info_section.dart';
import 'package:radicaldex/widgets/egg_group_modal.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/gender_ratio_bar.dart';

/// "More" tab of a species: type matchups, breeding, training data and gender
/// ratio.
class PokemonMorePage extends StatefulWidget {
  /// Creates the "More" tab of [species].
  const PokemonMorePage({
    required this.data,
    required this.species,
    required this.colors,
    super.key,
  });

  /// The species shown.
  final DexSpecies species;

  /// The catalog.
  final DexData data;

  /// The five theme shades of the page, from darkest to lightest.
  final List<Color> colors;

  @override
  State<PokemonMorePage> createState() => _PokemonMorePageState();
}

class _PokemonMorePageState extends State<PokemonMorePage> {
  late final darkerColor = widget.colors[0];
  late final darkColor = widget.colors[1];
  late final color = widget.colors[2];
  late final lightColor = widget.colors[3];
  late final lighterColor = widget.colors[4];

  /// The damage multiplier of each attacking type against this species.
  late final List<(double, DexTypes)> sum;

  @override
  void initState() {
    super.initState();
    final types = widget.species.type;
    sum = [
      // The ROM's typeless slot (ID 9, "???"), used by Struggle, is not a
      // real attacking type.
      for (final attacker in widget.data.types.values.where((t) => t.id != 9))
        (
          types.fold(1.0, (product, type) => product * attacker.matchup[type]),
          attacker,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final littleScreen = constraints.maxWidth < 400;
        return ListView(
          padding: EdgeInsets.all(8),
          children: [
            _buildSection(
              title: 'Type matchups',
              child: _buildDamageTaken(littleScreen),
            ),
            SizedBox(height: 16),
            _buildSection(title: 'Growth & EVs', child: _buildTraining()),
            SizedBox(height: 16),
            _buildSection(title: 'Eggs & gender', child: _buildBreeding()),
          ],
        );
      },
    );
  }

  List<List<T>> slices<T>(List<T> list, {int size = 2}) {
    List<List<T>> chunks = [];
    for (var i = 0; i < list.length; i += size) {
      chunks.add(
        list.sublist(i, i + size > list.length ? list.length : i + size),
      );
    }
    return chunks;
  }

  Widget _buildDamageTaken(bool littleScreen) {
    return Column(
      spacing: 16,
      children: [
        _buildTypeBlock(
          'Weak to',
          sum.where((e) => e.$1 > 1).toList(),
          littleScreen,
        ),
        _buildTypeBlock(
          'Resists',
          sum.where((e) => e.$1 > 0 && e.$1 < 1).toList(),
          littleScreen,
        ),
        if (sum.any((e) => e.$1 == 0))
          _buildTypeBlock(
            'Immune',
            sum.where((e) => e.$1 == 0).toList(),
            littleScreen,
          ),
        _buildTypeBlock(
          'Neutral',
          sum.where((e) => e.$1 == 1).toList(),
          littleScreen,
        ),
      ],
    );
  }

  Widget _buildTypeBlock(
    String title,
    List<(double, DexTypes)> typeList,
    bool littleScreen,
  ) {
    final weakness = <double, String>{
      0.0: '× 0',
      0.25: '× ¼',
      0.5: '× ½',
      1.0: '× 1',
      2.0: '× 2',
      4.0: '× 4',
    };

    return Column(
      spacing: 8,
      children: [
        Text(
          title,
          style: TextStyle(color: CustomThemeData.darkWhiteColor, fontSize: 16),
        ),
        ...slices(typeList, size: littleScreen ? 2 : 3).map(
          (e) => Row(
            spacing: 8,
            children: [
              ...e.map(
                (f) => Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: f.$2.colors,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              f.$2.name.toUpperCase(),
                              style: TextStyle(
                                color: CustomThemeData.whiteColor,
                              ),
                              maxLines: 1,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        Container(
                          decoration: BoxDecoration(
                            color: Color.from(
                              alpha: f.$2.colors.a,
                              red: f.$2.colors.r - 0.1,
                              green: f.$2.colors.g - 0.1,
                              blue: f.$2.colors.b - 0.1,
                            ),
                            borderRadius: BorderRadius.horizontal(
                              right: Radius.circular(8),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(6.0),
                            child: Text(
                              weakness[f.$1]!,
                              style: TextStyle(
                                color: CustomThemeData.whiteColor,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String catchRate(int rate) {
    int a = rate ~/ 3;
    int b = 1048560 ~/ sqrt(sqrt(16711680 ~/ a).toInt()).toInt();
    return (100 * pow(b / 65535, 4)).toStringAsFixed(2);
  }

  Widget _buildTraining() {
    // Name and experience at level 100 of each `species.growthRate` value.
    const growthRates = {
      'mediumFast': ('Medium Fast', '1 000 000'),
      'erratic': ('Erratic', '600 000'),
      'fluctuating': ('Fluctuating', '1 640 000'),
      'mediumSlow': ('Medium Slow', '1 059 860'),
      'fast': ('Fast', '800 000'),
      'slow': ('Slow', '1 250 000'),
    };
    final growthRate =
        growthRates[widget.data.source.speciesRow(
          widget.species.id,
        )?['growthRate']] ??
        ('?', '?');
    const evsString = [
      'HP',
      'Attack',
      'Defense',
      'Speed',
      'Sp.Atk.',
      'Sp.Def.',
    ];

    final evMap = widget.species.evs.indexed
        .map<(String, int)?>((e) => e.$2 > 0 ? (evsString[e.$1], e.$2) : null)
        .where((e) => e != null)
        .toList();

    return Column(
      spacing: 16,
      children: [
        Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: CustomThemeData.greyColor,
                        width: 0.8,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(6.0),
                      child: Center(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ...evMap.map(
                              (e) => Row(
                                children: [
                                  Text(
                                    e!.$2.toString(),
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),

                                  SizedBox(width: 6),
                                  Text(
                                    e.$1.toString() +
                                        (evMap.indexOf(e) != (evMap.length - 1)
                                            ? '  /  '
                                            : ''),
                                    style: TextStyle(
                                      color: CustomThemeData.whiteColor,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'EV Yield',
                style: TextStyle(
                  color: CustomThemeData.darkWhiteColor,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        _buildText(
          'Catch rate',
          widget.species.catchRate.toString(),
          suffix:
              '(${catchRate(widget.species.catchRate)}% - Pokéball - Full HP)',
        ),
        _buildText(
          'Growth rate',
          growthRate.$1,
          suffix: '(${growthRate.$2} Experience)',
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                children: [
                  _buildText(
                    'Base happiness',
                    widget.species.baseHappiness.toString(),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  _buildText(
                    'Base experience',
                    widget.species.baseXp.toString(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBreeding() {
    int step = 256 * (widget.species.step2Hatch + 1);

    return Column(
      spacing: 16,
      children: [
        Column(
          children: [
            GenderRatioBar(
              femalePercent:
                  widget.data.source.femalePercent(widget.species.id) ?? 50,
              textColor: darkerColor,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Gender ratio',
                style: TextStyle(
                  color: CustomThemeData.darkWhiteColor,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        Column(
          children: [
            Row(
              spacing: 8,
              children: widget.species.eggGroup
                  .map(
                    (e) => Expanded(
                      child: Semantics(
                        button: true,
                        child: GestureDetector(
                          key: ValueKey(('egg-group', e)),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => showEggGroupModal(
                            context,
                            data: widget.data,
                            id: e,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  SizedBox(width: 18),
                                  Padding(
                                    padding: const EdgeInsets.all(6.0),
                                    child: Text(
                                      eggGroupLabel(widget.data, e),
                                      style: TextStyle(color: darkerColor),
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                  Icon(
                                    Icons.info_outline,
                                    size: 18,
                                    color: darkerColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Egg groups',
                style: TextStyle(
                  color: CustomThemeData.darkWhiteColor,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        _buildText(
          'Egg cycles',
          (widget.species.step2Hatch + 1).toString(),
          suffix:
              '(${step > 1000 ? '${step ~/ 1000} ${step % 1000}' : step} steps)',
        ),
      ],
    );
  }

  Widget _buildText(String title, String text, {String? suffix}) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: CustomThemeData.greyColor,
                    width: 0.8,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: Center(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          text,
                          style: TextStyle(
                            color: color,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (suffix != null) ...[
                          SizedBox(width: 6),
                          Text(
                            suffix,
                            style: TextStyle(
                              color: CustomThemeData.whiteColor,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            title,
            style: TextStyle(
              color: CustomThemeData.darkWhiteColor,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSection({required String title, required Widget child}) =>
      InfoSection(
        title: title,
        titleColor: darkerColor,
        background: Theme.of(context).scaffoldBackgroundColor,
        child: child,
      );
}
