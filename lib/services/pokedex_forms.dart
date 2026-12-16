import 'package:radicaldex/models/catalog_views.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';

/// Classification of a species in the Pokédex list, used by the "Hide Mega" and
/// "Hide Alternate Forms" settings.
enum PokedexForm { base, mega, alternate }

/// Classifies every species of a catalog as base form, Mega Evolution or
/// alternate form.
class PokedexForms {
  static const _view = ViewKey<PokedexForms>('pokedex forms');

  /// Creates a classification from an existing species ID to form map.
  PokedexForms.index(this._forms);

  PokedexForms._(DexData data) : _forms = {} {
    final families = <(int, String), List<DexSpecies>>{};
    for (final species in data.catalogSpecies) {
      final name = species.name.toLowerCase();
      if (_megaName.hasMatch(name) || name == 'necrozma-ultra') {
        _forms[species.id] = PokedexForm.mega;
        continue;
      }
      final parent = data.source.speciesRow(species.id)?['variantOfSpeciesId'];
      if (parent != species.id && data.species.containsKey(parent)) {
        _forms[species.id] = PokedexForm.alternate;
        continue;
      }
      if (species.dexID <= 0) continue;
      final family = name.split('-').first;
      (families[(species.dexID, family)] ??= []).add(species);
    }
    for (final group in families.values.where((group) => group.length > 1)) {
      // Some default forms are explicitly named (e.g. Aegislash-Shield).
      group.sort((a, b) {
        final nameA = a.name.contains('-');
        final nameB = b.name.contains('-');
        if (nameA != nameB) return nameA ? 1 : -1;
        return a.id.compareTo(b.id);
      });
      for (final alternate in group.skip(1)) {
        _forms[alternate.id] = PokedexForm.alternate;
      }
    }
  }

  static final _megaName = RegExp(r'(?:^|-)mega(?:-|$)');
  final Map<int, PokedexForm> _forms;

  /// Returns the cached classification of [data], building it on first use.
  factory PokedexForms.fromData(DexData data) =>
      data.views.of(_view, () => PokedexForms._(data));

  /// Returns the form of [speciesId]. Unknown species are base forms.
  PokedexForm of(int speciesId) => _forms[speciesId] ?? PokedexForm.base;
}
