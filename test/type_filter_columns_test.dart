import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/widgets/type_filter_columns.dart';

void main() {
  final types = [
    DexTypes(id: 2, name: 'Flying', color: '#8571BE', matchup: const []),
    DexTypes(id: 10, name: 'Fire', color: '#EE8130', matchup: const []),
  ];

  BoxDecoration decoration(WidgetTester tester, String key) =>
      tester
              .widget<AnimatedContainer>(
                find.descendant(
                  of: find.byKey(ValueKey(key)),
                  matching: find.byType(AnimatedContainer),
                ),
              )
              .decoration!
          as BoxDecoration;

  testWidgets('each column selects one type and dims the others', (
    tester,
  ) async {
    final changes = <List<int>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TypeFilterColumns(
              types: types,
              first: -1,
              second: -1,
              onChanged: (first, second) => changes.add([first, second]),
            ),
          ),
        ),
      ),
    );
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    final fire = decoration(tester, 'type-filter-First-10').color;

    await tester.tap(find.byKey(const ValueKey('type-filter-First-2')));
    await tester.pumpAndSettle();
    expect(changes.last, [2, -1]);
    final selected = decoration(tester, 'type-filter-First-2');
    expect(
      selected.border,
      isNot(Border.all(color: Colors.transparent, width: 2)),
    );
    // Another type of the same column turns grey; the other column does not.
    expect(decoration(tester, 'type-filter-First-10').color, isNot(fire));
    expect(decoration(tester, 'type-filter-Second-10').color, fire);

    await tester.tap(find.byKey(const ValueKey('type-filter-Second-10')));
    await tester.pumpAndSettle();
    expect(changes.last, [2, 10]);

    // Tapping the selected type again clears its column.
    await tester.tap(find.byKey(const ValueKey('type-filter-First-2')));
    await tester.pumpAndSettle();
    expect(changes.last, [-1, 10]);
    expect(decoration(tester, 'type-filter-First-10').color, fire);

    await tester.tap(find.byKey(const ValueKey('type-filter-all')));
    await tester.pumpAndSettle();
    expect(changes.last, [-1, -1]);
  });
}
