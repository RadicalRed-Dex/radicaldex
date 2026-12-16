import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Row of buttons used to choose a team or a mode on the trainer page.
class TrainerChoiceButtons extends StatelessWidget {
  /// Creates the buttons.
  const TrainerChoiceButtons({
    required this.labels,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  /// Label of each button.
  final List<String> labels;

  /// Index of the selected button.
  final int selected;

  /// Called with the index of the tapped button.
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        final largeText = MediaQuery.textScalerOf(context).scale(12) > 18;
        final columns = largeText || labels.length > 4
            ? (labels.length > 1 ? 2 : 1)
            : labels.length;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          runSpacing: gap,
          spacing: gap,
          children: [
            for (final (index, label) in labels.indexed)
              SizedBox(
                width: width,
                child: Semantics(
                  selected: selected == index,
                  button: true,
                  child: Material(
                    color: selected != index
                        ? CustomThemeData.blackColorShade1
                        : CustomThemeData.selectedControlColor,
                    borderRadius: BorderRadius.circular(6),
                    child: InkWell(
                      key: ValueKey(('trainer-choice', label)),
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(6),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 42),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 7,
                            ),
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontFamilyFallback: const ['RadicalDexSymbols'],
                                color: selected == index
                                    ? areaTextColor(context)
                                    : areaMutedTextColor(context),
                                fontWeight: selected == index
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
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
}
