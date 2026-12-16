import 'package:radicaldex/widgets/area_trade_tile.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/area_catalog.dart';
import 'package:radicaldex/services/area_trainers.dart';
import 'package:radicaldex/services/randomizer.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_section_heading.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/area_trainer_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';

/// Page of one area: its Pokémon, items, trainers and tutors, with sub-area
/// buttons for grouped areas.
class AreaPage extends StatefulWidget {
  /// Creates the page of the area at [areaIndex].
  const AreaPage({
    required this.areaIndex,
    this.data,
    this.initialSection,
    super.key,
  });

  /// Index of the area in [DexData.areas].
  final int areaIndex;

  /// Catalog to display. Defaults to the stored catalog.
  final DexData? data;

  /// Section shown when the page opens. Defaults to the first section with
  /// content.
  final AreaSection? initialSection;
  @override
  State<AreaPage> createState() => _AreaPageState();
}

class _AreaPageState extends State<AreaPage> {
  late DexData data;
  late AreaCatalog catalog;
  late AreaTrainerCatalog trainerCatalog;
  DexData? _boundData;
  late AreaSection? selected = widget.initialSection;
  int? _subAreaIndex;
  final _subAreaScroll = ScrollController();
  final _selectedSubAreaKey = GlobalKey();
  int? _shownSubAreaIndex;

  void _syncData() {
    final incoming =
        widget.data ?? CatalogStore().tryGetDexData() ?? _boundData;
    if (incoming == null) throw StateError('Area data is unavailable.');
    final mode = Settings.gameMode;
    final randomizer = SaveRandomizer.current(incoming);
    if (identical(incoming, _boundData) &&
        catalog.mode == mode &&
        trainerCatalog.randomizer?.signature == randomizer?.signature) {
      return;
    }
    _boundData = data = incoming;
    catalog = AreaCatalog.fromData(data, mode: mode);
    trainerCatalog = AreaTrainerCatalog(data, randomizer: randomizer);
  }

  @override
  void initState() {
    super.initState();
    _syncData();
  }

