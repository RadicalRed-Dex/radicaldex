import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/care_packages.dart';
import 'package:radicaldex/widgets/area_section_heading.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/item_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

/// Care Packages page: activation code and the items of each pickup.
class CarePackagesPage extends StatelessWidget {
  /// Creates the Care Packages page.
  const CarePackagesPage({
    required this.data,
    required this.search,
    required this.openCodes,
    this.onlyAreaId,
    super.key,
  });

  /// The catalog.
  final DexData data;

  /// Item name used to filter the pickups.
  final String search;

  /// Opens the cheat code page of the activation code.
  final VoidCallback openCodes;

  /// Area ID used to show a single pickup, if any.
  final String? onlyAreaId;

  @override
  Widget build(BuildContext context) {
    final catalog = CarePackageCatalog.read(data);
    if (catalog == null) {
      return Center(
        child: Text(
          'No Care Packages data available.',
          style: TextStyle(color: areaMutedTextColor(context)),
        ),
      );
    }
    final query = search.trim().toLowerCase();
    final results = <(CarePackagePickup, List<CarePackageItem>)>[];
    for (final pickup in catalog.pickups) {
      if (onlyAreaId != null && onlyAreaId != pickup.areaId) continue;
      final matchesPlace =
          pickup.areaName.toLowerCase().contains(query) ||
          pickup.instruction.toLowerCase().contains(query);
      final items = matchesPlace
          ? pickup.items
          : pickup.items
                .where((entry) => entry.item.name.toLowerCase().contains(query))
                .toList();
      if (items.isNotEmpty) results.add((pickup, items));
    }
    return ListView.builder(
      key: PageStorageKey(('care-packages', query.isNotEmpty)),
      padding: const EdgeInsets.only(bottom: 84),
      itemCount: results.isEmpty ? 2 : results.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return _activation(context, catalog);
        if (results.isEmpty) {
          return const AreaSectionHeading('No Care Packages found.');
        }
        final (pickup, items) = results[index - 1];
        return _pickup(
          context,
          pickup,
          items,
          searching: query.isNotEmpty || onlyAreaId != null,
        );
      },
    );
  }

  Widget _activation(BuildContext context, CarePackageCatalog catalog) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: areaCardColor(context),
            borderRadius: BorderRadius.circular(8),
            child: ListTile(
              title: Text(
                'Activate with ${catalog.code}',
                style: TextStyle(
                  color: areaTextColor(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                'Game console · ${catalog.activationPlace}',
                style: TextStyle(color: areaMutedTextColor(context)),
              ),
              trailing: Icon(
                Icons.chevron_right,
                color: areaMutedTextColor(context),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              onTap: openCodes,
            ),
          ),
          if (catalog.recoversEarlierPackages)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(
                'The console can also give some earlier packages.',
                style: TextStyle(
                  fontSize: 12,
                  color: areaMutedTextColor(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pickup(
    BuildContext context,
    CarePackagePickup pickup,
    List<CarePackageItem> items, {
    required bool searching,
  }) {
    final byCondition = <String?, List<CarePackageItem>>{};
    for (final item in items) {
      (byCondition[item.condition] ??= []).add(item);
    }
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ExpansionTile(
        key: PageStorageKey(('care-pickup', pickup.areaId, searching)),
        initiallyExpanded: searching,
        shape: shape,
        collapsedShape: shape,
        backgroundColor: areaCardColor(context),
        collapsedBackgroundColor: areaCardColor(context),
        textColor: areaTextColor(context),
        collapsedTextColor: areaTextColor(context),
        iconColor: areaMutedTextColor(context),
        collapsedIconColor: areaMutedTextColor(context),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          pickup.areaName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          pickup.instruction,
          style: TextStyle(fontSize: 12, color: areaMutedTextColor(context)),
        ),
        children: [
          for (final condition in [
            null,
            ...byCondition.keys.whereType<String>(),
          ])
            if (byCondition[condition] case final group?) ...[
              if (condition != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      condition,
                      style: TextStyle(
                        fontSize: 12,
                        color: CustomThemeData.darkWhiteColor,
                      ),
                    ),
                  ),
                ),
              for (final entry in group)
                ItemTile(
                  item: entry.item,
                  data: data,
                  compact: true,
                  quantity: entry.quantity,
                ),
            ],
        ],
      ),
    );
  }
}
