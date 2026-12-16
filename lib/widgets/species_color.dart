import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_sprites.dart';

/// Returns the base color of a species card: the dominant color of its
/// [sprites], or [typeColor], the color of its first type, when it has none.
///
/// With [shiny], the dominant color of the shiny sprite is used when the
/// catalog has it.
Color speciesColor(
  DexSprites? sprites,
  Color typeColor, {
  bool shiny = false,
}) => sprites == null
    ? typeColor
    : Color(shiny ? sprites.shinyColor : sprites.color);

/// Shades of a species color.
extension ColorShade on Color {
  /// Returns this color with the HSL [lightness], from 0 (black) to 1
  /// (white).
  Color withLightness(double lightness) =>
      HSLColor.fromColor(this).withLightness(lightness).toColor();
}
