import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Opens the bottom sheet of [move]: stats, description and the species that
/// learn it.
Future<void> showMoveModal(
  BuildContext context, {
  required DexData data,
  required DexMoves move,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    routeSettings: const RouteSettings(name: 'moveSheet'),
    builder: (_) => MoveModal(data: data, move: move),
  );
}

/// Bottom sheet of a move: stats, description and learners by method.
class MoveModal extends StatefulWidget {
  /// Creates the sheet of [move].
  const MoveModal({required this.data, required this.move, super.key});

  /// The catalog.
  final DexData data;

  /// The move shown.
  final DexMoves move;

  @override
  State<MoveModal> createState() => _MoveModalState();
}

class _LearnerRow {
  const _LearnerRow({
    required this.key,
    this.pokemon,
    this.level,
    this.tutor,
    this.divider = false,
  });
  final Object key;
  final DexSpecies? pokemon;
  final int? level;
  final MoveTutorGroup? tutor;
  final bool divider;
}

class _MoveModalState extends State<MoveModal> {
  MoveLearners get learners {
    return MoveCatalog.fromData(
      widget.data,
      mode: Settings.gameMode,
    ).learnersFor(widget.move.id);
  }

  List<MoveLearnMethod> get methods => learners.availableMethods;
  late MoveLearnMethod selected = methods.isEmpty
      ? MoveLearnMethod.level
      : methods.first;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Settings.listenable(Settings.levelKeys),
    builder: (context, settings, _) {
      if (!methods.contains(selected)) {
        selected = methods.isEmpty ? MoveLearnMethod.level : methods.first;
      }
      // The stored value is a cap ID, not a list index.
      final cap = widget.data.capOrFirst(Settings.levelCap);
      final maxLevel = cap == null
          ? null
          : Settings.gameMode.isHardcore
          ? cap.hardcoreCap
          : cap.normalCap;
      return _buildModal(maxLevel);
    },
  );

  List<_LearnerRow> _rows(int? levelCap) {
    final rows = <_LearnerRow>[];
    switch (selected) {
      case MoveLearnMethod.level:
        var separator = false;
        for (final group in learners.level) {
          if (!separator && levelCap != null && group.level > levelCap) {
            rows.add(const _LearnerRow(key: 'cap-divider', divider: true));
            separator = true;
          }
          rows.add(
            _LearnerRow(key: ('level', group.level), level: group.level),
          );
          rows.addAll(
            group.pokemon.map(
              (s) => _LearnerRow(
                key: ('level-pokemon', group.level, s.id),
                pokemon: s,
              ),
            ),
          );
        }
        break;
      case MoveLearnMethod.tm:
        rows.addAll(
          learners.tm.map((s) => _LearnerRow(key: ('tm', s.id), pokemon: s)),
        );
        break;
      case MoveLearnMethod.egg:
        rows.addAll(
          learners.egg.map((s) => _LearnerRow(key: ('egg', s.id), pokemon: s)),
        );
        break;
      case MoveLearnMethod.gift:
        rows.addAll(
          learners.gift.map(
            (s) => _LearnerRow(key: ('gift', s.id), pokemon: s),
          ),
        );
        break;
      case MoveLearnMethod.tutor:
        for (final (index, group) in learners.tutor.indexed) {
          rows.add(_LearnerRow(key: ('tutor', index), tutor: group));
          rows.addAll(
            group.pokemon.map(
              (s) =>
                  _LearnerRow(key: ('tutor-pokemon', index, s.id), pokemon: s),
            ),
          );
        }
        break;
    }
    return rows;
  }

  Widget _buildModal(int? levelCap) {
    final rows = _rows(levelCap);
    return CustomModal.slivers(
      title: widget.move.name,
      subtitle: 'Move',
      contentKey: (widget.move.id, selected),
      contentAnchorIndex: methods.isEmpty ? null : 2,
      slivers: [
        SliverToBoxAdapter(child: _buildIntroduction()),
        SliverToBoxAdapter(
          child: ColoredBox(
            color: CustomThemeData.blackColorShade2,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 24,
                  ),
                  child: Text(
                    'WHO LEARNS IT',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(height: 1, color: CustomThemeData.greyColor),
                ),
              ],
            ),
          ),
        ),
        if (methods.isNotEmpty)
          PinnedHeaderSliver(child: _buildMethodButtons()),
        if (methods.isEmpty)
          SliverToBoxAdapter(
            child: ColoredBox(
              color: CustomThemeData.blackColorShade2,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 16,
                ),
                child: Text(
                  'No information provided.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: CustomThemeData.darkWhiteColor,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          )
        else
          SliverList(
            key: ValueKey((widget.move.id, selected)),
            delegate: SliverChildBuilderDelegate(
              (context, index) => ColoredBox(
                key: ValueKey(rows[index].key),
                color: CustomThemeData.blackColorShade2,
                child: _buildLearnerRow(rows[index], levelCap),
              ),
              childCount: rows.length,
            ),
          ),
        SliverToBoxAdapter(
          child: ColoredBox(
            color: CustomThemeData.blackColorShade2,
            child: const SizedBox(height: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildIntroduction() => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      children: [
        MoveBadges(
          data: widget.data,
          move: widget.move,
          showInfo: false,
          showTypeLabel: false,
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final label in ['Type', 'Category'])
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: CustomThemeData.darkWhiteColor,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _stat('Power', widget.move.power),
            _stat('Accuracy', widget.move.accuracy),
            _stat('PP', widget.move.pp),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _stat(
              'Priority',
              widget.move.priority,
              text: widget.move.priority > 0
                  ? '+${widget.move.priority}'
                  : '${widget.move.priority}',
            ),
            _stat(
              'Effect',
              widget.move.secondaryEffectChance,
              text: '${widget.move.secondaryEffectChance}%',
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: CustomThemeData.blackColorShade2,
            borderRadius: BorderRadius.circular(6),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            children: [
              Text(
                'IN-GAME TEXT',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: CustomThemeData.whiteColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                widget.move.description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: CustomThemeData.darkWhiteColor,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _stat(String label, int value, {String? text}) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          Text(
            text ?? moveValue(value),
            textAlign: TextAlign.center,
            style: TextStyle(color: CustomThemeData.whiteColor, fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: CustomThemeData.darkWhiteColor,
              fontSize: 12,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildMethodButtons() => ColoredBox(
    key: const ValueKey('move-method-buttons'),
    color: CustomThemeData.blackColorShade2,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        spacing: 8,
        children: [
          for (final method in methods)
            Expanded(
              child: Semantics(
                button: true,
                selected: selected == method,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => selected = method),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: selected == method
                          ? CustomThemeData.selectedControlColor
                          : CustomThemeData.blackColorShade1,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      method.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: CustomThemeData.whiteColor),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _buildLearnerRow(_LearnerRow row, int? levelCap) {
    if (row.divider) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 12),
        child: Container(height: 1, color: CustomThemeData.progressionColor),
      );
    }
    if (row.level != null) {
      final above = levelCap != null && row.level! > levelCap;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          row.level != 0 ? 'Lv. ${row.level}' : 'On evolution',
          key: ValueKey(('move-level', row.level)),
          style: TextStyle(
            color: above
                ? CustomThemeData.progressionTextColor
                : CustomThemeData.whiteColor,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
      );
    }
    if (row.tutor case final tutor?) {
      final areaIndex = tutor.areaIndex;
      final router = GoRouter.maybeOf(context);
      final linked = areaIndex != null && router != null;
      return InkWell(
        onTap: linked
            ? () =>
                  router.push(areaPath(areaIndex, section: AreaSection.tutors))
            : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Move Tutor',
                      style: TextStyle(
                        color: CustomThemeData.whiteColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tutor.areaName ?? 'Unknown location',
                            style: TextStyle(
                              color: CustomThemeData.darkWhiteColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (tutor.sprites.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          // Keep room for the zone name on narrow screens.
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 80),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              alignment: WrapAlignment.end,
                              children: [
                                for (final image in tutor.sprites)
                                  PixelSnap(
                                    child: Image.memory(
                                      image,
                                      width: 32,
                                      height: 40,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.none,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (linked)
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: CustomThemeData.darkWhiteColor,
                ),
            ],
          ),
        ),
      );
    }
    return DefaultTextStyle.merge(
      style: TextStyle(color: Colors.black.withValues(alpha: 0.5)),
      child: PokemonTile(
        species: row.pokemon!,
        sprites: widget.data.sprites,
        types: widget.data.types,
      ),
    );
  }
}
