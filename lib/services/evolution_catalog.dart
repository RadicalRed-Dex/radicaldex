import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/game_rules.dart';

/// Availability rules and captions of evolutions and form changes, for the
/// current mode.
class EvolutionCatalog {
  /// Creates the catalog of [data] with the rules of the given mode.
  EvolutionCatalog(this.data, {GameMode mode = GameMode.normal})
    : rules = GameRules(data, mode: mode);

  /// The catalog.
  final DexData data;

  /// Game rules of the current mode.
  final GameRules rules;

  /// Returns the available form changes that lead to the species [target] from
  /// another species.
  List<JsonMap> formsFor(int target) => [
    for (final f in data.source.formChanges)
      if (f['speciesId'] != target &&
          jsonInts(f['formSpeciesIds']).contains(target) &&
          rules.alternativesOf(f).isNotEmpty)
        f,
  ];

  /// Returns the first available form change that leads to [target], or `null`.
  JsonMap? formFor(int target) {
    final rows = formsFor(target);
    return rows.isEmpty ? null : rows.first;
  }

  /// Whether [evolution] is available in the current mode. Always true when
  /// the catalog has no record for its target.
  bool visible(DexSpeciesEvolutions evolution) {
    final rows = _evolutionsByTarget[evolution.pokemonId] ?? const <JsonMap>[];
    return rows.isEmpty || rows.any((e) => rules.alternativesOf(e).isNotEmpty);
  }

  // Built once: scanning every species on each call stutters long lists.
  late final Map<dynamic, List<JsonMap>> _evolutionsByTarget =
      _indexEvolutions();
  Map<dynamic, List<JsonMap>> _indexEvolutions() {
    final byTarget = <dynamic, List<JsonMap>>{};
    for (final s in data.source.speciesRows) {
      for (final e in jsonObjects(s['evolutions'])) {
        (byTarget[e['targetSpeciesId']] ??= []).add(e);
      }
    }
    return byTarget;
  }

  static const _placeMethods = {'interaction', 'machine'};

  /// Returns the text shown on the arrow of [evolution]: how to obtain the
  /// species it leads to.
  ///
  /// Written from the catalog rules: the form caption when there is one,
  /// otherwise the evolution method and its requirements, or the form change
  /// items and moves. Empty when nothing is known.
  String methodText(DexSpeciesEvolutions evolution) {
    final caption = this.caption(evolution.pokemonId);
    if (caption != null) return caption;
    final rules = evolution.rules;
    if (rules.isEmpty) return '';
    if (rules.first.containsKey('targetSpeciesId')) {
      return _evolutionText(rules.first);
    }
    final items = [
      for (final row in rules)
        if (row['method'] == 'heldItem') data.items[row['itemId']]?.name,
    ].nonNulls.toSet();
    if (items.length > 1) return 'Give ${items.join('\nor ')}';
    return _formText(rules.first);
  }

  String _formText(JsonMap form) {
    final item = data.items[form['itemId']]?.name;
    final move = data.moves[form['moveId']]?.name;
    return switch (form['method']) {
      'knownMove' => 'Learn ${move ?? 'the required move'}',
      'useItem' || 'fusion' => item ?? '',
      _ when move != null => 'Use $move',
      _ when item != null => 'Give $item',
      _ => '',
    };
  }

  String _evolutionText(JsonMap rule) {
    final alternatives = data.source.availability(rule).alternatives;
    final requirements = alternatives.isEmpty
        ? const <Requirement>[]
        : alternatives.first.requirements;
    T? requirement<T extends Requirement>() =>
        requirements.whereType<T>().firstOrNull;

    final level = requirement<LevelRequirement>()?.value ?? 0;
    final gender = switch (requirement<GenderRequirement>()?.value) {
      'female' => 'Female',
      'male' => 'Male',
      _ => null,
    };
    final time = switch (requirement<TimeOfDayRequirement>()?.value) {
      'day' => 'Day',
      'night' => 'Night',
      'dusk' => 'Dusk',
      _ => null,
    };
    String type(int typeId) => data.types[typeId]?.name ?? '?';
    switch (rule['method']) {
      case 'useItem':
        final item = data.items[rule['itemId']]?.name ?? '';
        return gender == null ? item : '$item ($gender)';
      case 'additionalPokemonOnEvolution':
        return level > 0
            ? 'Lv. $level (with Free party slot and Pokeball)'
            : '';
      case 'levelUp':
        final friendship = requirement<FriendshipRequirement>() != null;
        if (requirement<KnownMoveRequirement>() case final move?) {
          return 'Learn ${data.moves[move.moveId]?.name}';
        }
        if (requirement<KnownMoveTypeRequirement>() case final move?
            when friendship) {
          return 'Friendship (with ${type(move.typeId)} Type move)';
        }
        if (friendship) {
          return time == null || time == 'Dusk'
              ? 'Friendship'
              : 'Friendship ($time)';
        }
        if (requirement<StatComparisonRequirement>() case final stat?) {
          final sign = switch (stat.comparison) {
            Comparison.gt => '>',
            Comparison.eq => '=',
            Comparison.lt => '<',
            _ => null,
          };
          return sign == null ? '' : 'Lv. $level\n(Atk $sign Def)';
        }
        if (requirement<PersonalityGroupRequirement>() != null) {
          return 'Lv. $level (50%)';
        }
        if (requirement<WeatherRequirement>()?.value == 'rain') {
          return 'Lv. $level (Rain)';
        }
        if (requirement<PartyTypeRequirement>() case final party?) {
          return 'Lv. $level (with ${type(party.typeId)} Type in Party)';
        }
        if (requirement<PartySpeciesRequirement>() case final party?) {
          return 'Level up with ${data.species[party.speciesId]?.name} in party';
        }
        if (gender != null) return 'Lv. $level ($gender)';
        if (requirement<NatureRequirement>() != null) {
          return 'Lv. $level (With certain natures)';
        }
        if (time != null) return 'Lv. $level ($time)';
        if (level > 0 &&
            requirements.every(
              (r) =>
                  r is LevelRequirement ||
                  r is SettingRequirement ||
                  r is MilestoneRequirement,
            )) {
          return 'Lv. $level';
        }
    }
    return '';
  }

