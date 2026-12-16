import 'package:radicaldex/models/availability.dart';
import 'package:radicaldex/models/catalog_rows.dart';
import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_items.dart';
import 'package:radicaldex/models/catalog_source.dart';
import 'package:radicaldex/services/acquisition_display.dart';

/// An item contained in a Care Package.
class CarePackageItem {
  /// Creates a Care Package item.
  const CarePackageItem(this.item, this.quantity, this.condition);

  /// The item.
  final DexItems item;

  /// Number of items.
  final int quantity;

  /// Mode restriction shown with the item, such as "Unavailable in Hardcore".
  final String? condition;
}

/// A place where a Care Package is picked up and its content.
class CarePackagePickup {
  /// Creates a Care Package pickup.
  const CarePackagePickup(
    this.areaId,
    this.areaName,
    this.instruction,
    this.items,
  );

  /// ID and name of the area, and where to pick up the package.
  final String areaId, areaName, instruction;

  /// Items in the package, sorted by name.
  final List<CarePackageItem> items;
}

/// Care Packages unlocked by the `SO2Toxic` code: activation and pickups.
class CarePackageCatalog {
  static const _view = ViewKey<CarePackageCatalog>('care packages');

  CarePackageCatalog._(DexData data, JsonMap row) {
    final catalog = data.source;
    final activation = jsonObject(row['activation']);
    code = activation['code'] as String;
    final activationArea = catalog.areas[activation['areaId']];
    activationPlace = activationArea?['name'] as String? ?? '';
    recoversEarlierPackages = activation['recoversEarlierPackages'] == true;
    final byArea = <String, List<CarePackageItem>>{};
    for (final source in catalog.acquisitions) {
      final item = data.items[source.itemId];
      final quantity = source.quantity;
      if (source.method != 'carePackage' || quantity == null || item == null) {
        continue;
      }
      final package = CarePackageItem(item, quantity, _condition(data, source));
      for (final areaId in source.areaIds) {
        // Catch-up gifts are represented in the activation instructions.
        if (areaId == activation['areaId']) continue;
        (byArea[areaId] ??= []).add(package);
      }
    }
    pickups = [
      for (final pickup in jsonObjects(row['pickups']))
        if (byArea[pickup['areaId']] case final items?)
          CarePackagePickup(
            pickup['areaId'] as String,
            catalog.areas[pickup['areaId']]!['name'] as String,
            pickup['instruction'] as String,
            items..sort((a, b) => a.item.name.compareTo(b.item.name)),
          ),
    ];
  }

  /// Returns the cached Care Package data of [data], or `null` when the catalog
  /// has none.
  static CarePackageCatalog? read(DexData data) {
    final row = data.source.carePackages;
    if (row == null) return null;
    return data.views.of(_view, () => CarePackageCatalog._(data, row));
  }

  /// The activation code and the name of the area where it is entered.
  late final String code, activationPlace;

  /// Whether entering the code late also gives the packages already passed.
  late final bool recoversEarlierPackages;

  /// Pickups in catalog order.
  late final List<CarePackagePickup> pickups;

  static String? _condition(DexData data, Acquisition source) {
    final alternatives = [
      for (final alternative in source.availability.alternatives)
        alternative.requirements,
    ];
    if (alternatives.isEmpty) return null;
    bool requires(List<Requirement> reqs, String setting, bool enabled) =>
        reqs.contains(SettingRequirement(setting, enabled: enabled));
    for (final (setting, label) in const [
      ('minimalGrinding', 'Unavailable in Minimal Grinding or Hardcore'),
      ('restrictedOrHardcore', 'Unavailable in Restricted or Hardcore'),
      ('hardcore', 'Unavailable in Hardcore'),
    ]) {
      if (alternatives.every((reqs) => requires(reqs, setting, false))) {
        return label;
      }
    }
    final hardcore = [
      for (final reqs in alternatives)
        if (requires(reqs, 'hardcore', true)) reqs,
    ];
    if (hardcore.isEmpty) return null;
    final exclusions = [
      for (final req in hardcore.first)
        if (req is PartyTypeRequirement &&
            !req.present &&
            hardcore.every(
              (branch) => branch.any(
                (r) =>
                    r is PartyTypeRequirement &&
                    r.typeId == req.typeId &&
                    !r.present,
              ),
            ))
          req,
    ];
    if (exclusions.isEmpty) return null;
    final labels = AcquisitionDisplay(data)
        .conditions(source, Alternative(requirements: exclusions));
    return labels.isEmpty ? null : 'Hardcore · ${labels.join(' · ')}';
  }
}
