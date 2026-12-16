import 'package:radicaldex/models/game_mode.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/services/acquisition_display.dart';
import 'package:radicaldex/widgets/labelled_row.dart';
import 'package:radicaldex/widgets/item_value_pill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderProxySliver;
import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/models/dex_areas.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/widgets/animated_image.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/widgets/pixel_snap.dart';

/// Opens the bottom sheet of [item], with its description and locations.
Future<void> showItemModal(
  BuildContext context, {
  required DexData data,
  required DexItems item,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    routeSettings: const RouteSettings(name: 'itemSheet'),
    builder: (_) => _ItemSheet(data: data, item: item),
  );
}

/// List tile of an item. Tapping it opens the item sheet.
class ItemTile extends StatefulWidget {
  /// Creates the tile of [item].
  const ItemTile({
    required this.item,
    required this.data,
    this.quantity,
    this.quantityText,
    this.compact = false,
    this.trailingQuantity = false,
    this.tintColor,
    this.valueText,
    this.probability,
    super.key,
  });

  /// The item shown.
  final DexItems item;

  /// The catalog.
  final DexData data;

  /// Quantity shown next to the name.
  final int? quantity;

  /// Quantity text used instead of [quantity], such as "×1 / ×3".
  final String? quantityText;

  /// Whether to use the dense layout.
  final bool compact;

  /// Whether the quantity is shown at the end of the tile as `×n`.
  final bool trailingQuantity;

  /// Color of the tile tint and border, if any.
  final Color? tintColor;

  /// Text of the value pill, such as a price.
  final String? valueText;

  /// Drop probability shown in the value pill, in percent.
  final int? probability;

  @override
  State<ItemTile> createState() => _ItemTileState();
}

class _ItemTileState extends State<ItemTile> {
  void showModal() =>
      showItemModal(context, data: widget.data, item: widget.item);