  @override
  void didUpdateWidget(covariant AreaPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.areaIndex != widget.areaIndex ||
        oldWidget.initialSection != widget.initialSection) {
      selected = widget.initialSection;
      _subAreaIndex = null;
    }
  }

  @override
  void dispose() {
    _subAreaScroll.dispose();
    super.dispose();
  }

  Widget _capMarker(Object key, int cap, int selectedCap) {
    final after = catalog.unlockAfter(cap);
    final color = cap > selectedCap
        ? CustomThemeData.progressionTextColor
        : areaTextColor(context);
    return Padding(
      key: ValueKey(key),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            after == null ? 'Progression requirement' : 'After $after',
            style: TextStyle(color: color, fontSize: 12),
          ),
          const SizedBox(height: 6),
          ColoredBox(color: color, child: const SizedBox(height: 1)),
        ],
      ),
    );
  }

  VoidCallback? _openRaid(AreaEntry entry, int? stars, {int? boss}) {
    final router = GoRouter.maybeOf(context);
    if (stars == null || router == null) return null;
    final path = raidLocationPath(
      data,
      entry.area.id,
      entry.area.name,
      stars,
      speciesId: boss,
    );
    return path == null ? null : () => router.push(path);
  }

  Widget _pokemonList(AreaEntry entry, int selectedCap, double width) {
    final categories = <(String, String?), List<AreaEncounterGroup>>{};
    for (final group in entry.pokemon) {
      (categories[(group.label, group.subtitle)] ??= []).add(group);
    }
    final rows = <WidgetBuilder>[];
    for (final category in categories.entries) {
      final onTap = _openRaid(entry, category.value.first.raidStars);
      rows.add(
        (_) => AreaSectionHeading(
          category.key.$1,
          subtitle: category.key.$2,
          onTap: onTap,
        ),
      );
      final groups = category.value
        ..sort((a, b) {
          final cap = a.cap.compareTo(b.cap);
          return cap != 0
              ? cap
              : (a.conditions.isEmpty ? 0 : 1).compareTo(
                  b.conditions.isEmpty ? 0 : 1,
                );
        });
      for (final group in groups) {
        if (group.conditions.isNotEmpty) {
          rows.add(
            (_) => _acquisitionConditions(
              group.conditions,
              group.cap,
              selectedCap,
            ),
          );
        } else if (group.usesProgression && entry.isLaterCap(group.cap)) {
          // Keep the marker key local to its row, as in the other sections.
          rows.add(
            (_) => Builder(
              builder: (_) => _capMarker(
                ('area-pokemon-cap', group.label, group.cap),
                group.cap,
                selectedCap,
              ),
            ),
          );
        }
        for (final encounter in group.encounters) {
          rows.add((_) => _encounterRow(encounter, width));
        }
        rows.add((_) => const SizedBox(height: 12));
      }
    }
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index](context),
    );
  }

  Widget _encounterRow(AreaEncounter encounter, double width) {
    final tile = encounter.requestedSpecies == null
        ? AreaPokemonTile(
            data: data,
            encounter: encounter,
            availableWidth: width,
          )
        : AreaTradeTile(data: data, encounter: encounter);
    if (encounter.notes.isEmpty) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Text(
            encounter.notes.join('\n'),
            style: TextStyle(
              color: CustomThemeData.darkWhiteColor,
              fontSize: 14,
            ),
          ),
        ),
        tile,
      ],
    );
  }

  List<Widget> _itemSlivers(AreaEntry entry, int selectedCap) {
    final categories = <String, List<AreaItemGroup>>{};
    for (final group in entry.items) {
      final category = group.label.startsWith('Raid Dens (')
          ? 'Raid Dens'
          : group.label;
      (categories[category] ??= []).add(group);
    }
    final slivers = <Widget>[];
    for (final category in categories.entries) {
      slivers.add(
        SliverToBoxAdapter(
          child: AreaSectionHeading(
            category.key,
            subtitle: _itemSubtitle(category.key),
          ),
        ),
      );
      int? previousCap;
      for (final group
          in (category.value.toList()..sort((a, b) {
            final cap = a.cap.compareTo(b.cap);
            return cap != 0
                ? cap
                : (a.conditions.isEmpty ? 0 : 1).compareTo(
                    b.conditions.isEmpty ? 0 : 1,
                  );
          }))) {
        if (group.conditions.isNotEmpty) {
          slivers.add(
            SliverToBoxAdapter(
              child: _acquisitionConditions(
                group.conditions,
                group.cap,
                selectedCap,
              ),
            ),
          );
        } else if (entry.isLaterCap(group.cap) && group.cap != previousCap) {
          slivers.add(
            SliverToBoxAdapter(
              child: _capMarker(
                ('area-item-cap', category.key, group.cap),
                group.cap,
                selectedCap,
              ),
            ),
          );
        }
        previousCap = group.cap;
        final locked = entry.isLaterCap(group.cap) && group.cap > selectedCap;
        if (group.bosses.isNotEmpty || group.label != category.key) {
          final details = [
            if (group.label != category.key) group.label,
            if (group.bosses.isNotEmpty)
              group.bosses.map((s) => s.name).join(', '),
          ].join(' · ');
          final onTap = _openRaid(
            entry,
            group.raidStars,
            boss: group.bosses.firstOrNull?.id,
          );
          slivers.add(
            SliverToBoxAdapter(
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    details,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: areaMutedTextColor(context),
                      fontSize: 12,
                      decoration: onTap == null
                          ? null
                          : TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        slivers.add(
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final e = group.items[index];
              return ItemTile(
                key: ValueKey((
                  data,
                  entry.index,
                  category.key,
                  group.cap,
                  index,
                  catalog.mode,
                )),
                item: e.item,
                quantity: e.probabilities.isEmpty ? e.quantity : null,
                quantityText: e.quantityText,
                compact: true,
                trailingQuantity: true,
                valueText: e.probabilities.isNotEmpty
                    ? e.probabilities.map((p) => '$p%').join(' / ')
                    : e.price?.text,
                probability: e.probabilities.isEmpty
                    ? null
                    : e.probabilities.first,
                tintColor: locked ? CustomThemeData.progressionColor : null,
                data: data,
              );
            }, childCount: group.items.length),
          ),
        );
      }
    }
    return slivers;
  }

  String? _itemSubtitle(String category) => const {
    'On ground': 'Pick up an item or interact with your surroundings...',
    'Hidden': 'Find an item hidden in the surroundings...',
    'Gift': 'Receive an item from a non-playable character...',
    'Battle Reward': 'Receive an item after winning a battle...',
    'Shop': 'Buy an item from a shop or exchange counter...',
    'Raid Dens': 'Possible item drops after completing a raid...',
  }[category];

  Widget _acquisitionConditions(
    List<String> conditions,
    int cap,
    int selectedCap,
  ) {
    final color = cap > selectedCap
        ? CustomThemeData.progressionTextColor
        : areaTextColor(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            conditions.join('\n'),
            style: TextStyle(
              fontFamilyFallback: const ['RadicalDexSymbols'],
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ColoredBox(color: color, child: const SizedBox(height: 1)),
        ],
      ),
    );
  }

  List<Widget> _tutorSlivers(AreaEntry entry, int selectedCap) {
    final groups = <(int, String), List<AreaTutorEntry>>{};
    for (final tutor in entry.tutors) {
      (groups[(tutor.cap, tutor.conditions.join('\n'))] ??= []).add(tutor);
    }
    return [
      PinnedHeaderSliver(child: const MoveTableHeader()),
      for (final rows in groups.values) ...[
        if (rows.first.conditions.isNotEmpty)
          SliverToBoxAdapter(
            child: _acquisitionConditions(
              rows.first.conditions,
              rows.first.cap,
              selectedCap,
            ),
          )
        else if (entry.isLaterCap(rows.first.cap))
          SliverToBoxAdapter(
            child: _capMarker(
              ('area-tutor-cap', rows.first.cap),
              rows.first.cap,
              selectedCap,
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => MoveTile(
                data: data,
                move: rows[index].move,
                tintColor:
                    entry.isLaterCap(rows.first.cap) &&
                        rows.first.cap > selectedCap
                    ? CustomThemeData.progressionColor
                    : null,
              ),
              childCount: rows.length,
            ),
          ),
        ),
      ],
    ];
  }

  List<Widget> _trainerSlivers(AreaEntry entry, int selectedCap) {
    final mode = Settings.gameMode;
    final groups = trainerCatalog.groupsForArea(entry.area, mode: mode);
    return [
      for (var i = 0; i < groups.length; i++) ...[
        if (groups[i].conditions.isNotEmpty || groups[i].conditionsIncomplete)
          SliverToBoxAdapter(
            child: _trainerConditions(groups[i], i, selectedCap),
          )
        else if (entry.isLaterCap(groups[i].cap))
          SliverToBoxAdapter(
            child: _capMarker(
              ('area-trainer-cap', groups[i].cap),
              groups[i].cap,
              selectedCap,
            ),
          )
        else if (i > 0 &&
            (groups[i - 1].conditions.isNotEmpty ||
                groups[i - 1].conditionsIncomplete))
          SliverToBoxAdapter(
            child: _trainerConditions(groups[i], i, selectedCap, reset: true),
          ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 12),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => AreaTrainerTile(
                key: ValueKey((
                  'area-trainer-battle',
                  groups[i].battles[index].id,
                  mode,
                )),
                data: data,
                battle: groups[i].battles[index],
                locked:
                    entry.isLaterCap(groups[i].cap) &&
                    groups[i].cap > selectedCap,
                onTap: () => context.push(
                  areaTrainerPath(
                    entry.index,
                    groups[i].battles[index].id,
                    mode,
                  ),
                ),
              ),
              childCount: groups[i].battles.length,
            ),
          ),
        ),
      ],
    ];
  }

  Widget _trainerConditions(
    AreaTrainerGroup group,
    int index,
    int selectedCap, {
    bool reset = false,
  }) {
    final color = group.cap > selectedCap
        ? CustomThemeData.progressionTextColor
        : areaTextColor(context);
    return Padding(
      key: ValueKey(('area-trainer-conditions', index)),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  group.conditions.isEmpty
                      ? reset
                            ? 'Other trainers'
                            : 'Other conditions may apply'
                      : group.conditions.join('\n'),
                  style: TextStyle(
                    fontFamilyFallback: const ['RadicalDexSymbols'],
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (group.conditionsIncomplete && group.conditions.isNotEmpty)
                Tooltip(
                  message: 'Other conditions may apply.',
                  child: Icon(Icons.info_outline, size: 15, color: color),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ColoredBox(color: color, child: const SizedBox(height: 1)),
        ],
      ),
    );
  }

  BoxDecoration _selectorDecoration(bool selected) => BoxDecoration(
    color: selected
        ? CustomThemeData.selectedControlColor
        : areaCardColor(context),
    border: Border.all(color: areaTextColor(context).withValues(alpha: 0.2)),
    borderRadius: BorderRadius.circular(8),
  );

  TextStyle _selectorTextStyle(bool selected) => TextStyle(
    color: selected ? areaTextColor(context) : areaMutedTextColor(context),
    fontSize: 14,
    fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
  );

  Widget _subAreas(
    AreaDestination destination,
    AreaEntry current,
  ) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Padding(
      key: const ValueKey('area-subzone-selector'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: areaMutedTextColor(context),
              ),
              const SizedBox(width: 6),
              Text(
                'Areas',
                style: TextStyle(color: areaTextColor(context), fontSize: 14),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: SingleChildScrollView(
                    controller: _subAreaScroll,
                    key: const ValueKey('area-subzone-scroll'),
                    primary: false,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < destination.areas.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Semantics(
                            button: true,
                            selected:
                                destination.areas[i].index == current.index,
                            child: GestureDetector(
                              key: ValueKey((
                                'area-subzone',
                                destination.areas[i].area.id,
                              )),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(
                                () =>
                                    _subAreaIndex = destination.areas[i].index,
                              ),
                              child: Container(
                                key: destination.areas[i].index == current.index
                                    ? _selectedSubAreaKey
                                    : null,
                                constraints: const BoxConstraints(minWidth: 56),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: _selectorDecoration(
                                  destination.areas[i].index == current.index,
                                ),
                                child: Text(
                                  destination.labelFor(destination.areas[i]),
                                  softWrap: false,
                                  style: _selectorTextStyle(
                                    destination.areas[i].index == current.index,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(
            height: 1,
            color: areaTextColor(context).withValues(alpha: 0.3),
          ),
        ],
      ),
    ),
  );

  Widget _buttons(List<AreaSection> sections, AreaSection current) =>
      ColoredBox(
        key: const ValueKey('area-section-buttons'),
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: IntrinsicHeight(
            child: Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in sections)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: current == section,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => selected = section),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          decoration: _selectorDecoration(current == section),
                          child: Text(
                            section.label,
                            textAlign: TextAlign.center,
                            style: _selectorTextStyle(current == section),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  List<Widget> _content(
    AreaEntry entry,
    AreaSection current,
    int selectedCap,
    double width,
  ) {
    return switch (current) {
      AreaSection.pokemon => [_pokemonList(entry, selectedCap, width)],
      AreaSection.items => _itemSlivers(entry, selectedCap),
      AreaSection.tutors => _tutorSlivers(entry, selectedCap),
      AreaSection.trainers => _trainerSlivers(entry, selectedCap),
    };
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        Settings.listenable(Settings.levelKeys),
        if (widget.data == null) CatalogStore().catalogListenable,
      ]),
      builder: (context, _) {
        _syncData();
        final destination = catalog.destinationForIndex(widget.areaIndex);
        var entry = destination == null
            ? catalog.entryForIndex(widget.areaIndex)
            : null;
        if (destination != null) {
          entry = destination.areas.first;
          final requested = _subAreaIndex ?? widget.areaIndex;
          final requestedId = requested >= 0 && requested < data.areas.length
              ? data.areas[requested].id
              : null;
          final targetId = destination.aliases[requestedId] ?? requestedId;
          for (final area in destination.areas) {
            if (area.index == requested || area.area.id == targetId) {
              entry = area;
            }
          }
        }
        final sections = entry?.sections ?? const <AreaSection>[];
        if (destination?.isGroup == true &&
            entry != null &&
            _shownSubAreaIndex != entry.index) {
          _shownSubAreaIndex = entry.index;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final button = _selectedSubAreaKey.currentContext;
            if (mounted && button != null) {
              Scrollable.ensureVisible(button, alignment: 0.5);
            }
          });
        }
        final current = selected != null && sections.contains(selected)
            ? selected
            : sections.isEmpty
            ? null
            : sections.first;
        final selectedCap = Settings.levelCap;
        final shownEntry = entry;
        return Scaffold(
          appBar: AppBar(
            centerTitle: true,
            toolbarHeight: math.max(
              kToolbarHeight,
              MediaQuery.textScalerOf(context).scale(20) * 2 + 16,
            ),
            title: Text(
              destination?.name ?? entry?.area.name ?? 'Area',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                // Both controls stay outside the vertical content viewport.
                if (destination != null && destination.isGroup && entry != null)
                  _subAreas(destination, entry),
                if (current != null) _buttons(sections, current),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => CustomScrollView(
                      key: ValueKey((
                        widget.areaIndex,
                        shownEntry?.index,
                        current,
                      )),
                      slivers: [
                        if (shownEntry != null && current != null)
                          ..._content(
                            shownEntry,
                            current,
                            selectedCap,
                            constraints.maxWidth,
                          )
                        else
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 24,
                              ),
                              child: Text(
                                'No information provided.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: areaTextColor(context)),
                              ),
                            ),
                          ),
                        const SliverToBoxAdapter(child: SizedBox(height: 16)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
