import 'dart:typed_data';

import 'package:radicaldex/models/save_pokemon.dart';

/// Thrown when a file is not a readable Radical Red 4.1 save.
class SaveFormatException implements Exception {
  /// Creates the exception with a [message] that can be shown to the user.
  const SaveFormatException(this.message);

  /// What is wrong with the file.
  final String message;

  @override
  String toString() => 'SaveFormatException: $message';
}

/// Event flags read from a save. The numbers come from the game scripts and
/// code of Radical Red 4.1.
abstract final class SaveFlags {
  /// Minimal Grinding mode.
  static const mgm = 0x1032;

  /// Easy mode.
  static const easy = 0x1033;

  /// Hardcore mode.
  static const hardcore = 0x1034;

  /// Restricted mode.
  static const restricted = 0x103C;

  /// Set in both Hardcore and Restricted modes.
  static const restrictedOrHardcore = 0x10BE;

  /// Level-scaled species randomizer.
  static const scaledRandomizer = 0x093A;

  /// Species randomizer.
  static const speciesRandomizer = 0x0940;

  /// Level-up move randomizer.
  static const learnsetRandomizer = 0x0941;

  /// Ability randomizer.
  static const abilityRandomizer = 0x0942;

  /// First badge (Boulder Badge). The eight badges are 0x820 to 0x827, in
  /// gym order.
  static const firstBadge = 0x0820;

  /// Second Giovanni battle. The scaled randomizer uses a larger pool after
  /// it, between the fourth and sixth badges.
  static const giovanni2 = 0x0053;

  /// First trainer flag: trainer N is defeated when flag 0x500 + N is set.
  static const firstTrainer = 0x0500;
}

/// A Radical Red 4.1 save (`.sav`, 128 KiB of flash), read only.
///
/// The file holds two copies of the game, slots A and B, written in turns.
/// The newest valid slot is read; the shared sectors 30 and 31 are added to
/// it. Integers are little-endian.
class RadicalRedSave {
  RadicalRedSave._({
    required this.slot,
    required this.generation,
    required Uint8List saveBlock1,
    required Uint8List saveBlock2,
    required Uint8List pcData,
    required Uint8List extension,
    required this._hallOfFame,
  }) : _sb1 = saveBlock1,
       _sb2 = saveBlock2,
       _pc = pcData,
       _ext = extension;

  /// Size of the flash.
  static const flashSize = 0x20000;

  static const _sectorSize = 0x1000;
  static const _sectorDataSize = 0xFF0;
  static const _signature = 0x08012025;
  static const _sectorsPerSlot = 14;

  /// Size of the main data of each logical sector, used for its checksum.
  /// The rest of the sector, up to 0xFF0, belongs to the extended save.
  static const _sectionSizes = [
    0xF24, 0xFF0, 0xFF0, 0xFF0, 0xD98, //
    0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0xFF0, 0x450,
  ];

  /// 0 for slot A, 1 for slot B.
  final int slot;

  /// Save counter of the slot that was read.
  final int generation;

  final Uint8List _sb1;
  final Uint8List _sb2;
  final Uint8List _pc;
  final Uint8List _ext;

  /// Sectors 28 and 29, shared by both slots, or `null` when invalid.
  final Uint8List? _hallOfFame;

  // The save never changes after parsing: the values read from it are
  // kept in `late final` fields.

