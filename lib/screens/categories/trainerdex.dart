import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/trainer_dex.dart';
import 'package:radicaldex/widgets/area_chapter_header.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';
import 'package:radicaldex/services/settings.dart';

/// Trainer Dex: every trainer battle in game order, split into chapters by
/// level cap.
class TrainerDexPage extends StatefulWidget {
  /// Creates the Trainer Dex.
  const TrainerDexPage({this.data, this.search, this.prepared, super.key});

  /// Catalog to display. Defaults to the stored catalog.
  final DexData? data;

  /// Search text from the search bar.
  final String? search;

  /// Trainer list restored from the startup page cache, if any.
  final TrainerDexCatalog? prepared;
  @override
  State<TrainerDexPage> createState() => _TrainerDexPageState();
}

class _DexRow {
  const _DexRow(this.id, this.stageId, {this.entry});
  final String id;
  final int stageId;
  final TrainerDexEntry? entry;
}

class _TrainerDexPageState extends State<TrainerDexPage>
    with WidgetsBindingObserver {
  final _viewportKey = GlobalKey();
  Map<int, GlobalKey> _rowKeys = {};
  GlobalKey _centerKey = GlobalKey();
  ScrollController _scroll = ScrollController(keepScrollOffset: false);
  List<_DexRow> _rows = [];
  TrainerDexCatalog? _catalog;
  String? _configuration;
  int _anchor = 0, _generation = 0, _activeStage = 0;
  Timer? _saveTimer;
  bool _changing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  bool get _searching => (widget.search ?? '').trim().isNotEmpty;

  ({String anchor, double offset, int stage})? _visiblePosition() {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) return null;
    final visible = <({int index, double top})>[];
    for (final item in _rowKeys.entries) {
      if (item.key < 0 || item.key >= _rows.length) continue;
      final render = item.value.currentContext?.findRenderObject();
      if (render is! RenderBox || !render.hasSize || !render.attached) continue;
      final top = render.localToGlobal(Offset.zero, ancestor: viewport).dy;
      if (top < viewport.size.height && top + render.size.height > 0) {
        visible.add((index: item.key, top: top));
      }
    }
    if (visible.isEmpty) return null;
    visible.sort((a, b) => a.top.compareTo(b.top));
    final first = visible.first;
    final row = _rows[first.index];
    return (anchor: row.id, offset: -first.top, stage: row.stageId);
  }

  void _remember({bool updateStage = true}) {
    if (_searching || _changing || !mounted) return;
    final position = _visiblePosition();
    if (position == null) return;
    unawaited(
      Settings.setTrainerDexPosition(
        position.anchor,
        position.offset,
        stageId: position.stage,
      ),
    );
    if (updateStage && _activeStage != position.stage) {
      setState(() => _activeStage = position.stage);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _remember();
  }

  @override
  void deactivate() {
    _remember(updateStage: false);
    super.deactivate();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  void _positionAt(int index, {double offset = 0}) {
    final old = _scroll;
    _anchor = index;
    _activeStage = _rows[index].stageId;
    _scroll = ScrollController(
      initialScrollOffset: offset,
      keepScrollOffset: false,
    );
    _rowKeys = {};
    _centerKey = GlobalKey();
    _generation++;
    _changing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old.dispose();
      if (!mounted) return;
      _changing = false;
      _remember();
    });
  }

  void _sync(TrainerDexCatalog catalog, bool showAll) {
    final configuration =
        '${catalog.mode.name}:$showAll:${widget.search ?? ''}';
    if (identical(_catalog, catalog) && _configuration == configuration) return;
    final visible = _visiblePosition();
    final stored = Settings.trainerDexPosition;
    final wasSearching =
        _configuration != null &&
        _configuration!.split(':').skip(2).join(':').trim().isNotEmpty;
    if (!wasSearching && _searching && visible != null) {
      unawaited(
        Settings.setTrainerDexPosition(
          visible.anchor,
          visible.offset,
          stageId: visible.stage,
        ),
      );
    }
    final anchorId = wasSearching && !_searching
        ? stored.anchor
        : visible?.anchor ?? stored.anchor;
    final offset = wasSearching && !_searching
        ? stored.offset
        : visible?.offset ?? stored.offset;
    _catalog = catalog;
    _configuration = configuration;
    final entries = catalog.search(widget.search, showAll: showAll);
    if (FrameProbe.enabled) {
      FrameProbe.mark(
        'trainerDex.list',
        'prepared=${catalog.isPreview} rows=${entries.length}',
      );
    }
    final rows = <_DexRow>[];
    int? previousStage;
    for (final entry in entries) {
      if (entry.stageId != previousStage) {
        rows.add(_DexRow('chapter:${entry.stageId}', entry.stageId));
        previousStage = entry.stageId;
      }
      rows.add(_DexRow(entry.id, entry.stageId, entry: entry));
    }
    _rows = rows;
    if (rows.isEmpty) return;
    final index = _searching ? 0 : rows.indexWhere((r) => r.id == anchorId);
    final stage = visible?.stage ?? stored.stageId ?? 0;
    final fallback = rows.indexWhere((r) => r.id == 'chapter:$stage');
    _positionAt(
      index < 0 ? (fallback < 0 ? 0 : fallback) : index,
      offset: index < 0 || _searching ? 0 : offset,
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      Settings.listenable([
        ...Settings.gameModeKeys,
        SettingKey.showAllTrainers,
        SettingKey.importedSave,
        SettingKey.applySaveRandomizers,
      ]),
      if (widget.data == null && CatalogStore().isCatalogLoaded)
        CatalogStore().catalogListenable,
    ]),
    builder: (context, _) {
      final db = CatalogStore();
      final mode = Settings.gameMode;
      final data = widget.data ?? db.tryGetDexData();
      final prepared = widget.prepared;
      final canUsePreview =
          prepared?.mode == mode &&
          (data == null || SaveRandomizer.current(data)?.speciesPool == null);
      final ready = canUsePreview
          ? prepared
          : data == null
          ? null
          : db.preparedTrainerList(data, mode);
      final pending = ready == null && data != null
          ? db.prepareTrainerList(data, mode)
          : null;
      if (pending != null) _remember(updateStage: false);
      final showAll = Settings.flag(SettingKey.showAllTrainers);
      return FutureBuilder<TrainerDexCatalog?>(
        future: pending,
        builder: (context, snapshot) {
          if (ready != null) return _buildList(ready, showAll);
          if (data == null ||
              (pending != null &&
                  snapshot.connectionState != ConnectionState.done)) {
            return const Center(child: CircularProgressIndicator());
          }
          final catalog =
              (pending == null ? null : snapshot.data) ??
              TrainerDexCatalog.fromData(data, mode: mode);
          return _buildList(catalog, showAll);
        },
      );
    },
  );

  Widget _buildList(TrainerDexCatalog rows, bool showAll) {
    _sync(rows, showAll);
    if (_rows.isEmpty) {
      return Center(
        child: Text(
          'No trainers match your search.',
          style: TextStyle(color: areaMutedTextColor(context)),
        ),
      );
    }
    final chapters = {
      for (var i = 0; i < _rows.length; i++)
        if (_rows[i].entry == null) _rows[i].stageId: i,
    };
    return Row(
      children: [
        Expanded(
          child: SizedBox.expand(
            key: _viewportKey,
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (notification.depth != 0 || _changing) return false;
                if (notification is ScrollEndNotification) {
                  _saveTimer?.cancel();
                  _saveTimer = null;
                  _remember();
                } else if (notification is ScrollUpdateNotification) {
                  _saveTimer ??= Timer(const Duration(milliseconds: 250), () {
                    _saveTimer = null;
                    _remember();
                  });
                }
                return false;
              },
              // A center sliver gives exact index jumps with variable-height cards,
              // lazy construction and no estimate of off-screen row heights.
              child: CustomScrollView(
                key: ValueKey(('trainer-scroll', _generation)),
                controller: _scroll,
                center: _centerKey,
                scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                slivers: [
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _row(_anchor - 1 - index, rows),
                      childCount: _anchor,
                    ),
                  ),
                  SliverList(
                    key: _centerKey,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _row(_anchor + index, rows),
                      childCount: _rows.length - _anchor,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 96)),
                ],
              ),
            ),
          ),
        ),
        _chapterIndex(rows, chapters),
      ],
    );
  }

  Widget _row(int index, TrainerDexCatalog catalog) {
    final row = _rows[index];
    final entry = row.entry;
    return KeyedSubtree(
      key: _rowKeys.putIfAbsent(index, GlobalKey.new),
      child: entry == null
          ? AreaChapterHeader(
              caps: catalog.data.caps,
              chapter: catalog.chapters[row.stageId]!,
              mode: catalog.mode,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (entry.badge != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          entry.badge!,
                          style: TextStyle(
                            color: areaTextColor(context),
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Divider(height: 1, color: areaTextColor(context)),
                      ],
                    ),
                  ),
                AreaTrainerTile(
                  key: ValueKey(('trainer-dex-tile', entry.id)),
                  data: catalog.data,
                  battle: entry.battle,
                  areaName: entry.areaName,
                  conditions: entry.conditions
                      .where(
                        (condition) =>
                            condition.toLowerCase().contains('starter'),
                      )
                      .toList(growable: false),
                  dashed: entry.hiddenByDefault,
                  onTap: () {
                    _remember();
                    // A preview entry is opened once the full catalog is
                    // loaded: the route finds it there by its ID.
                    unawaited(
                      context.push(
                        trainerDexPath(entry.areaId, entry.id, catalog.mode),
                      ),
                    );
                  },
                ),
              ],
            ),
    );
  }

  Widget _chapterIndex(TrainerDexCatalog catalog, Map<int, int> chapters) =>
      SizedBox(
        width: 32,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final height = 26 * MediaQuery.textScalerOf(context).scale(11) / 11;
            final stages = chapters.keys.toList();
            final fits = stages.length * height <= constraints.maxHeight;
            Widget button(int stage) {
              final cap = catalog.data.caps.singleWhere((c) => c.id == stage);
              final level = catalog.mode.isHardcore
                  ? cap.hardcoreCap
                  : cap.normalCap;
              return SizedBox(
                height: height,
                child: Semantics(
                  button: true,
                  selected: _activeStage == stage,
                  label:
                      '${catalog.chapters[stage]!.cap.title}, level cap $level',
                  child: Tooltip(
                    message: catalog.chapters[stage]!.cap.title,
                    child: InkWell(
                      key: ValueKey(('trainer-chapter-index', stage)),
                      onTap: () =>
                          setState(() => _positionAt(chapters[stage]!)),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$level',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _activeStage == stage
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: _activeStage == stage
                                  ? areaTextColor(context)
                                  : areaMutedTextColor(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }

            final column = Column(
              mainAxisSize: MainAxisSize.min,
              children: [for (final stage in stages) button(stage)],
            );
            if (!fits) return SingleChildScrollView(child: column);
            return Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragUpdate: (details) {
                  final index = (details.localPosition.dy / height)
                      .floor()
                      .clamp(0, stages.length - 1)
                      .toInt();
                  final target = chapters[stages[index]]!;
                  if (_anchor != target) setState(() => _positionAt(target));
                },
                child: column,
              ),
            );
          },
        ),
      );
}
