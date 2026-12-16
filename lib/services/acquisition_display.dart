import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/models/stat.dart';

/// Short player-facing text derived from canonical acquisition records.
class AcquisitionDisplay {
  /// Creates the text helpers of [data].
  const AcquisitionDisplay(this.data);

  /// The catalog.
  final DexData data;

  String _article(String name) =>
      RegExp(r'^[aeiou]', caseSensitive: false).hasMatch(name) ? 'an' : 'a';

  /// Returns the money costs of [row] for the availability [variant]: the row
  /// price, or the variant costs.
  List<MoneyCost> costs(Acquisition? row, Alternative variant) {
    if (row?.price case final price?) {
      return [MoneyCost(price, row!.currency ?? 'Pokedollar')];
    }
    return variant.costs.whereType<MoneyCost>().toList();
  }

  /// Whether [row] is bought in a shop or has a cost in [variant].
  bool isPurchase(Acquisition row, Alternative variant) =>
      row.method == 'shop' ||
      row.method == 'purchase' ||
      costs(row, variant).isNotEmpty;

  /// Returns the conditions of [row] for [variant] as short player-facing
  /// labels. [row] is `null` for availabilities outside acquisitions, such as
  /// the Battle Simulator unlock.
  ///
  /// Covers choices, random rewards, milestones, defeated trainers, required
  /// items and money, party and starter conditions, and win streaks. The price
  /// is included unless [includePrice] is false.
  List<String> conditions(
    Acquisition? row,
    Alternative variant, {
    bool includePrice = true,
  }) {
    final prices = costs(row, variant);
    final itemCosts = variant.costs.whereType<ItemCost>().toList();
    final labels = <String>{};
    final selection = row?.speciesSelection;
    final repeatable = row?.repeatable ?? false;
    if (selection == 'choice' && row?.maximumChoices == 1) {
      labels.add('Choose one Pokémon');
    }
    if (selection == 'random') {
      labels.add(repeatable ? 'Random Pokémon · Repeatable' : 'Random Pokémon');
    } else if (repeatable) {
      labels.add('Repeatable');
    }
    final requirements = variant.requirements;
    final perfectIvs = requirements
        .whereType<PokemonStatRequirement>()
        .where(
          (r) =>
              r.category == 'IV' &&
              r.comparison == Comparison.ge &&
              r.value == 31,
        )
        .toList();
    final allPerfect =
        perfectIvs.map((r) => r.stat).toSet().length == Stat.values.length;
    for (final r in requirements) {
      switch (r) {
        case MilestoneRequirement(:final milestoneId, :final completed):
          final milestones = data.source.milestones.where(
            (m) => m['id'] == milestoneId,
          );
          if (milestones.isNotEmpty) {
            final label = milestoneId == data.source.postgameMilestoneId
                ? 'entering the Hall of Fame'
                : milestones.first['label'];
            labels.add('${completed ? 'After' : 'Before'} $label');
          }
        case TrainerDefeatedRequirement(:final trainerId):
          final trainer = data.source.trainerRow(trainerId);
          final stages = {
            for (final battle in data.source.battles.where(
              (b) => b.trainerId == trainerId,
            ))
              for (final v in battle.availability.alternatives)
                v.rematchIndex ?? 0,
          };
          final rematch = stages.length == 1 && stages.single > 0
              ? ' (rematch ${stages.single})'
              : '';
          if (trainer != null) {
            labels.add('After defeating ${trainer['name']}$rematch');
          }
        case ItemQuantityRequirement(
          :final itemId,
          :final comparison,
          quantity: final count,
        ):
          final name = data.items[itemId]?.name;
          if (name == null) continue;
          if (comparison == Comparison.ge &&
              itemCosts.any((c) => c.itemId == itemId && count <= c.quantity)) {
            continue;
          }
          final amount = count == 1 && selection != 'random'
              ? name
              : '$count × $name';
          labels.add(switch (comparison) {
            Comparison.lt => 'Requires fewer than $count × $name',
            Comparison.le => 'Requires at most $count × $name',
            Comparison.eq => 'Requires exactly $count × $name',
            Comparison.gt => 'Requires more than $count × $name',
            _ => 'Requires $amount',
          });
        case CurrencyBalanceRequirement(:final currency, :final value):
          if (prices.any((p) => p.currency == currency && value <= p.amount)) {
            continue;
          }
          labels.add('Requires ${MoneyCost(value, currency).text}');
        case FossilChoiceRequirement(:final fossil, :final chosen):
          final name = switch (fossil) {
            'dome' => 'Dome Fossil',
            'helix' => 'Helix Fossil',
            _ => null,
          };
          if (name != null) {
            labels.add(
              chosen
                  ? 'If you chose the $name'
                  : 'If you did not choose the $name',
            );
          }
        case ConsecutiveWinsRequirement(:final value):
          labels.add('$value-win streak in the Battle Simulator');
        case SimulatorModeRequirement(:final mode):
          labels.add(
            mode == 'hardcore'
                ? 'Hardcore Simulator mode'
                : 'Normal Simulator mode',
          );
        case FreeRoamingSlotRequirement():
          labels.add('Requires a free roaming slot');
        case PartyTypeRequirement(
          :final typeId,
          :final present,
          :final includesMegaEvolutions,
        ):
          final type = data.types[typeId]?.name;
          if (type != null) {
            labels.add(
              present
                  ? 'Requires ${_article(type)} $type-type Pokémon in your party'
                  : 'No $type-type Pokémon in your party'
                        '${includesMegaEvolutions ? ' (including Mega Evolutions)' : ''}',
            );
          }
        case PokemonStatRequirement(
          :final stat,
          :final category,
          :final comparison,
          :final value,
        ):
          if (allPerfect && perfectIvs.contains(r)) {
            labels.add('Show a Pokémon with 31 IVs in every stat');
            continue;
          }
          final qualifier = switch (comparison) {
            Comparison.gt => 'more than',
            Comparison.lt => 'less than',
            Comparison.le => 'at most',
            Comparison.eq => 'exactly',
            _ => 'at least',
          };
          final amount = category == 'baseStat'
              ? '$value base ${stat.label}'
              : '$value ${stat.label} ${category}s';
          labels.add('Show a Pokémon with $qualifier $amount');
        case ShinyPokemonRequirement(:final shiny):
          if (shiny) labels.add('Show a shiny Pokémon');
        case FollowerTypeRequirement(:final typeId):
          final type = data.types[typeId]?.name;
          if (type != null) {
            labels.add('Requires ${_article(type)} $type-type follower');
          }
        case StarterRegionRequirement(:final region):
          labels.add('Starter region: $region');
        case StarterTypeRequirement(:final typeIds):
          final names = typeIds
              .map((id) => data.types[id]?.name)
              .whereType<String>();
          if (names.isNotEmpty) {
            labels.add('If you chose a ${names.join(' or ')}-type starter');
          }
        default:
          // Settings, story phases and evolution conditions are shown by the
          // screens that use them.
          break;
      }
    }
    if (includePrice) {
      for (final cost in itemCosts) {
        final name = data.items[cost.itemId]?.name;
        if (name != null) labels.add('Cost: ${cost.quantity} × $name');
      }
      if (prices.isNotEmpty) {
        labels.add('Price: ${prices.map((p) => p.text).join(' + ')}');
      }
    }
    return List.unmodifiable(labels);
  }

