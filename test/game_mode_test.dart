import 'package:flutter_test/flutter_test.dart';
import 'package:radicaldex/models/game_mode.dart';

void main() {
  test('Hardcore includes the Minimal Grinding rules', () {
    expect(GameMode.of(hardcore: true), GameMode.hardcore);
    expect(
      GameMode.of(hardcore: true, minimalGrinding: true),
      GameMode.hardcore,
    );
    expect(GameMode.hardcore.isMinimalGrinding, isTrue);
    expect(
      GameMode.of(hardcore: false, minimalGrinding: true),
      GameMode.minimalGrinding,
    );
    expect(GameMode.minimalGrinding.isHardcore, isFalse);
    expect(GameMode.of(hardcore: false), GameMode.normal);
    expect(GameMode.normal.isMinimalGrinding, isFalse);
  });
}
