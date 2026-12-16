import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/services/move_catalog.dart';

import 'support/move_fixture.dart';
import 'support/npc_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('NPC portraits follow their tutor and are deduplicated', () {
    final payload = movePayload();
    payload['assets']['npcs'] = {'tutor-house:1': testNpcSprite};
    for (final row in (payload['acquisitions'] as List).take(2)) {
      row['npcSpriteId'] = 'tutor-house:1';
    }
    final tutors = MoveCatalog.fromData(catalogOf(payload))
        .learnersFor(1)
        .tutor;
    expect(tutors.first.sprites, hasLength(1));
    expect(tutors.first.sprites.single, isNotEmpty);
    expect(tutors.last.sprites, isEmpty);
  });

  test('name, type and category filters combine and remain alphabetical', () {
    final catalog = MoveCatalog.fromData(moveFixture());
    expect(catalog.search().map((m) => m.id), [1, 2, 3, 165]);
    expect(catalog.search(name: '  fLaMe ', type: 10).map((m) => m.id), [2, 3]);
    expect(catalog.search(name: 'flame', type: 10, categoryId: 1).single.id, 2);
    expect(catalog.search(type: 0, categoryId: 1), isEmpty);
    expect(catalog.search(categoryId: 2).single.id, 3);
  });

  test(
    'Pokemon tables skip empty and unknown move references in every method',
    () {
      final data = moveFixture();
      final pokemon = data.species[1]!;
      pokemon.levelupMoves.add(DexSpeciesMoves(moveId: 999, unlockLevel: 50));
      pokemon.eggMoves.addAll([0, 999, 2]);
      final catalog = MoveCatalog.fromData(data);
      expect(
        catalog.movesFor(pokemon, MoveLearnMethod.tm).map((e) => e.move.id),
        [1],
      );
      expect(catalog.movesFor(pokemon, MoveLearnMethod.tm).single.prefix, '0');
      expect(
        catalog.movesFor(pokemon, MoveLearnMethod.tutor).map((e) => e.move.id),
        [1],
      );
      expect(
        catalog.movesFor(pokemon, MoveLearnMethod.egg).map((e) => e.move.id),
        [2],
      );
      expect(
        catalog.movesFor(pokemon, MoveLearnMethod.level).map((e) => e.move.id),
        [1, 1, 1],
      );
    },
  );

  test(
    'level groups sort by level, deduplicate a level and retain later relearns',
    () {
      final learners = MoveCatalog.fromData(moveFixture()).learnersFor(1);
      expect(learners.level.map((g) => g.level), [5, 15, 20, 30]);
      expect(learners.level.first.pokemon.map((p) => p.id), [2, 1]);
      expect(learners.level[2].pokemon.single.id, 1);
      expect(learners.tm.single.id, 1);
      expect(learners.egg.single.id, 3);
    },
  );

  test('tutor moves resolve to their exact areas', () {
    final catalog = MoveCatalog.fromData(moveFixture());
    final tutors = catalog.learnersFor(1).tutor;
    expect(tutors.map((g) => g.areaName), ['Tutor House', 'Route Tutor']);
    expect(tutors.map((g) => g.capId), [0, 1]);
    expect(tutors.first.pokemon.map((p) => p.id), [1, 3]);
    expect(catalog.learnersFor(2).tutor.single.pokemon.single.id, 2);
  });

  test('unplaced tutor references preserve their compatible Pokemon', () {
    final data = moveFixture();
    data.areas.clear();
    final tutor = MoveCatalog.fromData(data).learnersFor(1).tutor.single;
    expect(tutor.areaName, isNull);
    expect(tutor.pokemon.map((p) => p.id), [1, 3]);
  });

  test(
    'learner results are cached per dataset and unused moves have empty lists',
    () {
      final data = moveFixture();
      final catalog = MoveCatalog.fromData(data);
      expect(MoveCatalog.fromData(data), same(catalog));
      expect(catalog.learnersFor(1), same(catalog.learnersFor(1)));
      expect(catalog.learnersFor(165).level, isEmpty);
      expect(catalog.learnersFor(165).tm, isEmpty);
      expect(catalog.learnersFor(165).egg, isEmpty);
      expect(catalog.learnersFor(165).tutor, isEmpty);
    },
  );

  test(
    'only methods with learners are available, in Level/TM/Egg/Tutor order',
    () {
      final catalog = MoveCatalog.fromData(moveFixture());
      expect(
        catalog.learnersFor(1).availableMethods,
        MoveCatalog.ordinaryMethods,
      );
      expect(catalog.learnersFor(2).availableMethods, [
        MoveLearnMethod.tm,
        MoveLearnMethod.tutor,
      ]);
      expect(catalog.learnersFor(165).availableMethods, isEmpty);
    },
  );
}
