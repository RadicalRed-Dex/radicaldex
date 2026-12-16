import 'package:flutter/widgets.dart';
import 'package:flutter_svg/svg.dart';

/// Icons of the drawer categories.
enum DrawerGlyph {
  items,
  natures,
  abilities,
  moves,
  other,
  codes,
  eggs,
  raids,
  simulator,
  packages,
}

/// Outline icon of a drawer category, drawn from inline SVG paths.
class DrawerIcon extends StatelessWidget {
  /// Creates the icon of [glyph].
  const DrawerIcon(this.glyph, {super.key});

  /// The icon shown.
  final DrawerGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final drawing = switch (glyph) {
      DrawerGlyph.items =>
        '<path d="M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2'
            'M8 7H7a3 3 0 0 0-3 3v8a3 3 0 0 0 3 3h10a3 3 0 0 0 3-3v-8a3 3 0 0 0-3-3h-1'
            'M8 7h8M4 12h16m-9-1v4h2v-4"/>',
      DrawerGlyph.natures =>
        '<path d="M4 8c0-2.4 3.6-4 8-4s8 1.6 8 4v4c0 3.7-3.6 6.6-7.3 8.4a1.6 1.6 0 0 1-1.4 0'
            'C7.6 18.6 4 15.7 4 12V8zm3.5 2.5h1m7 0h1M9 14.5c.7 1.1 1.7 1.5 3 1.5s2.3-.4 3-1.5"/>',
      DrawerGlyph.abilities => '<path d="M11 3l2.5 6.5L20 12l-6.5 2.5L11 21l-2.5-6.5L2 12l6.5-2.5L11 3zM19 3v5m-2.5-2.5h5"/>',
      DrawerGlyph.moves =>
        '<path d="M9 11 4.5 6.5 3 3l3.5 1.5L11 9m3 3 3.5 3.5M12 14l3.5 3.5'
            'M13.5 19.5l6-6m-3 3 4 4M6.5 15.5l11-11L21 3l-1.5 3.5-11 11'
            'm-4-4 6 6m-3-3-4 4"/>',
      DrawerGlyph.other =>
        '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/>'
            '<rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
      DrawerGlyph.codes =>
        '<rect x="3" y="5" width="18" height="14" rx="2"/>'
            '<path d="m9 9-3 3 3 3m6-6 3 3-3 3m-2-6-2 6"/>',
      DrawerGlyph.eggs =>
        '<path d="M20 14a8 8 0 0 1-16 0c0-4.4 4.4-11 8-11s8 6.6 8 11z'
            'm-14.5-2 3.5 2 3-3 3 3 3.5-2"/>',
      DrawerGlyph.raids => '<path d="M12 2.5l7 5v9l-7 5-7-5v-9l7-5zm0 0v19m-7-14 7 4 7-4m-7 4-7 5m7-5 7 5"/>',
      DrawerGlyph.simulator => '<path d="M8 7h8a4 4 0 0 1 3.8 2.8l1.6 5.4a2 2 0 0 1-3.3 2l-2-1.7H8l-2 1.7a2 2 0 0 1-3.3-2l1.5-5.4A4 4 0 0 1 8 7zm0 3v4m-2-2h4m5.5 0h.1m2-1.5h.1"/>',
      DrawerGlyph.packages => '<path d="m3 8 9-5 9 5v8l-9 5-9-5V8zm0 0 9 5 9-5m-9 5v8M7.5 5.5l9 5V14"/>',
    };
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" '
      'fill="none" stroke="#fff" stroke-width="1.6" '
      'stroke-linecap="round" stroke-linejoin="round">$drawing</svg>',
      width: 22,
      height: 22,
      colorFilter: ColorFilter.mode(
        IconTheme.of(context).color ?? const Color(0xffffffff),
        BlendMode.srcIn,
      ),
      excludeFromSemantics: true,
    );
  }
}