  @override
  Widget build(BuildContext context) {
    final trailingQuantity = widget.trailingQuantity;
    final quantity =
        widget.quantityText ??
        switch (widget.quantity) {
          final quantity? => trailingQuantity ? '×$quantity' : '${quantity}x',
          null => null,
        };
    final valueText = widget.valueText;
    final value = valueText == null
        ? null
        : ItemValuePill(text: valueText, probability: widget.probability);
    final spriteSize = trailingQuantity
        ? 32.0
        : widget.compact
        ? 36.0
        : 64.0;
    return PixelSnap(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: GestureDetector(
          onTap: () => showModal(),
          child: Container(
            decoration: BoxDecoration(
              color: widget.tintColor == null
                  ? CustomThemeData.blackColorShade1
                  : Color.alphaBlend(
                      widget.tintColor!.withValues(alpha: 0.09),
                      CustomThemeData.blackColorShade1,
                    ),
              border: widget.tintColor == null
                  ? trailingQuantity
                        ? Border.all(color: CustomThemeData.tileBorderColor)
                        : null
                  : Border.all(
                      color: widget.tintColor!.withValues(alpha: 0.3),
                      width: 0.6,
                    ),
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(31),
                  offset: Offset(1, 1),
                  blurRadius: 0.25,
                  spreadRadius: 0.25,
                ),
              ],
            ),
            child: Padding(
              padding: trailingQuantity
                  ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                  : widget.compact
                  ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10)
                  : const EdgeInsets.fromLTRB(12, 12, 12, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Expanded(
                    flex: trailingQuantity ? 2 : 1,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          trailingQuantity || quantity == null
                              ? widget.item.name
                              : '$quantity ${widget.item.name}',
                          style: TextStyle(
                            color: Colors.white.withAlpha(223),
                            fontSize: trailingQuantity
                                ? 16
                                : widget.compact
                                ? 18
                                : 20,
                            fontWeight: trailingQuantity
                                ? FontWeight.w700
                                : null,
                          ),
                        ),
                        if (!widget.compact) ...[
                          const SizedBox(height: 8),
                          Text(
                            widget.item.description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: CustomThemeData.darkWhiteColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailingQuantity && quantity != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 104),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Text(
                            quantity,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: CustomThemeData.darkWhiteColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          ?value,
                        ],
                      ),
                    )
                  else
                    ?value,
                  SizedBox(
                    width: spriteSize,
                    height: widget.compact ? spriteSize : null,

                    child: Center(
                      child: widget.item.sprite.isNotEmpty
                          ? AnimatedImage(
                              size: spriteSize,
                              scale: 0.5,
                              spriteData: widget.item.sprite,
                            )
                          : SizedBox(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemSheet extends StatefulWidget {
  const _ItemSheet({required this.data, required this.item});
  final DexData data;
  final DexItems item;
  @override
  State<_ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends State<_ItemSheet> {
  late final _display = AcquisitionDisplay(widget.data);
  late final _purchasePrices = _display.itemPrices(widget.item.id);
  late final _basePrice = _display.basePrice(widget.item.id);

  @override
  Widget build(BuildContext context) => Settings.isOpen
      ? ValueListenableBuilder(
          valueListenable: Settings.listenable(Settings.gameModeKeys),
          builder: (context, box, _) => _buildItemModal(),
        )
      : _buildItemModal();
  Widget _buildItemModal() {
    final settingsOpen = Settings.isOpen;
    final mode = settingsOpen ? Settings.gameMode : GameMode.normal;
    final watch = FrameProbe.enabled ? (Stopwatch()..start()) : null;
    final catalog = AreaCatalog.fromData(widget.data, mode: mode);
    final cached =
        watch != null && catalog.hasCachedItemLocations(widget.item.id);
    final locations = catalog.itemLocations(widget.item.id);
    if (watch != null) {
      FrameProbe.mark(
        'itemSheet.lookup',
        'item=${widget.item.id} cached=$cached us=${watch.elapsedMicroseconds}',
      );
    }
    final rows = _sourceRows(locations);
    final prices = _purchasePrices.isNotEmpty ? _purchasePrices : [?_basePrice];
    return CustomModal.slivers(
      title: widget.item.name,
      subtitle: 'Item',
      leading: SizedBox(
        width: 56,

        child: Center(
          child: widget.item.sprite.isNotEmpty
              ? AnimatedImage(
                  size: 56,
                  scale: 0.4,
                  spriteData: widget.item.sprite,
                )
              : SizedBox(),
        ),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: CustomThemeData.blackColorShade2,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'IN-GAME TEXT',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: CustomThemeData.whiteColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8),
                        Text(
                          widget.item.description,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: CustomThemeData.darkWhiteColor,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (prices.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: CustomThemeData.blackColorShade2,
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 24,
                  runSpacing: 16,
                  children: [
                    for (final price in prices)
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            price.text,
                            style: TextStyle(
                              color: CustomThemeData.whiteColor,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _purchasePrices.isEmpty ? 'Base price' : 'Price',
                            style: TextStyle(
                              color: CustomThemeData.darkWhiteColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        DecoratedSliver(
          decoration: BoxDecoration(color: CustomThemeData.blackColorShade2),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'WHERE TO GET IT',
                        style: TextStyle(
                          color: CustomThemeData.whiteColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: ColoredBox(
                        color: CustomThemeData.greyColor,
                        child: SizedBox(width: double.infinity, height: 1),
                      ),
                    ),
                    if (rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 24,
                          horizontal: 16,
                        ),
                        child: Text(
                          'No information provided.',
                          style: TextStyle(
                            color: CustomThemeData.darkWhiteColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (rows.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: _measureRows(
                    SliverList.separated(
                      itemCount: rows.length,
                      itemBuilder: (_, index) => rows[index](),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget Function()> _sourceRows(
    Map<DexAreasType, List<DexAreaItem>> locations,
  ) {
    final held = locations[DexAreasType.onPokemon] ?? const <DexAreaItem>[];
    return [
      for (final (type, title) in const [
        (DexAreasType.itemStandard, 'Standard'),
        (DexAreasType.itemHidden, 'Hidden'),
        (DexAreasType.itemShop, 'Shop'),
        (DexAreasType.itemCheats, 'Cheats'),
      ])
        for (final entry in locations[type] ?? const <DexAreaItem>[])
          () => _buildLocationRow(
            entry.method == 'carePackage' && type == DexAreasType.itemCheats
                ? 'Care Package'
                : title,
            entry.areaName,
            path: _sourcePath(entry),
          ),
      if (held.isNotEmpty) ...[
        () => _sourceHeading('Held by Pokémon'),
        for (final entry in held)
          () {
            final species =
                entry.species ??
                widget.data.species.values
                    .where((species) => species.name == entry.areaName)
                    .firstOrNull
                    ?.id;
            return _buildLocationRow(
              '${entry.rate}%',
              entry.areaName,
              path: species == null ? null : '/pokemons/$species',
            );
          },
      ],
      if (_raidTypes.any((type) => locations[type]?.isNotEmpty ?? false))
        () => _sourceHeading('Raid Dens'),
      for (final (index, type) in _raidTypes.indexed)
        for (final entry in locations[type] ?? const <DexAreaItem>[])
          () => _raidLocation(entry, index + 1),
    ];
  }

  Widget _sourceHeading(String title) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Center(
      child: Text(
        title,
        style: TextStyle(
          color: CustomThemeData.darkWhiteColor,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
      ),
    ),
  );

  Widget _measureRows(Widget sliver) => FrameProbe.enabled
      ? _MeasuredItemSources(itemId: widget.item.id, child: sliver)
      : sliver;

  static const _raidTypes = [
    DexAreasType.raid1,
    DexAreasType.raid2,
    DexAreasType.raid3,
    DexAreasType.raid4,
    DexAreasType.raid5,
    DexAreasType.raid6,
  ];

  String? _sourcePath(DexAreaItem entry) {
    if (entry.code case final String code) return codePath(code);
    final source = widget.data.source;
    if (entry.currency == 'BP' &&
        entry.areaId == source.battleSimulator?['areaId']) {
      return battleSimulatorPath(rewards: true);
    }
    final care = source.carePackages;
    if (entry.method == 'carePackage' && care != null) {
      if (entry.areaId == care['activation']['areaId']) {
        return carePackagesPath();
      }
      if (jsonObjects(care['pickups'])
          .any((p) => p['areaId'] == entry.areaId)) {
        return carePackagesPath(areaId: entry.areaId, item: widget.item.name);
      }
    }
    return areaLocationPath(
      widget.data,
      id: entry.areaId,
      name: entry.areaName,
      section: entry.species == null ? AreaSection.items : AreaSection.pokemon,
    );
  }

  Widget _raidLocation(DexAreaItem entry, int stars) {
    final species = widget.data.species[entry.species];
    final path =
        raidLocationPath(
          widget.data,
          entry.areaId,
          entry.areaName,
          stars,
          speciesId: species?.id,
        ) ??
        _sourcePath(entry);
    return _buildLocationRow(
      '$stars-star',
      '${entry.areaName}${species == null ? '' : ' (${species.name})'}',
      suffix: '${entry.rate}%',
      path: path,
    );
  }

  Widget _buildLocationRow(
    String title,
    String area, {
    String? suffix,
    String? path,
  }) {
    final router = GoRouter.maybeOf(context);
    return LabelledRow.text(
      label: title,
      text: area,
      accent: CustomThemeData.greyColor,
      onAccent: CustomThemeData.whiteColor,
      trailingColor: CustomThemeData.darkWhiteColor,
      onTap: path != null && router != null ? () => router.push(path) : null,
      suffix: suffix,
      minHeight: 40,
    );
  }
}

class _MeasuredItemSources extends SingleChildRenderObjectWidget {
  const _MeasuredItemSources({required this.itemId, required super.child});
  final int itemId;

  @override
  _RenderMeasuredItemSources createRenderObject(BuildContext context) =>
      _RenderMeasuredItemSources(itemId);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasuredItemSources renderObject,
  ) {
    renderObject.itemId = itemId;
  }
}

class _RenderMeasuredItemSources extends RenderProxySliver {
  _RenderMeasuredItemSources(this.itemId);
  int itemId;

  @override
  void performLayout() {
    final watch = Stopwatch()..start();
    super.performLayout();
    FrameProbe.mark(
      'itemSheet.rows',
      'item=$itemId us=${watch.elapsedMicroseconds}',
    );
  }
}
