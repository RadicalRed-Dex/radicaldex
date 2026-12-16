import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/item_tile.dart';

/// List of every item.
class ItemDexPage extends StatefulWidget {
  /// Creates the item list.
  const ItemDexPage({this.search, super.key});

  /// Search text from the search bar.
  final String? search;

  @override
  State<ItemDexPage> createState() => _ItemDexPageState();
}

class _ItemDexPageState extends State<ItemDexPage> {
  late final CatalogStore store;
  late final List<DexItems> _items;
  late final DexData data;

  @override
  void initState() {
    super.initState();
    store = CatalogStore();
    data = store.getDexData();
    _items = data.catalogItems.toList();
    _items.sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  Widget build(BuildContext context) {
    final query = widget.search?.toLowerCase() ?? '';
    final showItems = query.isEmpty
        ? _items
        : _items
              .where((item) => item.name.toLowerCase().contains(query))
              .toList();

    return ListView.builder(
      itemCount: showItems.length,
      itemBuilder: (context, index) => ItemTile(
        key: ValueKey(showItems[index].id),
        item: showItems[index],
        data: data,
      ),
    );
  }
}
