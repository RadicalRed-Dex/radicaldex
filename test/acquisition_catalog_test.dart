import 'package:radicaldex/models/availability.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/game_rules.dart';

import 'support/acquisition_fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('special encounters retain fixed levels, held items and the offered species', () {
    final entry = AreaCatalog.fromData(acquisitionFixture()).entries.first;
    final fixed = entry.pokemon
        .singleWhere((g) => g.label == 'Interact')
        .encounters
        .single;
    expect((fixed.fixedLevel, fixed.heldItem?.id, fixed.rate), (70, 2, null));
    final trade = entry.pokemon
        .singleWhere((g) => g.label == 'Trade')
        .encounters
        .single;
    expect(
      (trade.requestedSpecies?.id, trade.species.id, trade.heldItem?.id),
      (1, 2, 3),
    );
    expect(trade.levelRule, 'sameAsOfferedPokemon');
    expect(trade.fixedLevel, isNull);
  });

  test(
    'same-price Pokemon share one header and do not repeat the balance test',
    () {
      final entry = AreaCatalog.fromData(acquisitionFixture()).entries.first;
      final purchase = entry.pokemon.singleWhere((g) => g.label == 'Purchase');
      expect(purchase.conditions, ['After Brock', 'Price: \$500']);
      expect(purchase.encounters.map((e) => e.species.id), [1, 2]);
    },
  );

  test('item categories retain quantities and shop stock is incremental', () {
    final entry = AreaCatalog.fromData(acquisitionFixture()).entries.first;
    expect(entry.items.take(5).map((g) => g.label), [
      'On ground',
      'Hidden',
      'Gift',
      'Battle Reward',
      'Shop',
    ]);
    expect(entry.items.first.items.single.quantity, 2);
    final stock = entry.items
        .where((g) => g.label == 'Shop')
        .expand((g) => g.items);
    expect(stock.where((e) => e.item.id == 2), hasLength(1));
    expect(stock.singleWhere((e) => e.item.id == 1).price!.text, '3 BP');
  });

  test('raid tables preserve separate odds without inventing duplicate item quantities', () {
    final entry = AreaCatalog.fromData(acquisitionFixture()).entries.first;
    final loot = entry.items.singleWhere((g) => g.label.startsWith('Raid'));
    expect(loot.bosses.map((s) => s.id), [1, 2]);
    final egg = loot.items.singleWhere((e) => e.item.id == 197);
    expect(egg.quantity, 1);
    expect(egg.probabilities, [4, 1]);
  });

  test('HC tutors hide banned moves but retain species exceptions', () {
    final data = acquisitionFixture();
    expect(
      AreaCatalog.fromData(data).entries.first.tutors.map((t) => t.move.id),
      contains(14),
    );
    final hc = AreaCatalog.fromData(
      data,
      mode: GameMode.hardcore,
    ).entries.first;
    expect(hc.tutors.map((t) => t.move.id), isNot(contains(14)));
    expect(hc.tutors.map((t) => t.move.id), contains(92));
    expect(hc.tutors.singleWhere((t) => t.move.id == 34).conditions, [
      'After Brock',
      'Requires \$2,500',
    ]);
    final p = acquisitionPayload();
    p['restrictions']['moveLearning']['restrictedMoveRules'] = [
      {
        'moveIds': [92],
        'allowedSpeciesIds': <int>[],
      },
    ];
    expect(
      GameRules(catalogOf(p), mode: GameMode.hardcore).tutorAvailable(92),
      isFalse,
    );
  });

  test('HC removes restricted wild-held sources and preserves Lucky Egg on Pelipper', () {
    final data = acquisitionFixture();
    List<String> holders(int id, bool hc) => data
        .whereToFindItems(
          id,
          mode: GameMode.of(hardcore: hc),
        )[DexAreasType.onPokemon]!
        .map((e) => e.areaName)
        .toList();
    expect(holders(703, false), containsAll(['Drifloon', 'Drifblim']));
    expect(holders(703, true), isNot(contains('Drifloon')));
    expect(holders(703, true), isNot(contains('Drifblim')));
    expect(holders(197, true), containsAll(['Chansey', 'Blissey', 'Pelipper']));
  });

  test('HC abilities apply species exceptions first, once, without mutating the source', () {
    final data = acquisitionFixture();
    final rules = GameRules(data, mode: GameMode.hardcore);
    expect(rules.abilityId(248, 45), 22);
    expect(rules.abilityId(1, 45), 95);
    expect(rules.abilityId(308, 191), 191);
    expect(rules.abilityId(1, 2), 88);
    final original = data.species[248]!.abilities
        .map((a) => a.abilityId)
        .toList();
    final normal = AbilityCatalog.fromData(data);
    final hc = AbilityCatalog.fromData(data, mode: GameMode.hardcore);
    expect(
      normal.referencesFor(data.species[248]!).map((a) => a.abilityId),
      contains(45),
    );
    expect(
      hc.referencesFor(data.species[248]!).map((a) => a.abilityId),
      contains(22),
    );
    expect(data.species[248]!.abilities.map((a) => a.abilityId), original);
    expect(
      hc.pokemonFor(hc.entry(22, 0)!).normal.map((s) => s.id),
      contains(248),
    );
    expect(
      hc.pokemonFor(hc.entry(45, 0)!).normal.map((s) => s.id),
      isNot(contains(248)),
    );
    expect(AbilityCatalog.fromData(data), same(normal));
  });

  test('prices retain currencies and a zero base value does not mean free', () {
    final display = AcquisitionDisplay(acquisitionFixture());
    expect(display.basePrice(1), isNull);
    expect(display.itemPrices(1).single.text, '3 BP');
    expect(display.itemPrices(2).single.text, '\$800');
    expect(MoneyCost(100000, 'Pokedollar').text, '\$100,000');
    expect(MoneyCost(50, 'BP').text, '50 BP');
  });

  test(
    'Areas prices describe the acquisition, never a free items base value',
    () {
      final p = acquisitionPayload();
      p['acquisitions'].addAll([
        {
          'id': 'free:rare-candy',
          'kind': 'item',
          'method': 'gift',
          'areaIds': ['4-1'],
          'itemId': 68,
          'quantity': 100,
          'availability': [
            {'requirements': <dynamic>[]},
          ],
        },
        {
          'id': 'free:revive',
          'kind': 'item',
          'method': 'ground',
          'areaIds': ['4-1'],
          'itemId': 24,
          'quantity': 1,
          'availability': [
            {'requirements': <dynamic>[]},
          ],
        },
        {
          'id': 'unknown:shop-price',
          'kind': 'item',
          'method': 'shop',
          'areaIds': ['4-1'],
          'itemId': 3,
          'quantity': 1,
          'availability': [
            {'requirements': <dynamic>[]},
          ],
        },
        {
          'id': 'paid:vending',
          'kind': 'item',
          'method': 'gift',
          'areaIds': ['4-1'],
          'itemId': 27,
          'quantity': 1,
          'availability': [
            {
              'requirements': [
                {
                  'kind': 'currencyBalance',
                  'currency': 'Pokedollar',
                  'operator': 'ge',
                  'value': 300,
                },
              ],
              'costs': [
                {'currency': 'Pokedollar', 'amount': 300},
              ],
            },
          ],
        },
      ]);
      final data = catalogOf(p);
      final area = AreaCatalog.fromData(data).entries.first;
      final gifts = area.items.singleWhere((g) => g.label == 'Gift').items;
      final candy = gifts.singleWhere((i) => i.item.id == 68);
      expect(candy.quantity, 100);
      expect(candy.price, isNull);
      expect(
        area.items
            .where((g) => g.label != 'Shop')
            .expand((g) => g.items)
            .every((i) => i.price == null),
        isTrue,
      );
      final stock = area.items
          .where((g) => g.label == 'Shop')
          .expand((g) => g.items);
      expect(stock.singleWhere((i) => i.item.id == 3).price, isNull);
      expect(stock.singleWhere((i) => i.item.id == 27).price!.text, '\$300');
      expect(
        AcquisitionDisplay(data).basePrice(24),
        isNotNull,
        reason: 'The reference base price remains available in the item sheet.',
      );
      expect(AcquisitionDisplay(data).itemPrices(27).single.text, '\$300');
      expect(
        data
            .whereToFindItems(27)[DexAreasType.itemShop]!
            .map((i) => i.areaName),
        contains(data.areas.first.name),
      );
    },
  );

  test(
    'complementary branches do not turn a dialogue item into a prerequisite',
    () {
      final rules = GameRules(acquisitionFixture());
      final variants = [
        for (final op in ['ge', 'lt'])
          {
            'requirements': [
              {'kind': 'trainerDefeated', 'trainerId': 414},
              {
                'kind': 'itemQuantity',
                'itemId': 742,
                'operator': op,
                'quantity': 1,
              },
            ],
            'requirementsIncomplete': true,
          },
      ];
      final combined = rules.alternatives(Availability.fromJson(variants));
      expect(combined, hasLength(1));
      expect(combined.single.requirements, [
        const TrainerDefeatedRequirement(414),
      ]);
      expect(variants.first['requirements'], hasLength(2));
      expect(
        rules.alternatives(
          Availability.fromJson([
            {...variants[0], 'quantity': 1},
            {...variants[1], 'quantity': 4},
          ]),
        ),
        hasLength(2),
      );
    },
  );

  test('repeatable random shard rewards show an item cost once per group', () {
    final p = acquisitionPayload();
    for (final id in [1, 2]) {
      p['acquisitions'].add({
        'id': 'random:$id',
        'kind': 'pokemon',
        'method': 'egg',
        'areaIds': ['4-1'],
        'speciesId': id,
        'speciesSelection': 'random',
        'repeatable': true,
        'availability': [
          {
            'requirements': [
              {
                'kind': 'itemQuantity',
                'itemId': 48,
                'operator': 'ge',
                'quantity': 1,
              },
            ],
            'costs': [
              {'itemId': 48, 'quantity': 1},
            ],
          },
        ],
      });
    }
    final group = AreaCatalog.fromData(catalogOf(p)).entries.first.pokemon
        .singleWhere((g) => g.label == 'Egg');
    expect(group.encounters, hasLength(2));
    expect(group.conditions, [
      'Random Pokémon · Repeatable',
      'Cost: 1 × Red Shard',
    ]);
  });

  test('fossil-choice alternatives remain distinct and player-facing', () {
    final p = acquisitionPayload();
    for (final (id, chosen) in [(1, true), (2, false)]) {
      p['acquisitions'].add({
        'id': 'fossil:$id',
        'kind': 'pokemon',
        'method': 'gift',
        'areaIds': ['4-1'],
        'speciesId': id,
        'level': 25,
        'availability': [
          {
            'requirements': [
              {
                'kind': 'itemQuantity',
                'itemId': 49,
                'operator': 'ge',
                'quantity': 2,
              },
              {'kind': 'fossilChoice', 'fossil': 'dome', 'chosen': chosen},
            ],
          },
        ],
      });
    }
    final groups = AreaCatalog.fromData(catalogOf(p)).entries.first.pokemon
        .where((g) => g.label == 'Gift')
        .toList();
    expect(groups, hasLength(2));
    expect(
      groups.singleWhere((g) => g.encounters.single.species.id == 1).conditions,
      ['Requires 2 × Blue Shard', 'If you chose the Dome Fossil'],
    );
    expect(
      groups.singleWhere((g) => g.encounters.single.species.id == 2).conditions,
      ['Requires 2 × Blue Shard', 'If you did not choose the Dome Fossil'],
    );
  });

  test(
    'roaming data stays canonical without being presented as a local encounter',
    () {
      final p = acquisitionPayload();
      p['acquisitions'].addAll([
        {
          'id': 'old:roamer',
          'kind': 'pokemon',
          'method': 'roaming',
          'areaIds': ['4-1'],
          'speciesId': 1,
          'level': 80,
          'availability': [
            {'requirements': <dynamic>[]},
          ],
        },
        {
          'id': 'global:roamer',
          'kind': 'pokemon',
          'method': 'roaming',
          'areaIds': <dynamic>[],
          'unlockAreaIds': ['4-1'],
          'roamingRegion': 'Kanto',
          'speciesId': 2,
          'level': 80,
          'availability': [
            {'requirements': <dynamic>[]},
          ],
        },
      ]);
      final data = catalogOf(p);
      expect(
        data.source.acquisitions.where((a) => a.method == 'roaming'),
        hasLength(2),
      );
      expect(
        AreaCatalog.fromData(data).entries
            .expand((a) => a.pokemon)
            .where((g) => g.label == 'Roaming'),
        isEmpty,
      );
      p['acquisitions'].last['unlockAreaIds'] = ['missing'];
      expect(() => catalogOf(p), throwsFormatException);
    },
  );
}
