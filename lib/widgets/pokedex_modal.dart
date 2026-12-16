import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/models/stat.dart';

/// The sort chosen in [PokedexModal].
typedef PokedexSort = ({SortOrder order, SortType type});

/// Bottom sheet that sets the Pokédex sort criterion and order. Pops a
/// [PokedexSort] when applied.
class PokedexModal extends StatefulWidget {
  /// Creates the sort sheet.
  const PokedexModal({super.key});

  @override
  State<PokedexModal> createState() => _PokedexModalState();
}

class _PokedexModalState extends State<PokedexModal> {
  late CatalogStore store;
  late SortType sortType;
  late SortOrder sortOrder;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    sortType = Settings.pokedexSortType;
    sortOrder = Settings.pokedexSortOrder;
  }

  @override
  Widget build(BuildContext context) {
    // The sheet takes the height of its content, so the Apply button is
    // always visible; it only scrolls when the screen is too short.
    return SafeArea(
      top: false,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: SingleChildScrollView(
          physics: ClampingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Sort by...',
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontWeight: FontWeight.w500,
                      fontSize: 19,
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildItem('ID (# / Number)', SortType.id),
                      _buildItem('Alphabet (A-Z)', SortType.alphabet),
                      _buildItem('Total', SortType.total),
                      _buildItem(Stat.hp.label, SortType.hp),
                      _buildItem(Stat.attack.label, SortType.attack),
                      _buildItem(Stat.defense.label, SortType.defense),
                      _buildItem(Stat.specialAttack.label, SortType.spAttack),
                      _buildItem(Stat.specialDefense.label, SortType.spDefense),
                      _buildItem(Stat.speed.label, SortType.speed),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Order',
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontWeight: FontWeight.w500,
                      fontSize: 19,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: _buildItemOrder('Ascending', SortOrder.ascending),
                    ),
                    Expanded(
                      child: _buildItemOrder(
                        'Descending',
                        SortOrder.descending,
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: FilledButton(
                    style: ButtonStyle(
                      shape: WidgetStateProperty.resolveWith<OutlinedBorder?>(
                        (states) => RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      backgroundColor: WidgetStateProperty.resolveWith<Color?>(
                        (states) => CustomThemeData.greyColor,
                      ),
                    ),
                    onPressed: () {
                      context.pop<PokedexSort>((
                        order: sortOrder,
                        type: sortType,
                      ));
                    },
                    child: Row(
                      children: [
                        SvgPicture.asset(
                          'assets/sort.svg',
                          width: 20,
                          colorFilter: ColorFilter.mode(
                            Colors.white,
                            BlendMode.srcATop,
                          ),
                        ),
                        Text('Apply'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItemOrder(String text, SortOrder type) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        setState(() {
          sortOrder = type;
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          spacing: 8,
          children: [
            if (sortOrder == type)
              Icon(Icons.radio_button_checked, color: CustomThemeData.greyColor)
            else
              Icon(Icons.radio_button_off, color: CustomThemeData.whiteColor),
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: CustomThemeData.whiteColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItem(String text, SortType type) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        setState(() {
          sortType = type;
        });
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          spacing: 8,
          children: [
            if (sortType == type)
              Icon(Icons.radio_button_checked, color: CustomThemeData.greyColor)
            else
              Icon(Icons.radio_button_off, color: CustomThemeData.whiteColor),
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: CustomThemeData.whiteColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
