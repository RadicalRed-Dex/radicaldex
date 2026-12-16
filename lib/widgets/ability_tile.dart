import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/ability_catalog.dart';
import 'package:radicaldex/widgets/ability_modal.dart';
import 'package:radicaldex/widgets/theme.dart';

/// List tile of an ability. Tapping it opens the [AbilityModal].
class AbilityTile extends StatelessWidget {
  /// Creates the tile of [entry].
  const AbilityTile({required this.entry, required this.data, super.key});

  /// The ability shown.
  final AbilityEntry entry;

  /// The catalog.
  final DexData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showAbilityModal(context, data: data, entry: entry),
        child: Container(
          decoration: BoxDecoration(
            color: CustomThemeData.blackColorShade1,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(31),
                offset: const Offset(1, 1),
                blurRadius: 0.25,
                spreadRadius: 0.25,
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.name,
                style: TextStyle(
                  color: Colors.white.withAlpha(223),
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                entry.description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: CustomThemeData.darkWhiteColor,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
