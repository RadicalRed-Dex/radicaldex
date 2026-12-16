import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/game_rules.dart';
import 'package:radicaldex/services/move_catalog.dart';

import 'support/acquisitions_moves_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('Game Corner offers two prices, shiny variants and ability choice in both modes', () {
    final data = acquisitionsMovesFixture();
    for (final hc in [false, true]) {
      final groups = AreaCatalog.fromData(
        data,
        mode: GameMode.of(hardcore: hc),
      ).entries.singleWhere((e) => e.area.id == '10-15').pokemon;
      final normal = groups.singleWhere(
        (g) => g.conditions.contains('Price: \$100,000'),
      );
      final shiny = groups.singleWhere(
        (g) => g.conditions.contains('Price: \$200,000'),
      );
      expect(normal.encounters, hasLength(15));
      expect(shiny.encounters, hasLength(15));
      expect(normal.encounters.every((e) => !e.guaranteedShiny), isTrue);
      expect(shiny.encounters.every((e) => e.guaranteedShiny), isTrue);
      expect(
        shiny.encounters.every(
          (e) => e.notes.contains('Choose a Normal or Hidden Ability'),
        ),
        isTrue,
      );
      expect(
        normal.conditions.any((c) => c.startsWith('Requires \$')),
        isFalse,
      );
    }
  });

  test(
    'Route 4 shiny price and major gates do not invent a Lapras battle gate',
    () {
      final data = acquisitionsMovesFixture();
      final entries = AreaCatalog.fromData(data).entries;
      final karp = entries
          .singleWhere((e) => e.area.id == '16-0')
          .pokemon
          .where((g) => g.encounters.any((e) => e.species.id == 129));
      expect(
        karp
            .singleWhere((g) => g.conditions.contains('Price: \$75,000'))
            .encounters
            .single
            .guaranteedShiny,
        isTrue,
      );
      expect(
        karp
            .singleWhere((g) => g.conditions.contains('Price: \$500'))
            .encounters
            .single
            .guaranteedShiny,
        isFalse,
      );
      final display = AcquisitionDisplay(data);
      for (final row in data.source.acquisitions.where(
        (a) => [143, 150, 131].contains(a.speciesId),
      )) {
        final labels = display.conditions(
          row,
          row.availability.alternatives.first,
        );
        if (row.speciesId == 143) {
          expect(labels, contains('Requires Poké Flute'));
        }
        if (row.speciesId == 150) {
          expect(labels, contains('After entering the Hall of Fame'));
        }
        if (row.speciesId == 131) expect(labels, isEmpty);
      }
    },
  );

  test('Don inverse list is exclusive, deduplicated and independent of ordinary HC learning bans', () {
    final p = acquisitionsMovesPayload();
    final gift = (p['acquisitions'] as List).firstWhere(
      (a) => a['speciesId'] == 127 && a['exclusiveMoveIds'] != null,
    );
    p['acquisitions'].add({...gift as Map, 'id': 'same-gift-other-source'});
    final data = catalogOf(p);
    final catalog = MoveCatalog.fromData(data);
    expect(catalog.learnersFor(245).gift.map((s) => s.id), contains(127));
    expect(
      catalog.learnersFor(245).gift.where((s) => s.id == 127),
      hasLength(1),
    );
    expect(
      catalog.learnersFor(559).gift.map((s) => s.id),
      isNot(contains(406)),
      reason: 'Rayquaza learns Dragon Ascent normally',
    );
    expect(catalog.learnersFor(554).gift.map((s) => s.id), contains(406));
    expect(
      catalog.learnersFor(160).gift,
      isEmpty,
      reason: 'Dark Hole is already in the base learnset',
    );
    final hc = MoveCatalog.fromData(data, mode: GameMode.hardcore);
    expect(hc.learnersFor(452).gift.map((s) => s.id), contains(1126));
    expect(
      hc
          .movesFor(data.species[1126]!, MoveLearnMethod.level)
          .where((e) => e.move.id == 452)
          .single
          .prefix,
      'Gift',
    );
  });

  test('HC applies to every ordinary method with species exceptions and isolated caches', () {
    final data = acquisitionsMovesFixture();
    data.tmMoves.addAll({900: 73, 901: 14});
    for (final id in [1, 46]) {
      final species = data.species[id]!;
      species.levelupMoves
        ..clear()
        ..addAll([
          DexSpeciesMoves(moveId: 73, unlockLevel: 5),
          DexSpeciesMoves(moveId: 14, unlockLevel: 10),
        ]);
      species.tmMoves
        ..clear()
        ..addAll([900, 901]);
      species.tutorMoves
        ..clear()
        ..addAll([73, 14]);
      species.eggMoves
        ..clear()
        ..addAll([73, 14]);
    }
    final normal = MoveCatalog.fromData(data),
        hc = MoveCatalog.fromData(data, mode: GameMode.hardcore);
    expect(identical(normal, hc), isFalse);
    expect(MoveCatalog.fromData(data), same(normal));
    expect(MoveCatalog.fromData(data, mode: GameMode.hardcore), same(hc));
    for (final method in MoveCatalog.ordinaryMethods) {
      expect(normal.movesFor(data.species[1]!, method).map((e) => e.move.id), [
        73,
        14,
      ]);
      expect(hc.movesFor(data.species[1]!, method), isEmpty);
      expect(hc.movesFor(data.species[46]!, method).map((e) => e.move.id), [
        73,
      ]);
    }
    final rules = GameRules(data, mode: GameMode.hardcore);
    expect(rules.moveLearningAvailable(1, 73), isFalse);
    expect(rules.moveLearningAvailable(46, 73), isTrue);
    expect(rules.moveLearningAvailable(46, 92), isTrue);
    expect(
      hc.learnersFor(73).level.expand((g) => g.pokemon).map((s) => s.id),
      isNot(contains(1)),
    );
    expect(
      normal.learnersFor(73).level.expand((g) => g.pokemon).map((s) => s.id),
      contains(1),
    );
    expect(hc.learnersFor(14).level, isEmpty);
    expect(hc.learnersFor(14).tm, isEmpty);
    expect(hc.learnersFor(14).egg, isEmpty);
    expect(hc.learnersFor(14).tutor, isEmpty);
  });
}
