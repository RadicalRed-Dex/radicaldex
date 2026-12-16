import 'package:material_ui/material_ui.dart';

/// A class representing a pokemon types
class DexTypes {
  /// Creates a type.
  DexTypes({
    required this.id,
    required this.name,
    required this.color,
    required this.matchup,
  });

  /// The ID of the type.
  final int id;

  /// The name of the type.
  final String name;

  /// The hexadecimal code of the type color.
  final String color;

  /// The type color as an opaque [Color], parsed from the `#RRGGBB` [color]
  /// code.
  Color get colors =>
      Color(int.parse(color.substring(1), radix: 16) + 0xFF000000);

  /// Damage multiplier of this attacking type against each defending type,
  /// indexed by type ID: 0, 0.5, 1 or 2. A type the catalog does not list
  /// takes normal damage (1).
  final List<double> matchup;

  /// Create a new `DexTypes` from json object.
  factory DexTypes.fromJson(Map<String, dynamic> json) => DexTypes(
    id: json['ID'] as int,
    name: json['name'] as String,
    color: json['color'] as String,
    matchup: [
      for (final value in json['matchup'] as List) (value as num).toDouble(),
    ],
  );

  /// A json representation of this object.
  Map<String, dynamic> toJson() => {
    'ID': id,
    'name': name,
    'color': color,
    'matchup': matchup,
  };
}
