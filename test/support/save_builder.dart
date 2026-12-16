import 'dart:typed_data';

import 'package:radicaldex/models/save_pokemon.dart';
import 'package:radicaldex/services/save_file.dart';

/// Builds a Radical Red 4.1 flash image for tests.
///
/// Save block 2 is the main part of logical sector 0, save block 1 those of
/// sectors 1 to 4, and the extended save the tails of sectors 0, 4 and 13
/// followed by the physical sectors 30 and 31.
class SaveBuilder {
  /// Save block 2.
  final sb2 = Uint8List(0xF24);

  /// Save block 1.
  final sb1 = Uint8List(0x3D68);

  /// Extended save.
  final ext = Uint8List(0x2EA4);

  /// PC sectors.
  final pc = Uint8List(0x83D0);

  static void _text(Uint8List b, int offset, int length, String text) {
    b.fillRange(offset, offset + length, 0xFF);
    for (var i = 0; i < text.length; i++) {
      final c = text.codeUnitAt(i);
      b[offset + i] = c >= 0x61 ? 0xD5 + c - 0x61 : 0xBB + c - 0x41;
    }
  }

  static void _u16(Uint8List b, int p, int v) =>
      ByteData.sublistView(b).setUint16(p, v, Endian.little);

  static void _u32(Uint8List b, int p, int v) =>
      ByteData.sublistView(b).setUint32(p, v, Endian.little);

  /// A party (100 bytes) or box (58 bytes) record. Names use A-Z and a-z.
  static Uint8List pokemon({
    required int speciesId,
    bool party = false,
    String nickname = 'MON',
    int personality = 0,
    int otId = 0,
    int heldItemId = 0,
    int experience = 0,
    List<int> moveIds = const [0, 0, 0, 0],
    List<int> ivs = const [0, 0, 0, 0, 0, 0],
    List<int> evs = const [0, 0, 0, 0, 0, 0],
    bool hiddenAbility = false,
    bool egg = false,
    int level = 0,
  }) {
    final b = Uint8List(party ? 100 : 58);
    _u32(b, 0, personality);
    _u32(b, 4, otId);
    _text(b, 8, 10, nickname);
    _text(b, 0x14, 7, 'OT');
    _u16(b, party ? 0x20 : 0x1C, speciesId);
    _u16(b, party ? 0x22 : 0x1E, heldItemId);
    _u32(b, party ? 0x24 : 0x20, experience);
    if (party) {
      for (var i = 0; i < 4; i++) {
        _u16(b, 0x2C + 2 * i, moveIds[i]);
        b[0x34 + i] = 10 + i;
      }
      b[0x54] = level;
    } else {
      var packed = 0;
      for (var i = 3; i >= 0; i--) {
        packed = packed << 10 | moveIds[i];
      }
      for (var i = 0; i < 5; i++) {
        b[0x27 + i] = packed >> (8 * i) & 0xFF;
      }
    }
    b.setAll(party ? 0x38 : 0x2C, evs);
    var word = 0;
    for (var i = 5; i >= 0; i--) {
      word = word << 5 | ivs[i];
    }
    word |= (egg ? 1 : 0) << 30 | (hiddenAbility ? 1 : 0) << 31;
    _u32(b, party ? 0x48 : 0x36, word);
    return b;
  }

  /// Sets the party to [records] (party records).
  void party(List<Uint8List> records) {
    sb1[0x34] = records.length;
    for (final (i, r) in records.indexed) {
      sb1.setAll(0x38 + 100 * i, r);
    }
  }

  /// Puts a box [record] in [box] (from 0) at [slot] (from 0).
  void boxPokemon(int box, int slot, Uint8List record) {
    final (buffer, start, first) = box < 19
        ? (pc, 4, 0)
        : box < 22
        ? (ext, 0x19D0, 19)
        : box < 24
        ? (sb1, 0x1F08, 22)
        : (sb2, 0xB0, 24);
    buffer.setAll(start + 58 * (30 * (box - first) + slot), record);
  }

  /// Names box [index] (from 0).
  void boxName(int index, String name) => _text(
    pc,
    index < 14 ? 0x8344 + 9 * index : 0x82E1 + 9 * (24 - index),
    9,
    name,
  );

  /// Puts [quantity] of [itemId] in [pocket] at [index].
  void bagItem(BagPocket pocket, int index, int itemId, int quantity) {
    const starts = [0x9AC, 0x10B4, 0x11E0, 0x12A8, 0x14A8];
    final p = starts[pocket.index] + 4 * index;
    _u16(ext, p, itemId);
    _u16(ext, p + 2, quantity);
  }

  static const _sizes = [
    0xF24, 0xFF0, 0xFF0, 0xFF0, 0xD98, //
    0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0x450,
  ];

