import 'dart:convert';
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'fixture.dart';
import 'catalog_builder.dart';

JsonMap trainerDexPayload() => sourcePayload()
  ..addAll(
    jsonObject(
      jsonDecode(File('test/fixtures/trainer_dex.json').readAsStringSync()),
    ),
  );
DexData trainerDexFixture() => catalogOf(trainerDexPayload());