  /// Returns the names of the exclusive moves a gift Pokémon of [row] knows.
  List<String> giftMoves(Acquisition row) => [
    for (final id in row.exclusiveMoveIds.toSet())
      if (data.moves[id] != null) data.moves[id]!.name,
  ];

  /// Returns notes on a gift Pokémon of [row]: gift moves, ability choice and
  /// fixed ability.
  List<String> pokemonNotes(Acquisition row) {
    final moves = giftMoves(row);
    final ability = switch (row.abilityId) {
      final id? => data.source.abilityRow(id),
      null => null,
    };
    final names = jsonStrings(ability?['names']);
    return [
      if (moves.isNotEmpty)
        '${moves.length == 1 ? 'Gift move' : 'Gift moves'}: ${moves.join(', ')}',
      if (row.abilitySelection == 'choice' &&
          row.abilityChoices.contains('hidden'))
        'Choose a Normal or Hidden Ability',
      if (names.isNotEmpty) 'Ability: ${names.first}',
    ];
  }

  /// Returns the standard shop price of [itemId], or `null` when it has none.
  MoneyCost? basePrice(int itemId) {
    final value = data.source.itemRow(itemId)?['price'];
    return value is int && value > 0 ? MoneyCost(value, 'Pokedollar') : null;
  }

  /// Returns every distinct price of [itemId] across acquisitions, sorted by
  /// currency then amount.
  List<MoneyCost> itemPrices(int itemId) {
    final unique = <MoneyCost>{};
    for (final row in data.source.acquisitions) {
      if (row.kind != AcquisitionKind.item || row.itemId != itemId) continue;
      for (final variant in row.availability.orAlways) {
        unique.addAll(costs(row, variant));
      }
    }
    final prices = unique.toList()
      ..sort(
        (a, b) => a.currency == b.currency
            ? a.amount.compareTo(b.amount)
            : a.currency.compareTo(b.currency),
      );
    return prices;
  }
}
