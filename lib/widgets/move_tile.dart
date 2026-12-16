import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_moves.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/widgets/move_modal.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Formats a move stat: `-` for 0, the number otherwise.
String moveValue(int value) => value == 0 ? '-' : '$value';

/// Returns the damage category name of [move], such as "Physical".
String moveCategoryName(DexData data, DexMoves move) {
  final id = MoveCatalog.category(move);
  // Names from `damageCategories` of data.json.
  return id >= 0 && id < data.splits.length ? data.splits[id] : '?';
}

/// Colors of the Physical, Special and Status categories.
const moveCategoryColors = [
  Color(0xffBC311E),
  Color(0xff3F6781),
  Color(0xff888B9A),
];

/// Returns the color of the damage category of [move].
Color moveCategoryColor(DexMoves move) =>
    moveCategoryColors[MoveCatalog.category(move)];

/// One row of a move table: prefix, name, power, accuracy and PP.
class MoveTableRow extends StatelessWidget {
  /// Creates a move table row.
  const MoveTableRow({
    required this.name,
    required this.power,
    required this.accuracy,
    required this.pp,
    this.prefix,
    this.nameStyle,
    this.valueStyle,
    super.key,
  });

  /// Move name.
  final String name;

  /// Power text.
  final String power;

  /// Accuracy text.
  final String accuracy;

  /// PP text.
  final String pp;

  /// Text of the first column, such as the level or the TM name.
  final String? prefix;

  /// Style of the name.
  final TextStyle? nameStyle;

  /// Style of the values.
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    Widget cell(String value, int flex, TextStyle? style, {bool fit = false}) =>
        Expanded(
          flex: flex,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: fit
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      textAlign: TextAlign.center,
                      style: style,
                    ),
                  )
                : Text(value, textAlign: TextAlign.center, style: style),
          ),
        );
    return Row(
      children: [
        if (prefix != null)
          cell(prefix != '0' ? prefix! : 'Evo.', 16, valueStyle, fit: true),
        cell(name, prefix == null ? 52 : 36, nameStyle),
        cell(power, 16, valueStyle, fit: true),
        cell(accuracy, 16, valueStyle, fit: true),
        cell(pp, 16, valueStyle, fit: true),
      ],
    );
  }
}

/// Header row of a move table.
class MoveTableHeader extends StatelessWidget {
  /// Creates a move table header.
  const MoveTableHeader({this.prefix, this.color, this.textColor, super.key});

  /// Title of the first column, if any.
  final String? prefix;

  /// Background color of the header.
  final Color? color;

  /// Text color of the header.
  final Color? textColor;

  @override
  Widget build(BuildContext context) => Container(
    color: color ?? CustomThemeData.blackColorShade2,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    child: MoveTableRow(
      prefix: prefix,
      name: 'Move',
      power: 'Power',
      accuracy: 'Acc.',
      pp: 'PP',
      nameStyle: TextStyle(
        color: textColor ?? CustomThemeData.whiteColor,
        fontSize: 14,
      ),
      valueStyle: TextStyle(
        color: textColor ?? CustomThemeData.whiteColor,
        fontSize: 14,
      ),
    ),
  );
}

/// Type and category badges of a move.
class MoveBadges extends StatelessWidget {
  /// Creates the badges of [move].
  const MoveBadges({
    required this.data,
    required this.move,
    this.showInfo = true,
    this.showTypeLabel = true,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// The move shown.
  final DexMoves move;

  /// Whether to show the info icon after the badges.
  final bool showInfo;

  /// Whether to show the type name in its badge.
  final bool showTypeLabel;

  @override
  Widget build(BuildContext context) {
    final type = data.types[move.type];
    final typeColor =
        type?.colors ?? data.types[0]?.colors ?? CustomThemeData.greyColor;
    final label = type?.name.toUpperCase() ?? '-';
    final style = TextStyle(color: CustomThemeData.whiteColor, fontSize: 14);
    Widget badge(String label, Color color) => Container(
      alignment: Alignment.center,
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Text(label, textAlign: TextAlign.center, style: style),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Expanded(
            flex: showTypeLabel ? 3 : 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showTypeLabel)
                    SizedBox(
                      width: 50,
                      child: badge(
                        'Type',
                        HSLColor.fromColor(typeColor)
                            .withLightness(0.4)
                            .toColor(),
                      ),
                    ),
                  Expanded(child: badge(label, typeColor)),
                ],
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: badge(
                moveCategoryName(data, move).toUpperCase(),
                moveCategoryColor(move),
              ),
            ),
          ),
          if (showInfo)
            Icon(
              Icons.info_outline,
              size: 18,
              color: CustomThemeData.darkWhiteColor,
            ),
        ],
      ),
    );
  }
}

/// Tile of a move. Tapping it opens the move sheet.
class MoveTile extends StatelessWidget {
  /// Creates the tile of [move].
  const MoveTile({
    required this.data,
    required this.move,
    this.prefix,
    this.card = true,
    this.nameColor,
    this.tintColor,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// The move shown.
  final DexMoves move;

  /// Text shown before the name, such as the level.
  final String? prefix;

  /// Whether the tile is drawn as a card.
  final bool card;

  /// Color of the name, if any.
  final Color? nameColor;

  /// Color of the card tint, if any.
  final Color? tintColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: card
        ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
        : EdgeInsets.zero,
    child: Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showMoveModal(context, data: data, move: move),
        child: Container(
          decoration: BoxDecoration(
            color: !card
                ? null
                : tintColor == null
                ? CustomThemeData.blackColorShade1
                : Color.alphaBlend(
                    tintColor!.withValues(alpha: 0.09),
                    CustomThemeData.blackColorShade1,
                  ),
            border: !card || tintColor == null
                ? null
                : Border.all(
                    color: tintColor!.withValues(alpha: 0.3),
                    width: 0.6,
                  ),
            borderRadius: card ? BorderRadius.circular(8) : null,
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            children: [
              MoveTableRow(
                prefix: prefix,
                name: move.name,
                power: moveValue(move.power),
                accuracy: moveValue(move.accuracy),
                pp: moveValue(move.pp),
                nameStyle: TextStyle(
                  color: CustomThemeData.whiteColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
                valueStyle: TextStyle(
                  color: CustomThemeData.whiteColor,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 10),
              MoveBadges(data: data, move: move),
            ],
          ),
        ),
      ),
    ),
  );
}
