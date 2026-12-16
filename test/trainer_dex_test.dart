import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/trainer_dex.dart';

import 'support/trainer_dex_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test(
    'owner order keeps rival alternatives together and Oak in post-game',
    () {
      final c = TrainerDexCatalog.fromData(trainerDexFixture());
      expect(c.entries.take(4).map((e) => e.battle.trainers.first.id), [
        326,
        327,
        328,
        7,
      ]);
      expect(
        c.entries.singleWhere((e) => e.battle.trainers.first.id == 200).stageId,
        17,
      );
      final stages = c.entries.map((e) => e.stageId).toList();
      expect(stages, orderedEquals([...stages]..sort()));
      expect(
        c.chapters.keys.toSet(),
        Set<int>.from(List.generate(18, (i) => i)),
      );
    },
  );

  test('optional tiers filter independently and search includes hidden trainers only on request', () {
    final c = TrainerDexCatalog.fromData(trainerDexFixture());
    final initial = c.search(null), all = c.search(null, showAll: true);
    expect(initial.every((e) => !e.hiddenByDefault), isTrue);
    expect(initial.any((e) => e.badge == 'Puzzle'), isTrue);
    expect(
      initial.any(
        (e) => e.classification == 'optionalPlus' && e.badge == 'Optional',
      ),
      isTrue,
    );
    expect(all.length, greaterThan(initial.length));
    expect(c.search('Janice'), isEmpty);
    expect(c.search('Janice', showAll: true).length, greaterThanOrEqualTo(3));
    expect(c.search('Route 22').every((e) => e.areaName == 'Route 22'), isTrue);
  });

  test(
    'returns to the same zone and rematches retain their specified positions',
    () {
      final c = TrainerDexCatalog.fromData(trainerDexFixture());
      final early = c.entries.indexWhere(
        (e) => e.battle.trainers.first.id == 329,
      );
      final late = c.entries.indexWhere(
        (e) => e.battle.trainers.first.id == 435,
      );
      final brock = c.entries.indexWhere(
        (e) => e.battle.trainers.first.id == 414,
      );
      final rematch = c.entries.indexWhere(
        (e) => e.battle.trainers.first.id == 56,
      );
      expect(early, lessThan(brock));
      expect(late, greaterThan(rematch));
      expect(c.entries[early].stageId, 0);
      expect(c.entries[late].stageId, 15);
      expect(rematch, greaterThan(brock));
    },
  );

  test(
    'back-to-backs and partners are represented once with complete sequences',
    () {
      final c = TrainerDexCatalog.fromData(trainerDexFixture());
      final chain = c.entries.singleWhere(
        (e) => e.battle.trainers.first.id == 527,
      );
      expect(chain.battle.sequence.expand((b) => b.trainers).map((t) => t.id), [
        527,
        528,
        529,
        742,
      ]);
      expect(
        c.entries.any((e) => [39, 55].contains(e.battle.trainers.first.id)),
        isFalse,
      );
      expect(
        c.entries.any(
          (e) =>
              e.battle.sequence.any((b) => b.trainers.any((t) => t.isPartner)),
        ),
        isTrue,
      );
    },
  );

  test('Forest Heart removes only false presences and retains their real Forest fights', () {
    final data = trainerDexFixture();
    final c = AreaTrainerCatalog(data);
    final heart = data.areas.singleWhere((a) => a.id == '1-127');
    final forest = data.areas.singleWhere((a) => a.id == '1-0');
    for (final hc in [false, true]) {
      Set<int> ids(DexAreas area) => c
          .groupsForArea(area, mode: GameMode.of(hardcore: hc))
          .expand((g) => g.battles)
          .expand((b) => b.trainers)
          .map((t) => t.id)
          .toSet();
      expect(ids(heart).intersection({531, 532, 104}), isEmpty);
      expect(ids(forest), containsAll([531, 532, 104]));
    }
  });

  test('HC uses its own team projection and stable navigation IDs', () {
    final data = trainerDexFixture();
    final normal = TrainerDexCatalog.fromData(data),
        hc = TrainerDexCatalog.fromData(data, mode: GameMode.hardcore);
    expect(identical(normal, hc), isFalse);
    final a = normal.entries.singleWhere(
      (e) => e.battle.trainers.first.id == 414,
    );
    final b = hc.entries.singleWhere((e) => e.battle.trainers.first.id == 414);
    expect(
      a.battle.trainers.first.teamSignature,
      isNot(b.battle.trainers.first.teamSignature),
    );
    expect(a.id, b.id);
  });

  test('invalid trainer ordering metadata fails before building screens', () {
    final p = trainerDexPayload();
    p['trainerDex']['entries'][0]['trainerId'] = 999999;
    expect(() => catalogOf(p), throwsFormatException);
    final q = trainerDexPayload();
    q['trainerDex']['entries'][1]['stageId'] = 17;
    expect(() => catalogOf(q), throwsFormatException);
  });
}
