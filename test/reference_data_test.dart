import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/screens/categories/naturedex.dart';
import 'package:radicaldex/services/catalog_store.dart';

import 'support/fixture.dart';

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_reference_');
    Hive.init(directory.path);
    CatalogStore().useMemoryCatalog(sourceFixture());
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('nature modifiers come from data.json', () {
    final data = CatalogStore().getDexData();
    expect(data.natureStatLabels(13), ['Speed', 'Sp. Atk']);
    expect(data.natureStatLabels(0), ['-', '-']);
  });

  testWidgets('searching a nature keeps its modifiers attached to its ID', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: NatureDexPage(search: 'Jolly')),
      ),
    );
    expect(find.text('Jolly'), findsOneWidget);
    expect(find.text('Speed'), findsOneWidget);
    expect(find.text('Sp. Atk'), findsOneWidget);
    expect(find.text('Attack'), findsNothing);
  });
}
