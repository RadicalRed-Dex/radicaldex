import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/area_chapter_header.dart';
import 'package:radicaldex/services/settings.dart';

/// List of every area, split into chapters by level cap.
class AreaDexPage extends StatelessWidget {
  /// Creates the area list.
  const AreaDexPage({this.search, this.data, this.prepared, super.key});

  /// Search text from the search bar.
  final String? search;

  /// Catalog to display. Defaults to the stored catalog.
  final DexData? data;

  /// Area list restored from the startup page cache, if any.
  final AreaList? prepared;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      Settings.listenable(Settings.gameModeKeys),
      if (data == null && CatalogStore().isCatalogLoaded)
        CatalogStore().catalogListenable,
    ]),
    builder: (context, _) => _list(context),
  );

  Widget _list(BuildContext context) {
    final watch = FrameProbe.enabled ? (Stopwatch()..start()) : null;
    final store = CatalogStore();
    final mode = Settings.gameMode;
    final full = data ?? store.tryGetDexData();
    final initial = prepared;
    final cached = initial?.mode == mode
        ? initial
        : full == null
        ? null
        : store.preparedAreas(full, mode);
    final AreaList list;
    if (cached != null) {
      list = cached;
    } else if (full != null) {
      list = AreaCatalog.fromData(full, mode: mode).areaList;
    } else {
      return const Center(child: CircularProgressIndicator());
    }
    final entries = list.search(search);
    if (watch != null) {
      FrameProbe.mark(
        'areaDex.list',
        'cached=${cached != null} rows=${entries.length} us=${watch.elapsedMicroseconds}',
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final chapter = entry.chapter;
        final previous = index == 0 ? null : entries[index - 1].chapter;
        return Column(
          key: ValueKey(('area-list-row', entry.id)),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (chapter != null && chapter.id != previous?.id)
              AreaChapterHeader(
                key: ValueKey(('area-chapter', chapter.id)),
                caps: list.caps,
                chapter: chapter,
                mode: list.mode,
              ),
            AreaTile(key: ValueKey(entry.id), entry: entry),
          ],
        );
      },
    );
  }
}
