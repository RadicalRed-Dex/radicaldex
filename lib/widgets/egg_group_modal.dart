import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/widgets/custom_modal.dart';
import 'package:radicaldex/widgets/pokemon_tile.dart';
import 'package:radicaldex/widgets/theme.dart';

/// ID of the Ditto egg group, which breeds with every other breeding group.
const dittoEggGroupId = 13;

/// ID of the Undiscovered egg group, whose species cannot breed.
const undiscoveredEggGroupId = 15;

/// Display name of the egg group [id]: the catalog name with a space before a
/// trailing number ("Water1" becomes "Water 1").
String eggGroupLabel(DexData data, int id) {
  final name = id >= 0 && id < data.eggGroups.length ? data.eggGroups[id] : '?';
  return name.replaceAllMapped(
    RegExp(r'([^\s\d])(\d+)$'),
    (match) => '${match[1]} ${match[2]}',
  );
}

/// Opens the sheet of the egg group [id].
Future<void> showEggGroupModal(
  BuildContext context, {
  required DexData data,
  required int id,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    routeSettings: const RouteSettings(name: 'eggGroupSheet'),
    builder: (_) => EggGroupModal(data: data, id: id),
  );
}

/// Bottom sheet of an egg group: how it breeds and the species in it.
class EggGroupModal extends StatelessWidget {
  /// Creates the sheet of the egg group [id].
  const EggGroupModal({required this.data, required this.id, super.key});

  /// The catalog.
  final DexData data;

  /// ID of the egg group shown.
  final int id;

  /// Species of the group, by National Dex number then species ID.
  List<DexSpecies> get species =>
      data.species.values.where((s) => s.eggGroup.contains(id)).toList()
        ..sort((a, b) {
          final order = a.dexID.compareTo(b.dexID);
          return order != 0 ? order : a.id.compareTo(b.id);
        });

  /// How the group breeds.
  String get description => switch (id) {
    undiscoveredEggGroupId =>
      'These Pokémon cannot breed, not even with Ditto.',
    dittoEggGroupId =>
      'Breeds with any Pokémon that can breed, whatever its egg group.',
    _ =>
      'Pokémon that share at least one egg group can breed together. '
          'They can also breed with Ditto.',
  };

  @override
  Widget build(BuildContext context) {
    final members = species;
    return CustomModal.slivers(
      title: eggGroupLabel(data, id),
      subtitle: 'Egg group',
      contentKey: id,
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              decoration: BoxDecoration(
                color: CustomThemeData.blackColorShade2,
                borderRadius: BorderRadius.circular(6),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'BREEDING',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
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
        ),
        SliverToBoxAdapter(
          child: ColoredBox(
            color: CustomThemeData.blackColorShade2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'POKÉMON IN THIS GROUP',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomThemeData.whiteColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Container(height: 1, color: CustomThemeData.greyColor),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => ColoredBox(
              key: ValueKey(members[index].id),
              color: CustomThemeData.blackColorShade2,
              child: DefaultTextStyle.merge(
                style: TextStyle(color: Colors.black.withValues(alpha: 0.5)),
                child: PokemonTile(
                  species: members[index],
                  sprites: data.sprites,
                  types: data.types,
                ),
              ),
            ),
            childCount: members.length,
          ),
        ),
        SliverToBoxAdapter(
          child: ColoredBox(
            color: CustomThemeData.blackColorShade2,
            child: const SizedBox(height: 16),
          ),
        ),
      ],
    );
  }
}
