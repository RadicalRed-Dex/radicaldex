import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/widgets/move_tile.dart';

/// List of every move, with type and category filters.
class MoveDexPage extends StatefulWidget {
  /// Creates the move list.
  const MoveDexPage({
    this.search,
    this.type = -1,
    this.category = -1,
    super.key,
  });

  /// Search text from the search bar.
  final String? search;

  /// Type ID filter, or -1 for every type.
  final int type;

  /// Damage category filter, or -1 for every category.
  final int category;

  @override
  State<MoveDexPage> createState() => _MoveDexPageState();
}

class _MoveDexPageState extends State<MoveDexPage> {
  late final data = CatalogStore().getDexData();
  late final catalog = MoveCatalog.fromData(data);

  @override
  Widget build(BuildContext context) {
    final moves = catalog.search(
      name: widget.search,
      type: widget.type,
      categoryId: widget.category,
    );
    return Column(
      children: [
        MoveTableHeader(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(top: 4, bottom: 96),
            itemCount: moves.length,
            itemBuilder: (context, index) => MoveTile(
              key: ValueKey(moves[index].id),
              data: data,
              move: moves[index],
            ),
          ),
        ),
      ],
    );
  }
}
