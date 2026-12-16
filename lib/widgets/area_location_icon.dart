import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Icon that represents an area from its name: Pokémon Center, gym, cave, shop,
/// house, route, city or map.
class AreaLocationIcon extends StatelessWidget {
  /// Creates the icon of the area [name].
  const AreaLocationIcon({
    required this.name,
    required this.size,
    required this.color,
    super.key,
  });

  /// Area name the icon is chosen from.
  final String name;

  /// Icon size, in logical pixels.
  final double size;

  /// Icon color.
  final Color color;

  static final _pokemonCenter = RegExp(r'\bpoke(?:mon)?\s*cent(?:er|re)\b');
  static final _gymOrLeague = RegExp(r'\b(?:gym|league|elite (?:four|4))\b');
  static final _shop = RegExp(r'\b(?:mart|shop|store)\b|game corner exchange$');
  static final _cave = RegExp(
    r'''\b(?:cave|cavern|tunnel)\b|^(?:mt\.? (?:moon|ember)|seafoam islands|victory road|underground path)\b|\bmoltres['’] den$''',
  );
  static final _house = RegExp(r'\bhouse\b|^celadon city mansion\b');
  static final _route = RegExp(r'^route \d+(?: (?:north|south|east|west))?$');
  static final _city = RegExp(
    r'\b(?:city|town)$|^(?:cinnabar|one|two|three|four|five|six|seven) island$',
  );
  static const _namedRoutes = {
    'kindle road',
    'cape brink',
    'bond bridge',
    'three isle path',
  };

  static const _mountainSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M2 20.2 8.5 7.4 11 12l4.5-8 6.5 16.2H15v-3.4a1.5 1.5 0 0 0-1.5-1.5h-2.9a1.5 1.5 0 0 0-1.5 1.5v3.4Z"
        fill="none" stroke="#000" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

  static const _gymSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <path d="M12 3.7 19 8v7.2l-7 5.1-7-5.1V8Z M12 7.7l3.9 3.8-3.9 4-3.9-4Z"
        fill="none" stroke="#000" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

  @override
  Widget build(BuildContext context) {
    final label = name.trim().toLowerCase().replaceAll('é', 'e');
    final tint = ColorFilter.mode(color, BlendMode.srcIn);

    if (_pokemonCenter.hasMatch(label)) {
      final diameter = size * (16 / 19);
      return Center(
        widthFactor: 1,
        heightFactor: 1,
        child: SvgPicture.asset(
          'assets/pokeball.svg',
          width: diameter,
          height: diameter,
          colorFilter: tint,
          excludeFromSemantics: true,
        ),
      );
    }

    final shape = _gymOrLeague.hasMatch(label)
        ? _gymSvg
        : _cave.hasMatch(label)
        ? _mountainSvg
        : null;
    if (shape != null) {
      return Center(
        widthFactor: 1,
        heightFactor: 1,
        child: SvgPicture.string(
          shape,
          width: size,
          height: size,
          colorFilter: tint,
          excludeFromSemantics: true,
        ),
      );
    }

    final icon = switch (label) {
      _ when _shop.hasMatch(label) => Icons.storefront_outlined,
      _ when _house.hasMatch(label) => Icons.home_outlined,
      _ when _route.hasMatch(label) || _namedRoutes.contains(label) =>
        Icons.route_outlined,
      _ when _city.hasMatch(label) => Icons.maps_home_work_outlined,
      _ => Icons.map_outlined,
    };
    return Icon(icon, size: size, color: color);
  }
}
