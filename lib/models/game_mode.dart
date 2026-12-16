/// The difficulty mode chosen in the settings. Hardcore includes the Minimal
/// Grinding rules.
enum GameMode {
  /// No restriction.
  normal,

  /// Minimal Grinding rules only.
  minimalGrinding,

  /// Hardcore rules, which include Minimal Grinding.
  hardcore;

  /// Returns the mode of the two settings switches. Hardcore wins.
  factory GameMode.of({required bool hardcore, bool minimalGrinding = false}) =>
      hardcore
      ? GameMode.hardcore
      : minimalGrinding
      ? GameMode.minimalGrinding
      : GameMode.normal;

  /// Whether the Hardcore rules apply.
  bool get isHardcore => this == GameMode.hardcore;

  /// Whether the Minimal Grinding rules apply, including through Hardcore.
  bool get isMinimalGrinding => this != GameMode.normal;
}
