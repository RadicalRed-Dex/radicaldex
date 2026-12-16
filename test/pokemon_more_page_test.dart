import 'dart:io';

import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:radicaldex/services/caught_pokemon.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/screens/pokemon/pokemon_more_page.dart';
import 'package:radicaldex/widgets/egg_group_modal.dart';

import 'support/ability_fixture.dart';

void main() {
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('radicaldex_more_');
    Hive.init(directory.path);
    await Hive.openBox<bool>(CaughtPokemon.boxName);
    await Hive.openBox<bool>(CaughtPokemon.shinyBoxName);
    await Hive.openBox<String>(Settings.boxName);
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('type matchups leave out the typeless ??? slot', (tester) async {
    final data = abilityFixture();
    data.types
      ..[0] = DexTypes(
        id: 0,
        name: 'Normal',
        color: '#A8A878',
        matchup: List.filled(19, 1.0),
      )
      ..[9] = DexTypes(
        id: 9,
        name: '???',
        color: '#68A090',
        matchup: List.filled(19, 1.0),
      );
    data.eggGroups.addAll(List.generate(16, (i) => 'Group $i'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PokemonMorePage(
            data: data,
            species: data.species[1]!,
            colors: const [
              Colors.black,
              Colors.black,
              Colors.grey,
              Colors.white,
              Colors.white,
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NORMAL'), findsOneWidget);
    expect(find.text('???'), findsNothing);
  });

  testWidgets('an egg group opens its sheet with the species in it', (
    tester,
  ) async {
    final data = abilityFixture();
    data.eggGroups.addAll(['Water1', ...List.generate(15, (i) => 'G$i')]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PokemonMorePage(
            data: data,
            species: data.species[1]!,
            colors: const [
              Colors.black,
              Colors.black,
              Colors.grey,
              Colors.white,
              Colors.white,
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pill = find.byKey(const ValueKey(('egg-group', 0)));
    await tester.scrollUntilVisible(pill, 200);
    expect(
      find.descendant(of: pill, matching: find.text('Water 1')),
      findsOneWidget,
    );
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.text('Egg group'), findsOneWidget);
    expect(find.text('POKÉMON IN THIS GROUP'), findsOneWidget);
    expect(find.byType(EggGroupModal), findsOneWidget);
    expect(find.textContaining('Shell'), findsWidgets);
  });

  test('egg group labels and descriptions', () {
    final data = abilityFixture();
    data.eggGroups.addAll(['None', 'Water1', 'Human-Like']);
    expect(eggGroupLabel(data, 1), 'Water 1');
    expect(eggGroupLabel(data, 2), 'Human-Like');
    expect(
      EggGroupModal(data: data, id: undiscoveredEggGroupId).description,
      contains('cannot breed'),
    );
  });
}
