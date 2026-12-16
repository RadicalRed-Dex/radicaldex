import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/widgets/text_lines.dart';

void main() {
  testWidgets('the line count follows the text size of the device', (
    tester,
  ) async {
    final counts = <double, int>{};
    for (final scale in [1.0, 2.0]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) {
                counts[scale] = textLineCount(
                  context,
                  'Necrozma Dusk Mane',
                  style: const TextStyle(fontSize: 16),
                  maxWidth: 200,
                );
                return const SizedBox();
              },
            ),
          ),
        ),
      );
    }
    expect(counts[1.0], 2);
    expect(counts[2.0], greaterThan(counts[1.0]!));
  });
}
