import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/services/caught_pokemon.dart';

/// State of a widget that shows the caught mark and the shiny choice of one
/// species, kept in sync with [CaughtPokemon].
///
/// [isCaught] and [isShiny] are read when the state is created and again each
/// time the stored values change, wherever they are changed from.
mixin CaughtSpeciesState<T extends StatefulWidget> on State<T> {
  /// The species shown.
  int get speciesId;

  /// Whether the species is caught.
  late bool isCaught;

  /// Whether the species is shown shiny.
  late bool isShiny;

  int? _watchedId;
  Listenable? _watch;

  /// Called after [isCaught] or [isShiny] changed, inside `setState`.
  void caughtStateChanged() {}

  void _read() {
    isCaught = CaughtPokemon().isCaught(speciesId);
    isShiny = CaughtPokemon().isShiny(speciesId);
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      _read();
      caughtStateChanged();
    });
  }

  void _subscribe() {
    _watch?.removeListener(_changed);
    _watchedId = speciesId;
    _watch = CaughtPokemon().watch(speciesId)..addListener(_changed);
    _read();
  }

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_watchedId != speciesId) {
      _subscribe();
      caughtStateChanged();
    }
  }

  @override
  void dispose() {
    _watch?.removeListener(_changed);
    super.dispose();
  }

  /// Marks the species as caught, or removes the mark.
  void toggleCaught() =>
      unawaited(CaughtPokemon().setCaught(speciesId, !isCaught));

  /// Shows the species shiny or not.
  void toggleShiny() =>
      unawaited(CaughtPokemon().setShiny(speciesId, !isShiny));
}