  /// Reads [bytes]. Some emulators add 16 bytes after the flash; they are
  /// ignored. Throws a [SaveFormatException] when no slot is valid.
  factory RadicalRedSave.parse(Uint8List bytes) {
    if (bytes.length != flashSize && bytes.length != flashSize + 0x10) {
      throw const SaveFormatException(
        'This file is not a Radical Red save: a save has 128 KB.',
      );
    }
    if (bytes.every((b) => b == 0xFF)) {
      throw const SaveFormatException(
        'This save is empty: the game has never saved in it.',
      );
    }
    final data = ByteData.sublistView(bytes);
    Uint8List sector(int index) => Uint8List.sublistView(
      bytes,
      index * _sectorSize,
      (index + 1) * _sectorSize,
    );

    final slots = <({int slot, int generation, List<Uint8List> sections})>[];
    for (var n = 0; n < 2; n++) {
      final sections = List<Uint8List?>.filled(_sectorsPerSlot, null);
      final generations = <int>{};
      var valid = true;
      for (var i = 0; i < _sectorsPerSlot; i++) {
        final offset = (n * _sectorsPerSlot + i) * _sectorSize;
        final id = data.getUint16(offset + 0xFF4, Endian.little);
        final sum = data.getUint16(offset + 0xFF6, Endian.little);
        final signature = data.getUint32(offset + 0xFF8, Endian.little);
        if (id >= _sectorsPerSlot ||
            sections[id] != null ||
            signature != _signature) {
          valid = false;
          break;
        }
        final s = sector(n * _sectorsPerSlot + i);
        if (checksum(s, _sectionSizes[id]) != sum) {
          valid = false;
          break;
        }
        sections[id] = s;
        generations.add(data.getUint32(offset + 0xFFC, Endian.little));
      }
      if (valid && generations.length == 1) {
        slots.add((
          slot: n,
          generation: generations.single,
          sections: sections.cast<Uint8List>(),
        ));
      }
    }
    if (slots.isEmpty) {
      throw const SaveFormatException(
        'No valid save was found in this file. Save in game, then try '
        'again.',
      );
    }
    var pick = slots.first;
    if (slots.length == 2) {
      // The counter can wrap around: compare in unsigned 32-bit arithmetic.
      final delta = (slots[1].generation - slots[0].generation) & 0xFFFFFFFF;
      if (delta == 0 || delta == 0x80000000) {
        throw const SaveFormatException(
          'The two copies of this save cannot be ordered.',
        );
      }
      pick = delta < 0x80000000 ? slots[1] : slots[0];
    }

    final s = pick.sections;
    Uint8List main(int id) =>
        Uint8List.sublistView(s[id], 0, _sectionSizes[id]);
    Uint8List tail(int id) =>
        Uint8List.sublistView(s[id], _sectionSizes[id], _sectorDataSize);
    Uint8List join(Iterable<Uint8List> parts) {
      final builder = BytesBuilder(copy: false);
      parts.forEach(builder.add);
      return builder.toBytes();
    }

    // The Hall of Fame has its own two sectors: 0xF80 bytes of data each,
    // with the checksum at 0xFF4.
    Uint8List? hallOfFame;
    final hallSectors = [sector(28), sector(29)];
    if (hallSectors.every(
      (t) =>
          ByteData.sublistView(t).getUint32(0xFF8, Endian.little) ==
              _signature &&
          checksum(t, 0xF80) ==
              ByteData.sublistView(t).getUint16(0xFF4, Endian.little),
    )) {
      hallOfFame = join([
        for (final t in hallSectors) Uint8List.sublistView(t, 0, 0xF80),
      ]);
    }

    return RadicalRedSave._(
      hallOfFame: hallOfFame,
      slot: pick.slot,
      generation: pick.generation,
      saveBlock2: Uint8List.fromList(main(0)),
      saveBlock1: join([for (var id = 1; id <= 4; id++) main(id)]),
      pcData: join([for (var id = 5; id <= 13; id++) main(id)]),
      extension: join([
        tail(0),
        tail(4),
        tail(13),
        Uint8List.sublistView(sector(30), 0, _sectorDataSize),
        Uint8List.sublistView(sector(31), 0, _sectorDataSize),
      ]),
    );
  }

  /// The checksum of a save sector: the sum of the first [length] bytes as
  /// 32-bit words, folded to 16 bits.
  static int checksum(Uint8List sector, int length) {
    final data = ByteData.sublistView(sector);
    var total = 0;
    for (var p = 0; p < length; p += 4) {
      total = (total + data.getUint32(p, Endian.little)) & 0xFFFFFFFF;
    }
    return (total + (total >> 16)) & 0xFFFF;
  }

