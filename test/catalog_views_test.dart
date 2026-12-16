import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/move_catalog.dart';

import 'support/fixture.dart';

void main() {
  test('a view is built once per key and variant', () {
    const labels = ViewKey<String>('labels');
    const otherLabels = ViewKey<String>('other labels');
    const counts = ViewKey<int>('counts');
    final views = CatalogViews();
    var builds = 0;
    String build() => 'view ${++builds}';
    expect(views.built(labels, GameMode.normal), isNull);
    expect(views.of(labels, build, GameMode.normal), 'view 1');
    expect(views.of(labels, build, GameMode.normal), 'view 1');
    expect(views.of(labels, build, GameMode.hardcore), 'view 2');
    expect(views.of(otherLabels, build, GameMode.normal), 'view 3');
    expect(views.of(counts, () => 3, GameMode.normal), 3);
    expect(views.built(labels, GameMode.normal), 'view 1');
  });

  test('a replaced catalog gets its own views', () {
    final first = sourceFixture(), second = sourceFixture();
    final moves = MoveCatalog.fromData(first);
    expect(MoveCatalog.fromData(first), same(moves));
    expect(
      MoveCatalog.fromData(first, mode: GameMode.hardcore),
      isNot(same(moves)),
    );
    expect(MoveCatalog.fromData(second), isNot(same(moves)));
  });
}