  /// Writes the player's [name] (A-Z only), [trainerId] and [secretId].
  void player(String name, {required int trainerId, required int secretId}) {
    sb2.fillRange(0, 8, 0xFF);
    for (var i = 0; i < name.length; i++) {
      sb2[i] = 0xBB + name.codeUnitAt(i) - 0x41;
    }
    sb2[0xA] = trainerId & 0xFF;
    sb2[0xB] = trainerId >> 8;
    sb2[0xC] = secretId & 0xFF;
    sb2[0xD] = secretId >> 8;
  }

  /// Sets event [flag].
  void setFlag(int flag) {
    if (flag < 0x900) {
      sb1[0xEE0 + (flag >> 3)] |= 1 << (flag & 7);
    } else {
      final j = flag - 0x900;
      ext[j >> 3] |= 1 << (j & 7);
    }
  }

  /// Sets the money to [amount], encrypted with [key] as the game does.
  void money(int amount, {int key = 0}) {
    _u32(sb1, 0x290, amount ^ key);
    _u32(sb2, 0xF20, key);
  }

  /// Sets the RR variable [id] (0x5000 to 0x51FF) to [value].
  void variable(int id, int value) =>
      _u16(ext, 0x200 + 2 * (id - 0x5000), value);

  /// Marks National Pokédex number [number] seen, and caught if [caught].
  void pokedex(int number, {bool caught = false}) {
    final n = number - 1;
    sb1[0x310 + (n >> 3)] |= 1 << (n & 7);
    if (caught) sb1[0x3B4 + (n >> 3)] |= 1 << (n & 7);
  }

  /// Hall of Fame teams of (species, level, nickname), oldest first. Empty
  /// leaves the Hall of Fame sectors blank, as in a new game.
  final List<List<(int, int, String)>> hallOfFame = [];

  /// Returns the 128 KiB flash. [slotA] and [slotB] are the generations of
  /// the two slots; `null` leaves a slot empty. [corruptSlotB] breaks a
  /// checksum of slot B.
  Uint8List build({int? slotA = 1, int? slotB, bool corruptSlotB = false}) {
    final flash = Uint8List(RadicalRedSave.flashSize);
    final data = ByteData.sublistView(flash);
    final sections = List.generate(14, (_) => Uint8List(0x1000));
    sections[0].setRange(0, 0xF24, sb2);
    for (var id = 1; id <= 4; id++) {
      final start = 0xFF0 * (id - 1);
      final end = start + _sizes[id];
      sections[id].setRange(0, _sizes[id], sb1.sublist(start, end));
    }
    for (var id = 5; id <= 13; id++) {
      final start = 0xFF0 * (id - 5);
      sections[id].setRange(
        0,
        _sizes[id],
        pc.sublist(start, start + _sizes[id]),
      );
    }
    sections[0].setRange(0xF24, 0xFF0, ext.sublist(0, 0xCC));
    sections[4].setRange(0xD98, 0xFF0, ext.sublist(0xCC, 0x324));
    sections[13].setRange(0x450, 0xFF0, ext.sublist(0x324, 0xEC4));
    flash.setRange(30 * 0x1000, 30 * 0x1000 + 0xFF0, ext.sublist(0xEC4));
    flash.setRange(31 * 0x1000, 31 * 0x1000 + 0xFF0, ext.sublist(0x1EB4));
    for (final (slot, generation) in [(0, slotA), (1, slotB)]) {
      if (generation == null) continue;
      for (var id = 0; id < 14; id++) {
        // Store the sectors rotated, as the game does.
        final physical = slot * 14 + (id + 3) % 14;
        final offset = physical * 0x1000;
        flash.setRange(offset, offset + 0x1000, sections[id]);
        data.setUint16(offset + 0xFF4, id, Endian.little);
        var sum = RadicalRedSave.checksum(sections[id], _sizes[id]);
        if (corruptSlotB && slot == 1 && id == 2) sum ^= 1;
        data.setUint16(offset + 0xFF6, sum, Endian.little);
        data.setUint32(offset + 0xFF8, 0x08012025, Endian.little);
        data.setUint32(offset + 0xFFC, generation, Endian.little);
      }
    }
    if (hallOfFame.isNotEmpty) {
      final hall = Uint8List(0x1F00);
      for (final (t, team) in hallOfFame.indexed) {
        for (final (i, (species, level, nickname)) in team.indexed) {
          final p = 144 * t + 24 * i;
          _u32(hall, p, 0x00010001);
          _u16(hall, p + 8, species);
          hall[p + 10] = level;
          _text(hall, p + 11, 10, nickname);
        }
      }
      for (var k = 0; k < 2; k++) {
        final sector = Uint8List(0x1000)
          ..setRange(0, 0xF80, hall.sublist(0xF80 * k, 0xF80 * (k + 1)));
        final offset = (28 + k) * 0x1000;
        flash.setRange(offset, offset + 0x1000, sector);
        data.setUint16(
          offset + 0xFF4,
          RadicalRedSave.checksum(sector, 0xF80),
          Endian.little,
        );
        data.setUint32(offset + 0xFF8, 0x08012025, Endian.little);
      }
    }
    return flash;
  }
}