  int _u16(Uint8List b, int p) => b[p] | b[p + 1] << 8;

  int _u32(Uint8List b, int p) =>
      b[p] | b[p + 1] << 8 | b[p + 2] << 16 | b[p + 3] << 24;

  /// Value of the RR variable [id], from 0x5000 to 0x51FF, in the extended
  /// save.
  int _variable(int id) => _u16(_ext, 0x200 + 2 * (id - 0x5000));

  /// The player's name.
  String get playerName => decodeText(Uint8List.sublistView(_sb2, 0, 8));

  /// 0 for a boy, 1 for a girl.
  int get gender => _sb2[8];

  /// The visible Trainer ID.
  int get trainerId => _u16(_sb2, 0xA);

  /// The hidden Secret ID.
  int get secretId => _u16(_sb2, 0xC);

  /// The 32-bit ID that the randomizers use as their seed:
  /// Secret ID << 16 | Trainer ID.
  int get fullTrainerId => secretId << 16 | trainerId;

  /// Whether event flag [flag] is set. Flags 0 to 0x8FF are in save block 1,
  /// flags 0x900 to 0x18FF in the extended save.
  bool isFlagSet(int flag) {
    if (flag < 0 || flag >= 0x1900) {
      throw RangeError.range(flag, 0, 0x18FF, 'flag');
    }
    if (flag < 0x900) {
      return _sb1[0xEE0 + (flag >> 3)] & (1 << (flag & 7)) != 0;
    }
    final j = flag - 0x900;
    return _ext[j >> 3] & (1 << (j & 7)) != 0;
  }

  /// Number of badges, counted from flags 0x820 to 0x827.
  int get badgeCount =>
      [for (var i = 0; i < 8; i++) SaveFlags.firstBadge + i]
          .where(isFlagSet)
          .length;

  /// The party, in order.
  late final List<SavePokemon> party = _readParty();

  List<SavePokemon> _readParty() {
    final count = _sb1[0x34];
    if (count > 6) {
      throw const SaveFormatException('The party of this save is invalid.');
    }
    return [
      for (var i = 0; i < count; i++)
        readPokemon(Uint8List.sublistView(_sb1, 0x38 + 100 * i), party: true),
    ];
  }

  /// The 25 PC boxes. Boxes 1 to 19 are in the PC sectors, 20 to 22 in the
  /// extended save, 23 and 24 in save block 1 and 25 in save block 2.
  late final List<SaveBox> boxes = _readBoxes();

  List<SaveBox> _readBoxes() {
    final groups = [
      (_pc, 4, 19),
      (_ext, 0x19D0, 3),
      (_sb1, 0x1F08, 2),
      (_sb2, 0xB0, 1),
    ];
    final result = <SaveBox>[];
    for (final (buffer, start, count) in groups) {
      for (var i = 0; i < count; i++) {
        result.add(
          SaveBox(
            name: boxName(result.length),
            slots: [
              for (var j = 0; j < 30; j++)
                _boxSlot(buffer, start + 58 * (30 * i + j)),
            ],
          ),
        );
      }
    }
    return result;
  }

  SavePokemon? _boxSlot(Uint8List buffer, int offset) {
    if (_u16(buffer, offset + 0x1C) == 0) return null;
    return readPokemon(Uint8List.sublistView(buffer, offset, offset + 58));
  }

  /// The name of box [index], from 0. Boxes 1 to 14 keep the names of the
  /// original game at PC+0x8344; RR stores boxes 15 to 25 at PC+0x82E1, from
  /// the last box backwards.
  String boxName(int index) {
    final offset = index < 14 ? 0x8344 + 9 * index : 0x82E1 + 9 * (24 - index);
    final name = decodeText(Uint8List.sublistView(_pc, offset, offset + 9));
    return name.trim().isEmpty ? 'Box ${index + 1}' : name.trim();
  }

