import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/widgets/load_failure.dart';

/// A detail route reached while the startup list is already available.
class CatalogContent extends StatefulWidget {
  /// Creates the route content built from the catalog by [content].
  const CatalogContent({required this.content, super.key});

  /// Builds the page once the catalog is available.
  final Widget Function(DexData) content;

  @override
  State<CatalogContent> createState() => _CatalogContentState();
}

class _CatalogContentState extends State<CatalogContent> {
  Api get _api => Api();

  late Future<DexData> _catalog = _api.getDataDex();

  @override
  Widget build(BuildContext context) {
    final cached = _api.store.tryGetDexData();
    if (cached != null) {
      return widget.content(cached);
    }
    return FutureBuilder<DexData>(
      future: _catalog,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.hasData) {
          return widget.content(snapshot.data!);
        }
        return Scaffold(
          appBar: AppBar(),
          body: snapshot.connectionState == ConnectionState.done
              ? LoadFailure(
                  message: 'Could not load the catalog.',
                  onRetry: () {
                    setState(() {
                      _catalog = _api.getDataDex();
                    });
                  },
                )
              : const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}
