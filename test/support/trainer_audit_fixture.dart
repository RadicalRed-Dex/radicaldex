import 'dart:convert' show jsonDecode;
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'catalog_builder.dart';

/// Actual ROM records, including all dependencies needed by Area previews.
JsonMap trainerAuditPayload() => withRequiredSections(
  jsonObject(
    jsonDecode(File('test/fixtures/trainer_audit.json').readAsStringSync()),
  ),
);
DexData trainerAuditFixture() => catalogOf(trainerAuditPayload());
