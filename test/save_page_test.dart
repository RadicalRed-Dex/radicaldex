import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/save_pokemon.dart';
import 'package:radicaldex/screens/save_page.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/settings.dart';

import 'support/catalog_builder.dart';
import 'support/npc_fixture.dart';
import 'support/save_builder.dart';

Map<String, dynamic> _payload() {
  final payload = emptyPayload();
  addSpecies(payload, speciesRow(6, 'Charizard', dexId: 6));
  addSpecies(payload, speciesRow(25, 'Pikachu', dexId: 25));
  payload['moves'] = {
    '53': moveRow(53, 'Flamethrower'),
    '85': moveRow(85, 'Thunderbolt'),
  };
  payload['items'] = {
    '13': itemRow(13, 'Potion'),
    '44': itemRow(44, 'Leftovers'),
  };
  const statNames = [
    'attack',
    'defense',
    'speed',
    'specialAttack',
    'specialDefense',
  ];
  payload['natures'] = {
    for (final (id, name) in ['Hardy', 'Lonely', 'Brave'].indexed)
      '$id': {
        'id': id,
        'name': name,
        'modifiers': {for (final stat in statNames) stat: 1.0},
      },
  };
  return payload;
}

DexData _catalog() => catalogOf(_payload());

RadicalRedSave _save() {
  final builder = SaveBuilder()..player('RED', trainerId: 1, secretId: 2);
  builder
    ..party([
      SaveBuilder.pokemon(
        speciesId: 6,
        party: true,
        nickname: 'Fire',
        personality: 2,
        otId: 0x12345678,
        heldItemId: 44,
        moveIds: [53, 0, 0, 0],
        level: 50,
      ),
    ])
    ..boxPokemon(
      0,
      3,
      SaveBuilder.pokemon(
        speciesId: 25,
        nickname: 'Sparky',
        otId: 0x12345678,
        experience: 125000,
        moveIds: [85, 0, 0, 0],
      ),
    )
    ..boxName(0, 'Start')
    ..bagItem(BagPocket.items, 0, 13, 8);
  return RadicalRedSave.parse(builder.build());
}

void main() {
  late Directory directory;
  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_savepage_');
    Hive.init(directory.path);
    await Hive.openBox<String>(Settings.boxName);
  });
  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('shows the party, a box and the bag with catalog names', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SavePage(save: _save(), data: _catalog()),
      ),
    );
    expect(find.text('RED'), findsOneWidget);
    expect(find.text('Fire'), findsOneWidget);
    expect(find.text('Charizard'), findsOneWidget);
    expect(find.text('Lv. 50'), findsWidgets);
    expect(find.text('Nature · Brave'), findsOneWidget);
    expect(find.text('Leftovers'), findsOneWidget);
    expect(find.text('Flamethrower'), findsOneWidget);
    expect(find.text('10 PP'), findsOneWidget);

    await tester.tap(find.text('Boxes'));
    await tester.pumpAndSettle();
    expect(find.text('Start (1/30)'), findsOneWidget);
    await tester.tap(find.byTooltip('Pikachu'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('Sparky')),
      findsOneWidget,
    );
    // Pikachu grows at the medium slow rate in the fixture.
    expect(
      find.descendant(of: sheet, matching: find.text('Lv. 50')),
      findsWidgets,
    );
    expect(
      find.descendant(of: sheet, matching: find.text('Thunderbolt')),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bag'));
    await tester.pumpAndSettle();
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('Potion'), findsOneWidget);
    expect(find.textContaining('8'), findsWidgets);
    expect(find.text('Key Items'), findsOneWidget);
  });

  testWidgets('lists every party card in the list layout', (tester) async {
    await tester.runAsync(
      () => Settings.setTrainerPageLayout(TrainerPageLayout.list),
    );
    addTearDown(
      () => tester.runAsync(
        () => Settings.setTrainerPageLayout(TrainerPageLayout.compact),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SavePage(save: _save(), data: _catalog()),
      ),
    );
    expect(find.byType(TrainerTeamLineup), findsNothing);
    expect(find.byType(TrainerPokemonCard), findsOneWidget);
  });

  testWidgets('shows money, badges, simulator and Hall of Fame', (
    tester,
  ) async {
    final payload = emptyPayload();
    addSpecies(payload, speciesRow(6, 'Charizard', dexId: 6));
    addSpecies(payload, speciesRow(25, 'Pikachu', dexId: 25));
    (payload['trainers'] as Map)['414'] = trainerRow(414, 'Leader Brock');
    final builder = SaveBuilder()
      ..player('RED', trainerId: 1, secretId: 2)
      ..money(1391024)
      ..variable(0x513F, 125)
      ..pokedex(6)
      ..pokedex(25, caught: true)
      ..setFlag(SaveFlags.firstTrainer + 414)
      ..setFlag(SaveFlags.firstTrainer + 500);
    builder.hallOfFame.add([(6, 85, 'Fire')]);
    await tester.pumpWidget(
      MaterialApp(
        home: SavePage(
          save: RadicalRedSave.parse(builder.build()),
          data: catalogOf(payload),
        ),
      ),
    );

    await tester.tap(find.text('Progress'));
    await tester.pumpAndSettle();
    expect(find.text('₽1,391,024'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('save-bp'))).data,
      '125',
    );
    expect(find.text('Pokédex'), findsNothing);
    expect(find.textContaining('Defeated trainers'), findsNothing);

    await tester.tap(find.widgetWithText(Tab, 'Hall of Fame'));
    await tester.pumpAndSettle();
    expect(find.text('Entry 1'), findsOneWidget);
    expect(find.text('Fire'), findsOneWidget);
    expect(find.text('Charizard'), findsOneWidget);
    expect(find.text('Lv. 85'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
  });

  testWidgets('the Settings page decodes the party sprites in advance', (
    tester,
  ) async {
    final payload = jsonDecode(jsonEncode(_payload())) as Map<String, dynamic>;
    (payload['assets']['pokemon'] as Map)['6'] = testNpcSprite;
    (payload['assets']['pokemonColors'] as Map)['6'] = 0xff808080;
    (payload['assets']['shinyPokemonColors'] as Map)['6'] = 0xff808080;
    (payload['assets']['shinyPokemon'] as Map)['6'] = testNpcSprite;
    final data = catalogOf(payload);
    final bytes = data.sprites['6']!.image;
    expect(imageCache.containsKey(MemoryImage(bytes)), isFalse);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            precacheSaveImages(context, data, _save());
            return const SizedBox();
          },
        ),
      ),
    );
    expect(imageCache.containsKey(MemoryImage(bytes)), isTrue);
  });
}
