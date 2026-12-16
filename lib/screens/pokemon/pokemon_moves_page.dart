import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/models/dex_species.dart';
import 'package:radicaldex/services/move_catalog.dart';
import 'package:radicaldex/widgets/move_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';

/// Moves tab of a species, with one table per learn method.
class PokemonMovesPage extends StatefulWidget {
  /// Creates the moves tab of [species].
  const PokemonMovesPage({
    required this.data,
    required this.species,
    required this.colors,
    required this.titleMaxLines,
    super.key,
  });

  /// The species shown.
  final DexSpecies species;

  /// The catalog.
  final DexData data;

  /// The five theme shades of the page, from darkest to lightest.
  final List<Color> colors;

  /// Maximum number of lines of the page title, used to size the header.
  final int titleMaxLines;

  @override
  State<PokemonMovesPage> createState() => _PokemonMovesPageState();
}

class _PokemonMovesPageState extends State<PokemonMovesPage> {
  MoveLearnMethod selected = MoveLearnMethod.level;

  String? get prefix => selected == MoveLearnMethod.level
      ? 'Level'
      : selected == MoveLearnMethod.tm
      ? '#'
      : null;

  Widget _controls() => Container(
    margin: const EdgeInsets.symmetric(vertical: 8),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      children: [
        Row(
          spacing: 8,
          children: [
            for (final method in MoveCatalog.ordinaryMethods)
              _methodButton(method),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            "How it's learned",
            style: TextStyle(
              color: CustomThemeData.darkWhiteColor,
              fontSize: 12,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _methodButton(MoveLearnMethod method) {
    final active = selected == method;
    final background = active ? widget.colors[3] : widget.colors[2];
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => selected = method),
          child: Container(
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.all(6),
            child: Text(
              method.label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: CustomThemeData.foregroundOnTint(background),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(PokemonMoveEntry entry) => MoveTile(
    data: widget.data,
    move: entry.move,
    prefix: entry.prefix,
    card: false,
    nameColor: widget.colors[3],
  );

  Widget _empty() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
    child: Text(
      'No information provided.',
      textAlign: TextAlign.center,
      style: TextStyle(color: CustomThemeData.darkWhiteColor),
    ),
  );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Settings.listenable(Settings.gameModeKeys),
    builder: (context, settings, _) {
      return _buildMoves(
        MoveCatalog.fromData(widget.data, mode: Settings.gameMode),
      );
    },
  );

  Widget _buildMoves(MoveCatalog catalog) {
    final entries = catalog.movesFor(widget.species, selected);
    final header = MoveTableHeader(
      prefix: prefix,
      color: widget.colors[1],
      textColor: widget.colors[3],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // In a short landscape viewport or with enlarged text, let the controls
          // scroll away so they cannot consume the Pokemon table's entire height.
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          if (constraints.maxHeight < 240 * textScale) {
            return CustomScrollView(
              key: ValueKey(('compact-pokemon-moves', selected)),
              slivers: [
                SliverToBoxAdapter(child: _controls()),
                PinnedHeaderSliver(child: header),
                if (entries.isEmpty)
                  SliverToBoxAdapter(child: _empty())
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => ColoredBox(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: _row(entries[index]),
                      ),
                      childCount: entries.length,
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 8)),
              ],
            );
          }
          return Column(
            children: [
              _controls(),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.hardEdge,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: Theme.of(context).scaffoldBackgroundColor,
                  ),
                  child: Column(
                    children: [
                      header,
                      Expanded(
                        child: entries.isEmpty
                            ? SingleChildScrollView(child: _empty())
                            : ListView.builder(
                                key: ValueKey(('pokemon-moves', selected)),
                                itemCount: entries.length,
                                itemBuilder: (context, index) =>
                                    _row(entries[index]),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
