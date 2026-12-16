import 'dart:convert';
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'fixture.dart';
import 'catalog_builder.dart';

JsonMap acquisitionsMovesPayload() {
  final payload = sourcePayload();
  final patch = jsonObject(
    jsonDecode(
      File('test/fixtures/acquisitions_moves.json').readAsStringSync(),
    ),
  );
  payload['species'].addAll(patch.remove('species'));
  payload.addAll(patch);
  return payload;
}

DexData acquisitionsMovesFixture() => catalogOf(acquisitionsMovesPayload());