  /// The box open when the game was saved, from 0.
  int get currentBox => _pc[0] < 25 ? _pc[0] : 0;

  /// The bag: the non-empty stacks of each pocket.
  late final Map<BagPocket, List<BagItem>> bag = _readBag();

  Map<BagPocket, List<BagItem>> _readBag() {
    const layout = {
      BagPocket.items: (0x9AC, 450),
      BagPocket.keyItems: (0x10B4, 75),
      BagPocket.pokeBalls: (0x11E0, 50),
      BagPocket.tmsHms: (0x12A8, 128),
      BagPocket.berries: (0x14A8, 75),
    };
    return {
      for (final MapEntry(key: pocket, value: (start, count)) in layout.entries)
        pocket: [
          for (var i = 0; i < count; i++)
            if (_u16(_ext, start + 4 * i) != 0)
              (
                itemId: _u16(_ext, start + 4 * i),
                quantity: _u16(_ext, start + 4 * i + 2),
              ),
        ],
    };
  }

  /// The money, in Pokédollars: SB1+0x290 XOR the key at SB2+0xF20.
  int get money => _u32(_sb1, 0x290) ^ _u32(_sb2, 0xF20);

  /// The Battle Points and win streaks of the Battle Simulator, kept in the
  /// variables 0x5134 to 0x513F.
  SaveBattleSimulator get battleSimulator => (
    battlePoints: _variable(0x513F),
    currentStreak: _variable(0x5135),
    bestNormalStreak: _variable(0x5134),
    bestHardcoreStreak: _variable(0x5136),
  );

  /// Highest National Pokédex number of the game.
  static const maxNationalDex = 1025;

  /// National Pokédex numbers marked seen.
  late final Set<int> pokedexSeen = _pokedex(0x310);

  /// National Pokédex numbers marked caught.
  late final Set<int> pokedexCaught = _pokedex(0x3B4);

  /// One bit per National Pokédex number, from bit 0 for number 1. Bits
  /// past 1025 are ignored: some edited saves set them.
  Set<int> _pokedex(int offset) => {
    for (var n = 1; n <= maxNationalDex; n++)
      if (_sb1[offset + ((n - 1) >> 3)] & (1 << ((n - 1) & 7)) != 0) n,
  };

  /// Highest trainer ID of the game.
  static const maxTrainerId = 742;

  /// Whether the trainer [trainerId] was defeated (flag 0x500 + ID).
  bool isTrainerDefeated(int trainerId) =>
      trainerId >= 1 &&
      trainerId <= maxTrainerId &&
      isFlagSet(SaveFlags.firstTrainer + trainerId);

  /// The IDs of the defeated trainers.
  late final List<int> defeatedTrainerIds = [
    for (var id = 1; id <= maxTrainerId; id++)
      if (isTrainerDefeated(id)) id,
  ];

  /// The teams of the Hall of Fame, oldest first, or `null` when its
  /// sectors are invalid (a game that never entered the Hall of Fame).
  late final List<List<HallOfFamePokemon>>? hallOfFame = _readHallOfFame();

  List<List<HallOfFamePokemon>>? _readHallOfFame() {
    final h = _hallOfFame;
    if (h == null) return null;
    final teams = <List<HallOfFamePokemon>>[];
    // 40 teams of six 24-byte records. The first empty team ends the list.
    for (var team = 0; team < 40; team++) {
      final start = team * 144;
      if (_u16(h, start + 8) == 0) break;
      teams.add([
        for (var p = start; p < start + 144; p += 24)
          if (_u16(h, p + 8) != 0)
            HallOfFamePokemon(
              originalTrainerId: _u32(h, p),
              personality: _u32(h, p + 4),
              speciesId: _u16(h, p + 8),
              level: h[p + 10],
              nickname: decodeText(Uint8List.sublistView(h, p + 11, p + 21)),
            ),
      ]);
    }
    return teams;
  }

