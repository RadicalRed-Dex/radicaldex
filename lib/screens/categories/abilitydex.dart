import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/ability_tile.dart';

/// List of every ability.
class AbilityDexPage extends StatefulWidget {
  /// Creates the ability list.
  const AbilityDexPage({this.search, super.key});

  /// Search text from the search bar.
  final String? search;

  @override
  State<AbilityDexPage> createState() => _AbilityDexPageState();
}

class _AbilityDexPageState extends State<AbilityDexPage> {
  late final data = CatalogStore().getDexData();
  late final catalog = AbilityCatalog.fromData(data);

  @override
  Widget build(BuildContext context) {
    final abilities = catalog.search(widget.search);
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: abilities.length,
      itemBuilder: (context, index) => AbilityTile(
        key: ValueKey(abilities[index].key),
        entry: abilities[index],
        data: data,
      ),
    );
  }
}
