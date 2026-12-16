import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/dex_data.dart';

import 'area_fixture.dart';
import 'catalog_builder.dart';

/// The area fixture plus five areas whose content unlocks at different level
/// caps (areas 6 to 10). Stage-gated content carries the milestone of its
/// stage, so the page shows it under an `After <previous stage>` heading.
JsonMap areaProgressionPayload() {
  final payload = areaPayload();
  addStage(payload, 'Third Cap', 40, 40, id: 2);
  addStage(payload, 'Fourth Cap', 50, 50, id: 3);
  addStage(payload, 'Sixth Cap', 60, 60, id: 6);
  (payload['items'] as Map)['4'] = itemRow(
    4,
    'Care-only item',
    description: 'Care package.',
  );
  (payload['trainers'] as Map)['3'] = trainerRow(3, 'Trainer Third');

  void acquisition(String areaId, int stage, JsonMap row) =>
      addRecord(payload, 'acquisitions', {
        'areaIds': [areaId],
        ...row,
        'availability': availableFrom(payload, stage),
      });
  void item(String areaId, int stage, int id, {String method = 'ground'}) =>
      acquisition(areaId, stage, {
        'kind': 'item',
        'method': method,
        'itemId': id,
        'quantity': 1,
      });
  void tutor(String areaId, int stage, int moveId) => acquisition(
    areaId,
    stage,
    {'kind': 'move', 'method': 'tutor', 'moveId': moveId},
  );
  void pokemon(String areaId, int stage, int id, {String method = 'gift'}) =>
      acquisition(areaId, stage, {
        'kind': 'pokemon',
        'method': method,
        'speciesId': id,
        'level': 5,
      });
  void battle(String areaId, int stage, int trainerId) =>
      addRecord(payload, 'battles', {
        'areaId': areaId,
        'trainerId': trainerId,
        'availability': [
          {
            ...availableFrom(payload, stage).single,
            'opponentTrainerIds': [trainerId],
            'format': 'single',
          },
        ],
      });
  void wild(String areaId, String method, int species, int min, int max) =>
      addRecord(payload, 'encounters', {
        'areaId': areaId,
        'method': method,
        if (method == 'grass') 'timeOfDay': 'day',
        'slots': [
          {
            'speciesId': species,
            'minLevel': min,
            'maxLevel': max,
            'probabilityPercent': 100,
          },
        ],
      });
  void raid(String areaId, int stage, int species) =>
      addRecord(payload, 'raids', {
        'areaId': areaId,
        'stars': 1,
        'pokemon': [
          {'speciesId': species, 'loot': <dynamic>[]},
        ],
        'minimumStageId': stage,
      });

  addArea(payload, 'progression', 'Progression Area');
  wild('progression', 'grass', 1, 2, 4);
  wild('progression', 'grass', 2, 5, 6);
  wild('progression', 'grass', 3, 7, 8);
  pokemon('progression', 1, 1);
  pokemon('progression', 2, 2);
  raid('progression', 1, 1);
  raid('progression', 2, 2);
  for (final (stage, id) in [(0, 1), (1, 2), (2, 3)]) {
    item('progression', stage, id);
  }
  item('progression', 0, 4, method: 'carePackage');
  for (final (stage, move) in [(0, 2), (1, 1), (2, 3)]) {
    tutor('progression', stage, move);
  }
  for (final (stage, trainer) in [(0, 1), (1, 2), (2, 3)]) {
    battle('progression', stage, trainer);
  }

  addArea(payload, 'care-only', 'Care-only Area');
  item('care-only', 0, 4, method: 'carePackage');

  addArea(payload, 'single-phase', 'Single-phase Area');
  pokemon('single-phase', 1, 2);
  pokemon('single-phase', 1, 3);
  item('single-phase', 1, 2);
  tutor('single-phase', 1, 1);
  battle('single-phase', 1, 2);
  // Hidden care packages must not introduce a second phase.
  item('single-phase', 0, 4, method: 'carePackage');

  addArea(payload, 'different-phases', 'Different phases across sections');
  item('different-phases', 0, 1);
  tutor('different-phases', 1, 1);

  addArea(payload, 'positive-baseline', 'Positive baseline Area');
  pokemon('positive-baseline', 6, 3, method: 'static');
  item('positive-baseline', 3, 1);
  item('positive-baseline', 6, 2);
  battle('positive-baseline', 3, 1);
  battle('positive-baseline', 6, 2);
  tutor('positive-baseline', 3, 2);
  tutor('positive-baseline', 6, 3);
  return payload;
}

DexData areaProgressionFixture() => catalogOf(areaProgressionPayload());