  /// Reads a party record (100 bytes) or a box record (58 bytes).
  static SavePokemon readPokemon(Uint8List b, {bool party = false}) {
    int u16(int p) => b[p] | b[p + 1] << 8;
    int u32(int p) => b[p] | b[p + 1] << 8 | b[p + 2] << 16 | b[p + 3] << 24;
    final ivWord = u32(party ? 0x48 : 0x36);
    final List<int> moves;
    if (party) {
      moves = [for (var i = 0; i < 4; i++) u16(0x2C + 2 * i)];
    } else {
      // Four 10-bit move IDs packed in five bytes.
      var packed = 0;
      for (var i = 4; i >= 0; i--) {
        packed = packed << 8 | b[0x27 + i];
      }
      moves = [for (var i = 0; i < 4; i++) packed >> (10 * i) & 0x3FF];
    }
    final evStart = party ? 0x38 : 0x2C;
    return SavePokemon(
      personality: u32(0),
      originalTrainerId: u32(4),
      nickname: decodeText(Uint8List.sublistView(b, 8, 18)),
      originalTrainerName: decodeText(Uint8List.sublistView(b, 0x14, 0x1B)),
      speciesId: u16(party ? 0x20 : 0x1C),
      heldItemId: u16(party ? 0x22 : 0x1E),
      experience: u32(party ? 0x24 : 0x20),
      friendship: b[party ? 0x29 : 0x25],
      moveIds: moves,
      evs: [for (var i = 0; i < 6; i++) b[evStart + i]],
      ivs: [for (var i = 0; i < 6; i++) ivWord >> (5 * i) & 31],
      isEgg: ivWord >> 30 & 1 == 1,
      hasHiddenAbility: ivWord >> 31 & 1 == 1,
      metLocation: b[party ? 0x45 : 0x33],
      level: party ? b[0x54] : null,
      pp: party ? [for (var i = 0; i < 4; i++) b[0x34 + i]] : null,
      stats: party ? [for (var i = 0; i < 7; i++) u16(0x56 + 2 * i)] : null,
    );
  }

  /// The settings of the save: modes, randomizers and progression.
  late final SaveSummary summary = SaveSummary(
    playerName: playerName,
    gender: gender,
    trainerId: trainerId,
    secretId: secretId,
    easy: isFlagSet(SaveFlags.easy),
    hardcore: isFlagSet(SaveFlags.hardcore),
    restricted: isFlagSet(SaveFlags.restricted),
    minimalGrinding: isFlagSet(SaveFlags.mgm),
    scaledRandomizer: isFlagSet(SaveFlags.scaledRandomizer),
    speciesRandomizer: isFlagSet(SaveFlags.speciesRandomizer),
    learnsetRandomizer: isFlagSet(SaveFlags.learnsetRandomizer),
    abilityRandomizer: isFlagSet(SaveFlags.abilityRandomizer),
    badges: [
      for (var i = 0; i < 8; i++)
        if (isFlagSet(SaveFlags.firstBadge + i)) i + 1,
    ],
    giovanni2Defeated: isFlagSet(SaveFlags.giovanni2),
  );

  /// Decodes a name in the game's character set. Stops at 0xFF. Characters
  /// outside the table are shown as `?`.
  static String decodeText(Uint8List bytes) {
    final out = StringBuffer();
    for (final c in bytes) {
      if (c == 0xFF) break;
      out.write(_charset[c] ?? '?');
    }
    return out.toString();
  }

