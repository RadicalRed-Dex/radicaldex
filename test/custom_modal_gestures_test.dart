import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/custom_modal.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  builder: (_) => CustomModal(
                    title: 'Select type',
                    child: Column(
                      children: [
                        for (var i = 0; i < 40; i++)
                          SizedBox(height: 48, child: Text('Row $i')),
                      ],
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  double sheetTop(WidgetTester tester) =>
      tester.getTopLeft(find.text('Select type')).dy;

  double contentOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(CustomModal),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;

  testWidgets('a fling up opens the sheet and keeps scrolling the content', (
    tester,
  ) async {
    await open(tester);
    final start = sheetTop(tester);
    await tester.fling(find.text('Row 2'), const Offset(0, -300), 3000);
    await tester.pumpAndSettle();
    expect(sheetTop(tester), lessThan(start));
    expect(contentOffset(tester), greaterThan(0));
  });

  testWidgets('one swipe down from the top of the content closes the sheet', (
    tester,
  ) async {
    await open(tester);
    await tester.drag(find.text('Row 2'), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.fling(find.text('Select type'), const Offset(0, 300), 2000);
    await tester.pumpAndSettle();
    expect(find.byType(CustomModal), findsNothing);
  });
}
