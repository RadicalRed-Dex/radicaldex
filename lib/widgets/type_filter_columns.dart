import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Two columns of types, First and Second, to filter Pokémon by one or two
/// types.
///
/// Each column holds at most one selected type, -1 for none. Tapping the
/// selected type again clears it. Once a column has a selection, its other
/// types look disabled but stay tappable to change it. [onChanged] gets both
/// columns after each tap.
class TypeFilterColumns extends StatefulWidget {
  /// Creates the two columns with [first] and [second] selected.
  const TypeFilterColumns({
    required this.types,
    required this.first,
    required this.second,
    required this.onChanged,
    super.key,
  });

  /// Selectable types, in display order.
  final List<DexTypes> types;

  /// Type ID selected in the First column, or -1.
  final int first;

  /// Type ID selected in the Second column, or -1.
  final int second;

  /// Called with both selections after each change.
  final void Function(int first, int second) onChanged;

  @override
  State<TypeFilterColumns> createState() => _TypeFilterColumnsState();
}

class _TypeFilterColumnsState extends State<TypeFilterColumns> {
  late int first = widget.first;
  late int second = widget.second;

  void _set({int? first, int? second}) {
    setState(() {
      this.first = first ?? this.first;
      this.second = second ?? this.second;
    });
    widget.onChanged(this.first, this.second);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _TypeChip(
        key: const ValueKey('type-filter-all'),
        name: 'All Types',
        color: const Color(0xFF595959),
        state: first == -1 && second == -1
            ? _ChipState.selected
            : _ChipState.normal,
        onTap: () => _set(first: -1, second: -1),
      ),
      const SizedBox(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _column(
              'First',
              first,
              (id) => _set(first: id == first ? -1 : id),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _column(
              'Second',
              second,
              (id) => _set(second: id == second ? -1 : id),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _column(String title, int selected, void Function(int) onTap) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: CustomThemeData.whiteColor.withValues(alpha: 0.7),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          for (final type in widget.types)
            _TypeChip(
              key: ValueKey('type-filter-$title-${type.id}'),
              name: type.name,
              color: type.colors,
              state: selected == -1
                  ? _ChipState.normal
                  : selected == type.id
                  ? _ChipState.selected
                  : _ChipState.dimmed,
              onTap: () => onTap(type.id),
            ),
        ],
      );
}

enum _ChipState { normal, selected, dimmed }

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    required this.name,
    required this.color,
    required this.state,
    required this.onTap,
    super.key,
  });

  final String name;
  final Color color;
  final _ChipState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dimmed = state == _ChipState.dimmed;
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            // A dimmed type turns grey and loses contrast.
            color: dimmed
                ? Color.lerp(color, const Color(0xFF3A3A3A), 0.75)
                : color,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: state == _ChipState.selected
                  ? CustomThemeData.whiteColor.withValues(alpha: 0.85)
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: Text(
            name.toUpperCase(),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: CustomThemeData.whiteColor.withValues(
                alpha: dimmed ? 0.45 : 1,
              ),
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
