import 'dart:convert' show jsonDecode;
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'catalog_builder.dart';
import 'fixture.dart';

/// Actual Bugsy records and dependencies copied from the ROM-derived export.
/// This mandatory regression fixture runs without RADICALDEX_CATALOG_JSON.
JsonMap bugsyPayload({bool rain = true}) {
  final payload = sourcePayload();
  final actual = jsonObject(
    jsonDecode(File('test/fixtures/bugsy.json').readAsStringSync()),
  );
  for (final key in ['species', 'trainers']) {
    (payload[key] as Map).addAll(actual[key] as Map);
  }
  for (final entry in jsonObject(actual['assets']).entries) {
    (payload['assets'][entry.key] as Map).addAll(entry.value as Map);
  }
  (payload['formChanges'] as List).addAll(actual['formChanges'] as List);
  payload['battles'] = actual['battles'];
  if (!rain) {
    payload['battles'] = [
      for (final b in jsonObjects(payload['battles']))
        {
          ...b,
          'availability': [
            for (final v in jsonObjects(b['availability']))
              {
                for (final entry in v.entries)
                  if (entry.key != 'rules') entry.key: entry.value,
              },
          ],
        },
    ];
  }
  return withRequiredSections(payload);
}

DexData bugsyFixture({bool rain = true}) => catalogOf(bugsyPayload(rain: rain));
