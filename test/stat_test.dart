import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/stat.dart';

void main() {
  test('stat values follow the integer formula of the games', () {
    // Garchomp at level 100: 108 HP, 130 Attack.
    expect(Stat.hp.valueAt(base: 108, level: 100, iv: 31, ev: 252), 420);
    expect(
      Stat.attack.valueAt(
        base: 130,
        level: 100,
        iv: 31,
        ev: 252,
        natureTenths: 11,
      ),
      394,
    );
    expect(Stat.attack.valueAt(base: 130, level: 100, natureTenths: 9), 238);
    // The nature never changes HP.
    expect(
      Stat.hp.valueAt(base: 108, level: 50, iv: 31, natureTenths: 11),
      Stat.hp.valueAt(base: 108, level: 50, iv: 31),
    );
  });

  test('stats are found by their catalog key', () {
    expect(Stat.byKey('specialAttack'), Stat.specialAttack);
    expect(Stat.byKey('unknown'), isNull);
    expect(statNames, [
      'hp',
      'attack',
      'defense',
      'speed',
      'specialAttack',
      'specialDefense',
    ]);
  });
}
