import 'dart:convert';
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'catalog_builder.dart';
import 'fixture.dart';

JsonMap formsGiftsPayload() {
  final payload = sourcePayload();
  final patch = jsonObject(
    jsonDecode(File('test/fixtures/forms_gifts.json').readAsStringSync()),
  );
  payload['species'].addAll(patch['species']);
  for (final key in ['pokemon', 'shinyPokemon']) {
    payload['assets'][key].addAll(patch['assets'][key]);
  }
  withRequiredSections(payload);
  // All the fixture's own areas are retained; direct source tests use supported
  // local area IDs while the full raid table references remain canonical.
  final areaIds = {for (final row in jsonObjects(payload['areas'])) row['id']};
  payload['acquisitions'] = jsonObjects(patch['acquisitions'])
      .map(
        (r) => {
          ...r,
          'areaIds': jsonStrings(r['areaIds']).where(areaIds.contains).toList(),
        },
      )
      .toList();
  payload['raids'] = jsonObjects(patch['raids'])
      .where((r) => areaIds.contains(r['areaId']))
      .toList();
  payload['formChanges'] = patch['formChanges'];
  payload['unavailableSpecies'] = patch['unavailableSpecies'];
  return payload;
}

DexData formsGiftsFixture() => catalogOf(formsGiftsPayload());
