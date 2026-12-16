import 'dart:convert' show jsonDecode;
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'catalog_builder.dart';

JsonMap sourcePayload() => withRequiredSections(
  jsonObject(jsonDecode(File('test/fixtures/schema.json').readAsStringSync())),
);
DexData sourceFixture() => catalogOf(sourcePayload());