  /// Whether the form [target] can revert to its base form, as given by the
  /// catalog. Battle forms such as Mega Evolutions revert after the battle.
  bool reversible(int target) => formFor(target)?['reversible'] == true;

  /// Returns a short text that explains how to obtain the form [target], or
  /// `null` when there is nothing to add.
  ///
  /// Covers fusions, special interactions, required moves and in-battle
  /// transformations.
  String? caption(int target) {
    final form = formFor(target);
    if (form == null) return null;
    final item = data.items[form['itemId']]?.name;
    if (form['method'] == 'fusion') {
      final i = jsonInts(form['formSpeciesIds']).indexOf(target);
      final partners = jsonInts(form['partnerSpeciesIds']);
      final partner = i >= 0 && i < partners.length
          ? data.species[partners[i]]?.name
          : null;
      return [?item, if (partner != null) '(with $partner)'].join('\n');
    }
    // Form changes done at a place: the options come from the catalog (items,
    // interaction and machine areas), not from hard-coded species.
    final rows = formsFor(target);
    if (rows.any((r) => _placeMethods.contains(r['method']))) {
      final options = <String>{};
      for (final row in rows) {
        final places = [
          for (final area in jsonStrings(row['areaIds']))
            data.source.areaName(area),
        ].join(' / ');
        switch (row['method']) {
          case 'interaction':
            options.add('Interact in $places');
          case 'machine':
            options.add('Use the machine in $places');
          default:
            final name = data.items[row['itemId']]?.name;
            if (name != null) options.add(name);
        }
      }
      return options.join('\nor ');
    }
    if (form['method'] == 'knownMove') {
      return 'Learn ${data.moves[form['moveId']]?.name ?? 'the required move'}';
    }
    if (form['method'] != 'battleTransformation') return null;
    final trigger = form['trigger'] is Map
        ? jsonObject(form['trigger'])
        : <String, dynamic>{};
    final ability = switch (form['abilityId']) {
      final int id => data.source.abilityRow(id),
      _ => null,
    };
    final names = jsonStrings(ability?['names']);
    final abilityName = names.isEmpty ? null : names.first;
    switch (trigger['kind']) {
      case 'heldItem':
        return item == null ? 'During Battle' : 'During Battle\nHolding $item';
      case 'defeatOpponent':
        return 'During Battle\nDefeat an opponent${abilityName == null ? '' : ' with $abilityName'}';
      case 'useMove':
        return 'During Battle\nUse ${data.moves[form['moveId']]?.name ?? 'the required move'}';
      case 'hpThreshold':
        return 'During Battle\nAt ${trigger['percent']}% HP${abilityName == null ? '' : ' with $abilityName'}';
      case 'switchOutAndReturn':
        return 'During Battle\nSwitch out and back in';
      case 'battleStart':
        return 'During Battle\nAt battle start${abilityName == null ? '' : ' with $abilityName'}';
      case 'weather':
        return trigger['weather'] == 'sun'
            ? 'During Battle\nIn sunlight'
            : 'During Battle';
      case 'moveCategory':
        return 'During Battle';
      case 'battleState':
        final level = data.source
            .availability(form)
            .alternatives
            .expand((alternative) => alternative.requirements)
            .whereType<LevelRequirement>()
            .firstOrNull;
        final minimum = level == null
            ? null
            : level.value + (level.comparison == Comparison.gt ? 1 : 0);
        return [
          'During Battle',
          if (abilityName != null)
            'With $abilityName${minimum == null ? '' : ' (Lv. $minimum+)'}',
        ].join('\n');
    }
    return null;
  }
}
