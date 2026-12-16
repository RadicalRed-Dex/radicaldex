import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A menu button that shows the selected string of [items] and opens the list
/// of [items] right under it.
class LevelCapMenu extends StatefulWidget {
  /// Creates the menu of [items], showing the value of [selected].
  const LevelCapMenu({
    required this.hint,
    required this.items,
    required this.selected,
    required this.onChanged,
    required this.menuColor,
    required this.textColor,
    super.key,
  });

  /// Text shown when no value is selected.
  final String hint;

  /// The choices of the menu.
  final List<String> items;

  /// The selected choice.
  final ValueListenable<String?> selected;

  /// Called with the chosen item.
  final ValueChanged<String> onChanged;

  /// Background of the open menu.
  final Color menuColor;

  /// Color of the selected value and of the menu items.
  final Color textColor;

  @override
  State<LevelCapMenu> createState() => _LevelCapMenuState();
}

class _LevelCapMenuState extends State<LevelCapMenu> {
  static const _itemPadding = EdgeInsets.symmetric(horizontal: 14);
  static const _buttonPadding = EdgeInsets.only(left: 15, right: 14);
  final _controller = MenuController();

  @override
  Widget build(BuildContext context) {
    final textStyle = DefaultTextStyle.of(context).style
        .copyWith(fontSize: 14, color: widget.textColor);
    final width = MediaQuery.sizeOf(context).width - 48;
    return MenuAnchor(
      controller: _controller,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(widget.menuColor),
        elevation: const WidgetStatePropertyAll(8),
        // The vertical padding is part of the scrolled list, see menuChildren.
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        minimumSize: WidgetStatePropertyAll(Size(width, 0)),
        maximumSize: WidgetStatePropertyAll(Size(width, 192)),
      ),
      menuChildren: [
        const SizedBox(height: 8),
        for (final item in widget.items)
          MenuItemButton(
            onPressed: () => widget.onChanged(item),
            style: MenuItemButton.styleFrom(
              minimumSize: Size(width, 40),
              maximumSize: Size(width, 40),
              fixedSize: Size(width, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.standard,
              padding: _itemPadding,
              foregroundColor: widget.textColor,
              textStyle: textStyle,
            ),
            child: Text(item, overflow: TextOverflow.ellipsis, maxLines: 1),
          ),
        const SizedBox(height: 8),
      ],
      builder: (context, controller, _) => InkWell(
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: _buttonPadding,
            child: Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder(
                    valueListenable: widget.selected,
                    builder: (context, value, _) => Text(
                      value ?? widget.hint,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style: value == null
                          ? textStyle.copyWith(
                              color: Theme.of(context).hintColor,
                            )
                          : textStyle,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_outlined,
                  size: 12,
                  color: Colors.grey.shade700,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
