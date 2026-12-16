import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/svg.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/drawer_icons.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';

/// Navigation drawer of the home screen.
class CustomDrawer extends StatefulWidget {
  /// Creates the drawer with [category] selected.
  const CustomDrawer({
    required this.category,
    required this.onCategorySelected,
    super.key,
  });

  /// The selected category.
  final DexCategories category;

  /// Called when the user picks a category.
  final ValueChanged<DexCategories> onCategorySelected;

  @override
  State<CustomDrawer> createState() => _CustomDrawerState();
}

class _CustomDrawerState extends State<CustomDrawer> {
  late DexCategories currentCategory;
  late CatalogStore store;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    currentCategory = widget.category;
  }

  @override
  void didUpdateWidget(CustomDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category) {
      currentCategory = widget.category;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Padding(
        padding: const EdgeInsets.only(top: kToolbarHeight),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 8,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'RadicalDex',
                      style: TextStyle(
                        color: CustomThemeData.whiteColor,
                        fontSize: 32,
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: CatalogStore().catalogListenable,
                  builder: (context, data, _) {
                    final version = data?.source.romVersion;
                    if (version == null) return const SizedBox.shrink();
                    return Container(
                      key: const ValueKey('rom-version'),
                      decoration: BoxDecoration(
                        color: CustomThemeData.greyColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 2,
                            horizontal: 5,
                          ),
                          child: Text(
                            'v$version',
                            style: TextStyle(
                              color: CustomThemeData.whiteColor,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _buildListTile(
                    'Pokédex',
                    DexCategories.pokedex,
                    icon: SvgPicture.string(
                      _drawerPokeballSvg,
                      width: 18,
                      height: 18,
                      colorFilter: ColorFilter.mode(
                        CustomThemeData.darkWhiteColor,
                        BlendMode.srcIn,
                      ),
                      excludeFromSemantics: true,
                    ),
                  ),
                  _buildListTile(
                    'Items',
                    DexCategories.items,
                    icon: const DrawerIcon(DrawerGlyph.items),
                  ),
                  _buildListTile(
                    'Natures',
                    DexCategories.natures,
                    icon: const DrawerIcon(DrawerGlyph.natures),
                  ),
                  _buildListTile(
                    'Abilities',
                    DexCategories.abilities,
                    icon: const DrawerIcon(DrawerGlyph.abilities),
                  ),
                  _buildListTile(
                    'Moves',
                    DexCategories.moves,
                    icon: const DrawerIcon(DrawerGlyph.moves),
                  ),
                  _buildListTile(
                    'Areas',
                    DexCategories.areas,
                    icon: const Icon(Icons.map_outlined, size: 22),
                  ),
                  _buildListTile(
                    'Trainers',
                    DexCategories.trainers,
                    icon: const Icon(Icons.people_outline, size: 22),
                  ),
                  Divider(
                    color: CustomThemeData.greyColor,
                    thickness: 1,
                    indent: 16,
                    endIndent: 16,
                  ),
                  ExpansionTile(
                    key: const PageStorageKey('drawer-other'),
                    initiallyExpanded:
                        currentCategory == DexCategories.codes ||
                        currentCategory == DexCategories.wonderEggPools ||
                        currentCategory == DexCategories.raidDens ||
                        currentCategory == DexCategories.battleSimulator ||
                        currentCategory == DexCategories.carePackages,
                    leading: const DrawerIcon(DrawerGlyph.other),
                    title: const Text('Other'),
                    textColor: CustomThemeData.whiteColor,
                    collapsedTextColor: CustomThemeData.whiteColor,
                    iconColor: CustomThemeData.darkWhiteColor,
                    collapsedIconColor: CustomThemeData.darkWhiteColor,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    childrenPadding: const EdgeInsets.only(left: 16),
                    children: [
                      _buildListTile(
                        'Codes',
                        DexCategories.codes,
                        icon: const DrawerIcon(DrawerGlyph.codes),
                      ),
                      _buildListTile(
                        'Wonder Egg Pools',
                        DexCategories.wonderEggPools,
                        icon: const DrawerIcon(DrawerGlyph.eggs),
                      ),
                      _buildListTile(
                        'Raid Dens',
                        DexCategories.raidDens,
                        icon: const DrawerIcon(DrawerGlyph.raids),
                      ),
                      _buildListTile(
                        'Battle Simulator',
                        DexCategories.battleSimulator,
                        icon: const DrawerIcon(DrawerGlyph.simulator),
                      ),
                      _buildListTile(
                        'Care Packages',
                        DexCategories.carePackages,
                        icon: const DrawerIcon(DrawerGlyph.packages),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const _NonAffiliationNotice(),
          ],
        ),
      ),
    );
  }

  Widget _buildListTile(String title, DexCategories category, {Widget? icon}) {
    return ListTile(
      onTap: () async {
        await Settings.setLastCategory(category);
        if (!mounted) return;
        setState(() => currentCategory = category);
        widget.onCategorySelected(category);
        context.pop(category);
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minLeadingWidth: 24,
      leading: icon == null
          ? null
          : SizedBox(width: 24, child: Center(child: icon)),
      textColor: CustomThemeData.whiteColor,
      iconColor: CustomThemeData.darkWhiteColor,
      selected: currentCategory == category,
      selectedTileColor: Colors.white.withAlpha(25),
      selectedColor: CustomThemeData.whiteColor,
      title: Text(title),
    );
  }
}

/// Line always shown at the bottom of the drawer: the app is an unofficial
/// fan project, with no link to the owners of Pokémon or of Radical Red.
class _NonAffiliationNotice extends StatelessWidget {
  const _NonAffiliationNotice();

  /// Text of the notice.
  static const text =
      'Unofficial fan app. Not affiliated with Nintendo, Game Freak, '
      'Creatures, The Pokémon Company or the Radical Red team.';

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        key: const ValueKey('non-affiliation-notice'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: CustomThemeData.darkWhiteColor,
            fontSize: 11,
            height: 1.3,
          ),
        ),
      ),
    );
  }
}

const _drawerPokeballSvg = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
  <g fill="none" stroke="#000" stroke-width="2.1">
    <circle cx="12" cy="12" r="10.95"/>
    <path d="M1.05 12H8.6m6.8 0h7.55"/>
    <circle cx="12" cy="12" r="3.4"/>
  </g>
</svg>
''';
