import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/evolution_catalog.dart';
import 'package:radicaldex/services/move_catalog.dart';

import 'support/forms_gifts_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('fusion captions match the right partner and retain reverse arrows', () {
    final data = formsGiftsFixture(),
        catalog = EvolutionCatalog(formsGiftsFixture());
    expect(catalog.caption(752), 'DNA Splicers\n(with Zekrom)');
    expect(catalog.caption(753), 'DNA Splicers\n(with Reshiram)');
    expect(catalog.caption(1079), 'Necrozmizer\n(with Solgaleo)');
    expect(catalog.caption(1080), 'Necrozmizer\n(with Lunala)');
    // Only these reversible forms are included in this focused fixture.
    for (final id in [752, 753, 1079, 1080, 718, 719, 1206]) {
      expect(data.species, contains(id));
      expect(catalog.formFor(id), isNotNull);
      expect(catalog.reversible(id), isTrue, reason: data.species[id]?.name);
    }
    expect(catalog.reversible(911), isTrue);
    // Every Mega Evolution reverts after the battle, as the catalog says.
    final ordinaryMega = data.species.values.firstWhere(
      (s) => s.name.startsWith('Charizard-Mega'),
    );
    expect(catalog.reversible(ordinaryMega.id), isTrue);
    expect(catalog.reversible(1081), isTrue); // Ultra Necrozma
  });

  test('only the disallowed Shedinja evolution disappears in Hardcore', () {
    final data = formsGiftsFixture();
    final shedinja = data.species[301]!.evolutions.singleWhere(
      (e) => e.pokemonId == 303,
    );
    final ninjask = data.species[301]!.evolutions.singleWhere(
      (e) => e.pokemonId != 303,
    );
    expect(EvolutionCatalog(data).visible(shedinja), isTrue);
    expect(
      EvolutionCatalog(data, mode: GameMode.hardcore).visible(shedinja),
      isFalse,
    );
    expect(
      EvolutionCatalog(data, mode: GameMode.hardcore).visible(ninjask),
      isTrue,
    );
  });

  test('new battle forms stay attached to their permanent family', () {
    final data = formsGiftsFixture();
    for (final pair in [
      (766, 839),
      (701, 746),
      (864, 865),
      (789, 833),
      (1180, 1204),
      (1181, 1205),
      (1357, 1358),
    ]) {
      expect(
        data.species[pair.$1]!.evolutions.any((e) => e.pokemonId == pair.$2),
        isTrue,
      );
      expect(data.species[pair.$2]!.ancestor, data.species[pair.$1]!.ancestor);
    }
  });

  test(
    'gift moves lead the Level list once without replacing ordinary levels',
    () {
      final p = formsGiftsPayload();
      final gift = (p['acquisitions'] as List).firstWhere(
        (r) => r['speciesId'] == 127,
      );
      p['acquisitions'].add(<String, dynamic>{
        ...gift as JsonMap,
        'id': 'duplicate-source',
      });
      final data = catalogOf(p), moves = MoveCatalog.fromData(catalogOf(p));
      final rows = moves.movesFor(data.species[127]!, MoveLearnMethod.level);
      expect(rows.first.prefix, 'Gift');
      expect(rows.first.move.name, 'Extreme Speed');
      expect(rows.where((r) => r.prefix == 'Gift'), hasLength(1));
      expect(rows.any((r) => r.prefix != 'Gift'), isTrue);
    },
  );

  test('guaranteed shiny and gift notes belong only to the corresponding acquisition', () {
    final data = formsGiftsFixture();
    final red = AreaCatalog.fromData(data).entries
        .expand((e) => e.pokemon)
        .expand((g) => g.encounters)
        .where((e) => e.species.id == 1088 && e.guaranteedShiny)
        .toList();
    expect(red, hasLength(1));
    expect(red.single.notes, ['Gift move: Aura Wheel']);
    final ordinary = AreaEncounter(data.species[1088]!);
    expect(ordinary.guaranteedShiny, isFalse);
    final hooh = data.source.acquisitions.singleWhere(
      (r) => r.speciesId == 250,
    );
    expect(AcquisitionDisplay(data).pokemonNotes(hooh), [
      'Ability: Phoenix Down',
    ]);
    expect(
      AreaCatalog.fromData(data).entries
          .expand((e) => e.pokemon)
          .expand((g) => g.encounters)
          .where((e) => e.species.id == 250),
      isEmpty,
    );
  });

  test(
    'a code-held item is an item source, independently of wild held items',
    () {
      final data = formsGiftsFixture();
      final sources = data.whereToFindItems(746)[DexAreasType.itemStandard]!;
      expect(sources.any((s) => s.areaName == 'Code · Eternatus'), isTrue);
    },
  );
}
