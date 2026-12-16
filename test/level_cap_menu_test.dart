import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/level_cap_menu.dart';

void main() {
  testWidgets('the level cap menu opens under the button and selects an item', (
    tester,
  ) async {
    final selected = ValueNotifier<String?>('Pre-Brock');
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LevelCapMenu(
            hint: 'Level caps',
            items: const ['Pre-Brock', 'Pre-Misty', 'Pre-Lt. Surge'],
            selected: selected,
            menuColor: Colors.teal,
            textColor: Colors.black,
            onChanged: (value) => selected.value = value,
          ),
        ),
      ),
    );

    expect(find.text('Pre-Misty'), findsNothing);
    await tester.tap(find.text('Pre-Brock'));
    await tester.pumpAndSettle();
    final button = tester.getRect(find.byType(InkWell).first);
    final item = tester.getRect(
      find.widgetWithText(MenuItemButton, 'Pre-Misty'),
    );
    expect(item.height, 40);
    expect(item.top, greaterThanOrEqualTo(button.bottom));

    await tester.tap(find.text('Pre-Misty'));
    await tester.pumpAndSettle();
    expect(selected.value, 'Pre-Misty');
    expect(find.byType(MenuItemButton), findsNothing);
    expect(find.text('Pre-Misty'), findsOneWidget);
  });

  testWidgets('the level cap menu shows the hint without a value', (
    tester,
  ) async {
    final selected = ValueNotifier<String?>(null);
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LevelCapMenu(
            hint: 'Level caps',
            items: const ['Pre-Brock'],
            selected: selected,
            menuColor: Colors.teal,
            textColor: Colors.black,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Level caps'), findsOneWidget);
  });
}
