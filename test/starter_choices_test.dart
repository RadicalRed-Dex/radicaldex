import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/area_catalog.dart';

import 'support/fixture.dart';
import 'support/catalog_builder.dart';

void main() {
  test('Oak starters are nine regional groups of three sharing one exclusive choice', () {
    final payload = sourcePayload();
    final fixture = jsonDecode(
      File('test/fixtures/starter_choices.json').readAsStringSync(),
    );
    payload['species'].addAll(fixture['species']);
    payload['acquisitions'] = fixture['acquisitions'];
    final data = catalogOf(payload);
    for (final hardcore in [false, true]) {
      final lab = AreaCatalog.fromData(
        data,
        mode: GameMode.of(hardcore: hardcore),
      ).entries.singleWhere((e) => e.area.id == '4-3');
      final gifts = lab.pokemon.where((g) => g.label == 'Gift').toList();
      expect(gifts, hasLength(9));
      expect(
        gifts.expand((g) => g.encounters).map((e) => e.species.id).toSet(),
        hasLength(27),
      );
      for (final group in gifts) {
        expect(group.encounters, hasLength(3));
        expect(group.conditions, contains('Choose one Pokémon'));
        expect(
          group.conditions.where((c) => c.startsWith('Starter region: ')),
          hasLength(1),
        );
      }
    }
    expect(data.source.acquisitions.map((a) => a.choiceGroup).toSet(), {
      'oak-starter',
    });
    expect(
      data.source.acquisitions.every((a) => a.maximumChoices == 1),
      isTrue,
    );
  });
}
