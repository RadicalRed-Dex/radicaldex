import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'support/ability_fixture.dart';
import 'support/fixture.dart';
import 'support/catalog_builder.dart';

JsonMap catalogPayload() {
  final payload = sourcePayload();
  final prototype = jsonObject(payload['species']['1']);
  void addSpecies(
    int id,
    String name,
    int number, {
    int? ancestor,
    List<String> aliases = const [],
    bool hidden = false,
  }) {
    payload['species']['$id'] = {
      ...prototype,
      'id': id,
      'name': name,
      'dexId': number,
      'ancestorSpeciesId': ancestor ?? id,
      'aliases': aliases,
      'hiddenFromDex': hidden,
      'evolutions': <JsonMap>[],
      'pokedex': {
        'category': number > 0
            ? '${aliases.isEmpty ? name : aliases.first} category'
            : 'Unknown',
      },
    };
  }

  addSpecies(128, 'Tauros', 128);
  addSpecies(1125, 'Chewtle', 833);
  addSpecies(1126, 'Drednaw', 834, ancestor: 1125);
  addSpecies(1129, 'Rolycoly', 837);
  addSpecies(1131, 'Coalossal', 839, ancestor: 1129);
  addSpecies(1160, 'Milcery', 868);
  addSpecies(1161, 'Alcremie', 869, ancestor: 1160);
  addSpecies(412, 'Bad Egg', 0, hidden: true);
  addSpecies(1234, 'Tauros-Paldea-Combat', 128, aliases: ['Tauros']);
  addSpecies(1235, 'Tauros-Paldea-Aqua', 128, aliases: ['Tauros']);
  addSpecies(1240, 'Tauros-Paldea-Blaze', 128, aliases: ['Tauros']);
  addSpecies(1249, 'Drednaw-Mega', 834, ancestor: 1125, aliases: ['Drednaw']);
  addSpecies(
    1250,
    'Coalossal-Mega',
    839,
    ancestor: 1129,
    aliases: ['Coalossal'],
  );
  addSpecies(1259, 'Alcremie-Mega', 869, ancestor: 1160, aliases: ['Alcremie']);
  (payload['formChanges'] as List).addAll([
    {
      'speciesId': 1126,
      'formSpeciesIds': [1249],
      'method': 'battleTransformation',
      'itemId': 737,
      'heldItemForm': true,
    },
    {
      'speciesId': 1131,
      'formSpeciesIds': [1250],
      'method': 'battleTransformation',
      'itemId': 735,
      'heldItemForm': true,
    },
    {
      'speciesId': 1161,
      'formSpeciesIds': [1259],
      'method': 'battleTransformation',
      'itemId': 745,
      'heldItemForm': true,
    },
  ]);
  return payload;
}

void main() {
  test(
    'form numbers use base species, preserving internal IDs and source data',
    () {
      final payload = catalogPayload();
      final data = catalogOf(payload);
      for (final entry in const {
        1234: 128,
        1235: 128,
        1240: 128,
        1249: 834,
        1250: 839,
        1259: 869,
      }.entries) {
        expect(data.species[entry.key]!.id, entry.key);
        expect(data.species[entry.key]!.dexID, entry.value);
        expect(data.speciesPokedexIds[entry.key], entry.value);
        expect(
          data.catalogSpecies.map((species) => species.id),
          contains(entry.key),
        );
      }
      expect(data.species[1249]!.ancestor, 1125);
      expect(data.species[1249]!.dexID, isNot(data.species[1125]!.dexID));
      expect(data.speciesNames[834], 'Drednaw category');
      expect(data.source.json, packedPayload(payload));
    },
  );

  test('Bad Egg is hidden without removing the underlying record', () {
    final data = catalogOf(catalogPayload());
    expect(data.species.containsKey(412), isTrue);
    expect(data.species[412]!.dexID, 0);
    expect(
      data.catalogSpecies.map((species) => species.id),
      isNot(contains(412)),
    );
    expect(data.source.json['species'].containsKey('412'), isTrue);
  });

  test(
    'unused item markers and explicit catalog flags preserve item definitions',
    () {
      final payload = catalogPayload();
      payload['items']['375']['hiddenFromCatalog'] = true;
      payload['items']['197']['hiddenFromCatalog'] = true;
      final data = catalogOf(payload);
      expect(data.items.containsKey(375), isTrue);
      expect(data.items.containsKey(197), isTrue);
      expect(data.catalogItems.map((item) => item.id), isNot(contains(375)));
      expect(data.catalogItems.map((item) => item.id), isNot(contains(197)));
      expect(data.catalogItems.map((item) => item.id), contains(737));
      for (final name in ['-DONT USE--', '-DONT USE-', "DON'T USE"]) {
        expect(CatalogSource.isPlaceholderItemName(name), isTrue);
      }
      for (final name in ['TM01', 'Drednawite', 'Free Space22']) {
        expect(CatalogSource.isPlaceholderItemName(name), isFalse);
      }
    },
  );

  test('catalog filtering keeps legitimate zero-number forms', () {
    final data = abilityFixture(
      species: [
        abilitySpecies(412, 0, 'Bad Egg', const []),
        abilitySpecies(1235, 0, 'Tauros-Paldea-Aqua', const []),
      ],
    );
    data.items[375] = DexItems(
      id: 375,
      name: '-DONT USE--',
      description: '',
      sprite: Uint8List(0),
    );
    expect(data.catalogSpecies.map((species) => species.id), [1235]);
    expect(data.catalogItems, isEmpty);
    expect(data.species.containsKey(412), isTrue);
    expect(data.items.containsKey(375), isTrue);
  });
}
