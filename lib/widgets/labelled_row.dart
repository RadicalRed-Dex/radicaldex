import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/theme.dart';

/// A row of the Pokémon and item pages: a colored [label] on the left, then
/// [content], then an optional [suffix], such as an encounter rate. With
/// [onTap], the row is a button and shows an info icon when it has no
/// suffix.
class LabelledRow extends StatelessWidget {
  /// Creates a row in the species [accent] color, with its label text in
  /// [onAccent].
  const LabelledRow({
    required this.label,
    required this.content,
    required this.accent,
    required this.onAccent,
    this.onTap,
    this.suffix,
    this.minHeight = 44,
    this.trailingColor,
    super.key,
  });

  /// Creates a row whose content is the plain [text].
  LabelledRow.text({
    required String label,
    required String text,
    required Color accent,
    required Color onAccent,
    VoidCallback? onTap,
    String? suffix,
    double minHeight = 44,
    Color? trailingColor,
    Key? key,
  }) : this(
         label: label,
         content: Text(
           text,
           style: TextStyle(color: CustomThemeData.whiteColor),
         ),
         accent: accent,
         onAccent: onAccent,
         onTap: onTap,
         suffix: suffix,
         minHeight: minHeight,
         trailingColor: trailingColor,
         key: key,
       );

  /// The text of the colored label.
  final String label;

  /// What the row shows next to the label.
  final Widget content;

  /// The species color: label background and border.
  final Color accent;

  /// The color of the label text.
  final Color onAccent;

  /// Called when the row is tapped, or `null` when it does nothing.
  final VoidCallback? onTap;

  /// Text shown at the end of the row, in place of the info icon.
  final String? suffix;

  /// The minimum height of the row. It grows with its content, at any text
  /// size.
  final double minHeight;

  /// The color of the suffix and info icon. Defaults to [accent].
  final Color? trailingColor;

  @override
  Widget build(BuildContext context) {
    final suffix = this.suffix;
    final trailing = trailingColor ?? accent;
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          decoration: BoxDecoration(
            border: Border.all(color: accent),
            borderRadius: BorderRadius.circular(8),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 96,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(6),
                    ),
                  ),
                  child: Text(label, style: TextStyle(color: onAccent)),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: content,
                  ),
                ),
                if (suffix != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(suffix, style: TextStyle(color: trailing)),
                    ),
                  )
                else if (onTap != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Icon(Icons.info_outline, color: trailing, size: 20),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
