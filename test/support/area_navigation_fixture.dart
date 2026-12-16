import 'dart:convert' show jsonDecode;
import 'dart:io';

import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';

import 'area_trainer_fixture.dart';
import 'catalog_builder.dart';

JsonMap areaNavigationPayload() {
  final p = areaTrainerPayload();
  final navigation = jsonObject(
    jsonDecode(File('test/fixtures/area_navigation.json').readAsStringSync()),
  );
  p['areaGroups'] = navigation['areaGroups'];
  p['areaOrder'] = navigation['areaOrder'];
  p['areaChapters'] = navigation['areaChapters'];
  p['encounters'] = <JsonMap>[];
  p['raids'] = <JsonMap>[];
  p['codes'] = <String, dynamic>{};
  p['acquisitions'] = <JsonMap>[];
  void gift(String id, String area, int species, {String method = 'gift'}) {
    p['acquisitions'].add({
      'id': id,
      'kind': 'pokemon',
      'method': method,
      'areaIds': [area],
      'speciesId': species,
      'level': 5,
      'availability': [
        {'requirements': <JsonMap>[]},
      ],
      if (method == 'mysteryGift' || method == 'codeReward') 'code': 'Example',
    });
  }

  gift('nav:1f', '1-1', 1);
  gift('nav:b1f:first', '1-2', 1);
  gift('nav:b1f:second', '1-2', 2);
  gift('nav:pc:code', '5-4', 3, method: 'mysteryGift');
  gift('nav:pc:gift', '5-4', 2);
  gift('nav:empty-pc', '6-5', 3, method: 'codeReward');
  for (var floor = 0; floor < 11; floor++) {
    gift('nav:silph:$floor', '1-${47 + floor}', 1);
  }
  for (final id in ['1-98', '1-99', '1-100']) {
    gift('nav:ember:$id', id, 1);
  }
  JsonMap afterBrock = {
    'kind': 'milestone',
    'milestoneId': 'milestone:Brock',
    'completed': true,
  };
  JsonMap afterMisty = {
    'kind': 'milestone',
    'milestoneId': 'milestone:Misty',
    'completed': true,
  };
  void item(
    String id,
    String area,
    int itemId,
    List<JsonMap> availability, {
    String method = 'shop',
  }) {
    p['acquisitions'].add({
      'id': id,
      'kind': 'item',
      'method': method,
      'areaIds': [area],
      'itemId': itemId,
      'availability': availability,
    });
  }

  // Deliberately shuffled insertion order and repeated stock.
  item('nav:shop:late', '1-1', 3, [
    {
      'requirements': [afterMisty],
    },
  ]);
  item('nav:shop:repeat', '1-1', 1, [
    {
      'requirements': [afterBrock],
    },
  ]);
  item('nav:shop:new', '1-1', 2, [
    {
      'requirements': [afterBrock],
    },
  ]);
  item('nav:shop:base', '1-1', 1, [
    {'requirements': <JsonMap>[]},
  ]);
  item('nav:quantity', '1-1', 3, [
    {
      'requirements': [
        {'kind': 'setting', 'setting': 'hardcore', 'enabled': false},
      ],
      'quantity': 2,
    },
    {
      'requirements': [
        {'kind': 'setting', 'setting': 'hardcore', 'enabled': true},
      ],
      'quantity': 5,
    },
  ], method: 'gift');
  item('nav:alternatives', '1-2', 3, [
    {'requirements': <JsonMap>[], 'quantity': 1},
    {'requirements': <JsonMap>[], 'quantity': 4},
  ], method: 'gift');
  item('nav:care-only', '1-3', 1, [
    {'requirements': <JsonMap>[], 'quantity': 50},
  ], method: 'carePackage');
  p['battles'] = [
    {
      'id': 'nav:conditional',
      'areaId': '1-1',
      'trainerId': 8002,
      'availability': [
        {
          'requirements': [
            {
              'kind': 'itemQuantity',
              'itemId': 1,
              'operator': 'ge',
              'quantity': 1,
            },
          ],
        },
      ],
    },
    {
      'id': 'nav:after',
      'areaId': '1-1',
      'trainerId': 8003,
      'availability': [
        {
          'requirements': [afterBrock],
        },
      ],
    },
    {
      'id': 'nav:direct',
      'areaId': '1-1',
      'trainerId': 8001,
      'availability': [
        {'requirements': <JsonMap>[]},
      ],
    },
  ];
  return p;
}

DexData areaNavigationFixture() => catalogOf(areaNavigationPayload());
