import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/save_progress.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Card of a trainer battle: trainers, sprites, team preview and battle
/// effects.
class AreaTrainerTile extends StatelessWidget {
  /// Creates the card of [battle].
  const AreaTrainerTile({
    required this.data,
    required this.battle,
    this.locked = false,
    this.areaName,
    this.conditions,
    this.dashed = false,
    this.onTap,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// The battle shown.
  final AreaTrainerBattle battle;

  /// Whether the battle unlocks at a later level cap, shown with a muted card.
  final bool locked;

  /// Dex list options; Area retains its existing effects and group headings.
  final String? areaName;

  /// Conditions shown on the card, in the Trainer Dex.
  final List<String>? conditions;

  /// Whether the card has a dashed border, for optional battles.
  final bool dashed;

  /// Called when the card is tapped.
  final VoidCallback? onTap;

  Widget _image(Uint8List bytes, double size, Widget fallback) => bytes.isEmpty
      ? SizedBox(
          width: size,
          height: size,
          child: Center(child: fallback),
        )
      : PixelSnap(
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.none,
            frameBuilder: AnimatedImage.fadeOnDecode,
            errorBuilder: (_, _, _) => SizedBox(
              width: size,
              height: size,
              child: Center(child: fallback),
            ),
          ),
        );

  Widget _pokemon(
    BuildContext context,
    AreaTrainerPokemon member,
    double width,
    bool shortLabel,
  ) {
    final species = data.species[member.displaySpeciesId];
    final sprite = data.sprites['${member.displaySpeciesId}'];
    final bytes = sprite == null
        ? Uint8List(0)
        : member.shiny && sprite.shiny.isNotEmpty
        ? sprite.shiny
        : sprite.image;
    return Semantics(
      label: '${species?.name ?? 'Pokémon'}, ${member.levelDescription}',
      child: Tooltip(
        message: '${species?.name ?? 'Pokémon'} · ${member.levelDescription}',
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _image(
                bytes,
                32,
                Icon(
                  Icons.catching_pokemon,
                  size: 22,
                  color: areaMutedTextColor(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                shortLabel ? member.levelLabel : levelText(member.levelLabel),
                style: TextStyle(
                  fontSize: 10,
                  height: 1.2,
                  color: areaMutedTextColor(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _trainer(BuildContext context, AreaTrainerPreview trainer, int round) {
    final inDex = areaName != null;
    final portrait = ExcludeSemantics(
      child: _image(
        trainer.sprite,
        inDex ? 40 : 56,
        Icon(
          Icons.person_outline,
          size: inDex ? 28 : 38,
          color: areaMutedTextColor(context),
        ),
      ),
    );
    return Padding(
      key: ValueKey((
        'area-trainer-preview',
        trainer.id,
        trainer.isPartner,
        round,
      )),
      padding: EdgeInsets.symmetric(horizontal: areaName == null ? 12 : 10),
      child: Row(
        crossAxisAlignment: inDex
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          if (inDex)
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: CustomThemeData.blackColorShade3,
                borderRadius: BorderRadius.circular(7),
              ),
              child: portrait,
            )
          else
            portrait,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  spacing: 4,
                  children: [
                    Expanded(
                      child: Text(
                        trainer.name,
                        style: TextStyle(
                          fontFamilyFallback: const ['RadicalDexSymbols'],
                          color: areaTextColor(context),
                          fontSize: inDex ? 16 : 18,
                          fontWeight: inDex ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (!trainer.isPartner &&
                        SaveProgress.isTrainerDefeated(trainer.id))
                      Tooltip(
                        message: 'Defeated in your save',
                        child: Icon(
                          Icons.check_circle,
                          key: ValueKey(('trainer-defeated', trainer.id)),
                          size: 17,
                          color: Colors.green.shade400,
                        ),
                      ),
                    if (inDex && onTap != null)
                      Icon(
                        Icons.chevron_right,
                        size: 17,
                        color: areaMutedTextColor(context),
                      ),
                  ],
                ),
                if (areaName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      areaName!,
                      style: TextStyle(
                        color: areaMutedTextColor(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                SizedBox(height: inDex ? 8 : 6),
                if (trainer.pokemon.isEmpty)
                  Text(
                    'Team not specified.',
                    style: TextStyle(
                      fontSize: 12,
                      color: areaMutedTextColor(context),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final scale =
                          MediaQuery.textScalerOf(context).scale(10) / 10;
                      final columns = constraints.maxWidth / 6 < 31 * scale
                          ? 3
                          : 6;
                      final cellWidth = constraints.maxWidth / columns;
                      final shortLabel = cellWidth < 43 * scale;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var start = 0; start < 6; start += columns) ...[
                            if (start > 0) const SizedBox(height: 6),
                            Row(
                              children: [
                                for (
                                  var slot = start;
                                  slot < start + columns;
                                  slot++
                                )
                                  Expanded(
                                    child: SizedBox(
                                      key: ValueKey((
                                        'area-trainer-slot',
                                        trainer.id,
                                        slot,
                                      )),
                                      child: slot < trainer.pokemon.length
                                          ? _pokemon(
                                              context,
                                              trainer.pokemon[slot],
                                              cellWidth,
                                              shortLabel,
                                            )
                                          : SizedBox(height: 34 + 12 * scale),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _separator(BuildContext context, String label) {
    final inTrainerList = areaName != null;
    final accent =
        Theme.of(context).scaffoldBackgroundColor.computeLuminance() < .5
        ? const Color(0xffd5b27c)
        : const Color(0xff79582d);
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: inTrainerList ? accent : areaMutedTextColor(context),
              fontSize: inTrainerList ? 12 : 11,
              fontWeight: inTrainerList ? FontWeight.w700 : null,
            ),
          ),
          const SizedBox(height: 5),
          Divider(
            height: 1,
            color: inTrainerList
                ? accent.withValues(alpha: .6)
                : areaTextColor(context).withValues(alpha: .2),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inDex = areaName != null;
    final base = inDex
        ? CustomThemeData.blackColorShade1
        : areaCardColor(context);
    final sequence = battle.sequence;
    final effects = <String>[
      if (conditions == null)
        for (var i = 0; i < sequence.length; i++)
          for (final label in [
            if (sequence[i].isSingleTrainerDouble) 'Double Battle',
            ...areaBattleEffectLabels(
              data,
              sequence[i].rules,
              trainers: sequence[i].trainers,
            ),
            if (sequence[i].activity?['kind'] == 'metronomeGambling')
              'Metronome only · Bet ${(sequence[i].activity!['stakes'] as List).cast<int>().map(areaTrainerMoney).join(' / ')}',
            for (final trainer in sequence[i].trainers)
              ...areaTrainerStatusLabels(data, trainer),
          ])
            '${sequence.length > 1 ? 'Battle ${i + 1}: ' : ''}$label',
    ];
    final content = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: locked
            ? Color.alphaBlend(
                CustomThemeData.progressionColor.withValues(alpha: 0.09),
                base,
              )
            : base,
        border: locked && !dashed
            ? Border.all(
                color: CustomThemeData.progressionColor.withValues(alpha: 0.3),
                width: 0.6,
              )
            : inDex && !dashed
            ? Border.all(color: CustomThemeData.tileBorderColor)
            : null,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var round = 0; round < sequence.length; round++) ...[
            if (round > 0) _separator(context, 'Back to Back'),
            if (sequence[round].trainers.length == 1 &&
                sequence[round].formatLabel != null &&
                !sequence[round].isSingleTrainerDouble)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Text(
                  sequence[round].formatLabel!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: areaMutedTextColor(context),
                  ),
                ),
              ),
            for (var i = 0; i < sequence[round].trainers.length; i++) ...[
              if (i > 0)
                _separator(
                  context,
                  sequence[round].trainers[i].isPartner
                      ? 'Partner'
                      : sequence[round].formatLabel ?? 'Opponent',
                ),
              _trainer(context, sequence[round].trainers[i], round),
            ],
          ],
          if (conditions != null && conditions!.isNotEmpty)
            Padding(
              key: const ValueKey('trainer-dex-conditions'),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Text(
                conditions!.join('\n'),
                style: TextStyle(
                  fontFamilyFallback: const ['RadicalDexSymbols'],
                  fontSize: 13,
                  color: areaMutedTextColor(context),
                ),
              ),
            ),
          if (conditions == null && effects.isNotEmpty)
            Padding(
              key: const ValueKey('area-battle-effects'),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Text(
                'Battle effects: ${effects.join(' · ')}',
                style: TextStyle(
                  fontFamilyFallback: const ['RadicalDexSymbols'],
                  fontSize: 13,
                  color: areaMutedTextColor(context),
                ),
              ),
            ),
        ],
      ),
    );
    return PixelSnap(
      child: Padding(
        padding: EdgeInsets.only(
          right: areaName == null ? 8 : 0,
          left: 8,
          top: areaName == null ? 6 : 4,
          bottom: areaName == null ? 6 : 4,
        ),
        child: Semantics(
          button: onTap != null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: CustomPaint(
              foregroundPainter: dashed
                  ? _DashedTrainerBorder(areaMutedTextColor(context))
                  : null,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedTrainerBorder extends CustomPainter {
  const _DashedTrainerBorder(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          const Radius.circular(8),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double start = 0; start < metric.length; start += 9) {
        canvas.drawPath(
          metric.extractPath(
            start,
            (start + 5).clamp(0, metric.length).toDouble(),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DashedTrainerBorder oldDelegate) =>
      oldDelegate.color != color;
}
