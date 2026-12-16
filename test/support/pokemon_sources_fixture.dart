import 'dart:convert';
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'fixture.dart';
import 'catalog_builder.dart';

JsonMap pokemonSourcesPayload() {
  final p = sourcePayload();
  final patch = jsonObject(
    jsonDecode(File('test/fixtures/pokemon_sources.json').readAsStringSync()),
  );
  p['species'].addAll(patch.remove('species'));
  p.addAll(patch);
  return p;
}

DexData pokemonSourcesFixture() => catalogOf(pokemonSourcesPayload());
