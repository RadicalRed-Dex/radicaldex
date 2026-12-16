import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/theme.dart';

/// List of every nature and the stats it raises and lowers.
class NatureDexPage extends StatefulWidget {
  /// Creates the nature list.
  const NatureDexPage({this.search, super.key});

  /// Search text from the search bar.
  final String? search;

  @override
  State<NatureDexPage> createState() => _NatureDexPageState();
}

class _NatureDexPageState extends State<NatureDexPage> {
  late final CatalogStore store;
  late final List<int> _natureIds;
  late final DexData data;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    data = store.getDexData();
    _natureIds = List<int>.generate(data.natures.length, (id) => id);
    _natureIds.sort((a, b) => data.natures[a].compareTo(data.natures[b]));
  }

  @override
  Widget build(BuildContext context) {
    List<int> showNatures = _natureIds;

    showNatures = showNatures
        .where(
          (e) => widget.search != null
              ? data.natures[e].toLowerCase().contains(
                  widget.search!.toLowerCase(),
                )
              : true,
        )
        .toList();

    return ListView.builder(
      padding: EdgeInsets.only(top: 16, bottom: 96),
      itemCount: showNatures.length,
      itemBuilder: (context, index) => _buildNatureTile(
        key: Key(data.natures[showNatures[index]]),
        title: data.natures[showNatures[index]],
        stats: data.natureStatLabels(showNatures[index]),
      ),
    );
  }

  Widget _buildNatureTile({
    required Key key,
    required String title,
    required List<String> stats,
  }) {
    const statForeground = Color(0xffFAFAFA);
    return Padding(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SizedBox(
        height: 30,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Container(
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xffC33530),
                  borderRadius: BorderRadius.horizontal(
                    left: Radius.circular(8),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.keyboard_double_arrow_up, color: statForeground),
                    Expanded(
                      child: Text(
                        stats[0],
                        textAlign: TextAlign.center,
                        style: TextStyle(color: statForeground, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: Container(
                height: 30,
                decoration: BoxDecoration(
                  color: CustomThemeData.blackColorShade3,
                ),
                child: Center(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Container(
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xff166CB4),
                  borderRadius: BorderRadius.horizontal(
                    right: Radius.circular(8),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        stats[1],
                        textAlign: TextAlign.center,
                        style: TextStyle(color: statForeground, fontSize: 12),
                      ),
                    ),
                    Icon(
                      Icons.keyboard_double_arrow_down,
                      color: statForeground,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