  static final Map<int, String> _charset = {
    0x00: ' ',
    for (var i = 0; i < 10; i++) 0xA1 + i: '$i',
    for (var i = 0; i < 26; i++) 0xBB + i: String.fromCharCode(0x41 + i),
    for (var i = 0; i < 26; i++) 0xD5 + i: String.fromCharCode(0x61 + i),
    0xAB: '!',
    0xAC: '?',
    0xAD: '.',
    0xAE: '-',
    0xAF: '·',
    0xB0: '…',
    0xB1: '“',
    0xB2: '”',
    0xB3: '‘',
    0xB4: '’',
    0xB5: '♂',
    0xB6: '♀',
    0xB8: ',',
    0xBA: '/',
    0x5B: '%',
    0x5C: '(',
    0x5D: ')',
    0x01: 'À',
    0x02: 'Á',
    0x03: 'Â',
    0x04: 'Ç',
    0x05: 'È',
    0x06: 'É',
    0x07: 'Ê',
    0x08: 'Ë',
    0x09: 'Ì',
    0x0B: 'Î',
    0x0C: 'Ï',
    0x0D: 'Ò',
    0x0E: 'Ó',
    0x0F: 'Ô',
    0x10: 'Œ',
    0x11: 'Ù',
    0x12: 'Ú',
    0x13: 'Û',
    0x14: 'Ñ',
    0x15: 'ß',
    0x16: 'à',
    0x17: 'á',
    0x19: 'ç',
    0x1A: 'è',
    0x1B: 'é',
    0x1C: 'ê',
    0x1D: 'ë',
    0x1E: 'ì',
    0x20: 'î',
    0x21: 'ï',
    0x22: 'ò',
    0x23: 'ó',
    0x24: 'ô',
    0x25: 'œ',
    0x26: 'ù',
    0x27: 'ú',
    0x28: 'û',
    0x29: 'ñ',
  };
}

/// What the app shows and uses from an imported save in this version.
class SaveSummary {
  /// Creates a summary.
  const SaveSummary({
    required this.playerName,
    required this.gender,
    required this.trainerId,
    required this.secretId,
    required this.easy,
    required this.hardcore,
    required this.restricted,
    required this.minimalGrinding,
    required this.scaledRandomizer,
    required this.speciesRandomizer,
    required this.learnsetRandomizer,
    required this.abilityRandomizer,
    required this.badges,
    required this.giovanni2Defeated,
  });

  /// The player's name.
  final String playerName;

  /// 0 for a boy, 1 for a girl.
  final int gender;

  /// The visible Trainer ID.
  final int trainerId;

  /// The hidden Secret ID.
  final int secretId;

  /// Easy mode.
  final bool easy;

  /// Hardcore mode.
  final bool hardcore;

  /// Restricted mode.
  final bool restricted;

  /// Minimal Grinding mode.
  final bool minimalGrinding;

  /// Level-scaled species randomizer.
  final bool scaledRandomizer;

  /// Species randomizer.
  final bool speciesRandomizer;

  /// Level-up move randomizer.
  final bool learnsetRandomizer;

  /// Ability randomizer.
  final bool abilityRandomizer;

  /// The badges obtained, from 1 (Brock) to 8 (Giovanni).
  final List<int> badges;

  /// Whether the second Giovanni battle is won (flag 0x53).
  final bool giovanni2Defeated;

  /// The 32-bit randomizer seed: Secret ID << 16 | Trainer ID.
  int get fullTrainerId => secretId << 16 | trainerId;

  /// [fullTrainerId] in hexadecimal, such as `0xD4313039`.
  String get hexTrainerId =>
      '0x${fullTrainerId.toRadixString(16).toUpperCase().padLeft(8, '0')}';

  /// The difficulty, in the game's words.
  String get difficulty => hardcore
      ? 'Hardcore'
      : restricted
      ? 'Restricted'
      : easy
      ? 'Easy'
      : 'Normal';

  /// The randomizers that are on, in the game's words.
  List<String> get randomizers => [
    if (scaledRandomizer) 'Scaled species',
    if (speciesRandomizer) 'Species',
    if (learnsetRandomizer) 'Learnsets',
    if (abilityRandomizer) 'Abilities',
  ];
}
