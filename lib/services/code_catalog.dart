import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_types.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/services/area_catalog.dart';

/// A cheat code and its effect.
class CheatCode {
  /// Creates a cheat code.
  const CheatCode(this.code, this.effect, {this.newGamePlus = false});

  /// The code to enter.
  final String code;

  /// What the code does.
  final String effect;

  /// Whether the code only works in New Game Plus.
  final bool newGamePlus;
}

/// A nurse code that gives a team of six Pokémon of one type.
class MonotypeCode {
  /// Creates a monotype team code.
  const MonotypeCode(this.type, this.code, this.quantity, this.level);

  /// The type of the team.
  final DexTypes type;

  /// The code to enter.
  final String code;

  /// Number of Pokémon given.
  final int quantity;

  /// Level of the Pokémon given, if fixed.
  final int? level;
}

/// A Mystery Gift code and the Pokémon it gives.
class MysteryGiftCode {
  /// Creates a Mystery Gift code.
  const MysteryGiftCode(this.code, this.encounter);

  /// The code to enter.
  final String code;

  /// The Pokémon received.
  final AreaEncounter encounter;
}

/// Every code of the game: TV cheats, monotype teams and Mystery Gifts.
class CodeCatalog {
  /// Builds the code lists from the acquisitions of [data].
  CodeCatalog(DexData data) {
    final source = data.source;
    final definitions = source.codes;
    caseSensitive = source.codesAreCaseSensitive;
    final display = AcquisitionDisplay(data);
    final types = {for (final type in data.types.values) type.name: type};
    for (final MapEntry(:key, :value) in definitions.entries) {
      if (value is Map &&
          value['kind'] == 'cheat' &&
          value['description'] is String) {
        cheats.add(
          CheatCode(
            key,
            value['description'] as String,
            newGamePlus: value['newGamePlus'] == true,
          ),
        );
      }
    }
    final teamsByType = <int, MonotypeCode>{};
    final giftsByCode = <(String, int), MysteryGiftCode>{};

    for (final reward in source.acquisitions) {
      final code = reward.code;
      if (code == null ||
          code.isEmpty ||
          reward.kind != AcquisitionKind.pokemon) {
        continue;
      }
      final level = reward.level;
      final type = types[code];
      if (type != null &&
          reward.method == 'codeReward' &&
          reward.speciesSelection == 'generated' &&
          reward.quantity == 6) {
        teamsByType[type.id] = MonotypeCode(type, code, 6, level);
      }
      if (reward.method == 'mysteryGift') {
        final species = data.species[reward.speciesId];
        if (species == null) continue;
        giftsByCode[(code, species.id)] = MysteryGiftCode(
          code,
          AreaEncounter(
            species,
            fixedLevel: level,
            heldItem: data.items[reward.heldItemId],
            guaranteedShiny: reward.shiny,
            notes: display.pokemonNotes(reward),
          ),
        );
      }
    }

    monotypeTeams.addAll(
      teamsByType.values.toList()
        ..sort((a, b) => a.type.id.compareTo(b.type.id)),
    );
    mysteryGifts.addAll(
      giftsByCode.values.toList()..sort(
        (a, b) => a.encounter.species.name.compareTo(b.encounter.species.name),
      ),
    );
    giftsOncePerSave =
        mysteryGifts.isNotEmpty &&
        mysteryGifts.every(
          (gift) => definitions[gift.code]?['repeatable'] == false,
        );
  }

  /// Cheat codes, with their effect, in catalog order. They are typed at the
  /// TV, or at the nurse for the New Game Plus codes.
  final cheats = <CheatCode>[];

  /// Monotype team codes, sorted by type ID.
  final monotypeTeams = <MonotypeCode>[];

  /// Mystery Gift codes, sorted by species name.
  final mysteryGifts = <MysteryGiftCode>[];

  /// Whether the game matches codes case-sensitively.
  bool caseSensitive = false;

  /// Whether each Mystery Gift can only be redeemed once per save file.
  bool giftsOncePerSave = false;
}
