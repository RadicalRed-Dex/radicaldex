import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/router/links.dart';
import 'package:radicaldex/models/dex_data.dart';
import 'package:radicaldex/services/code_catalog.dart';
import 'package:radicaldex/widgets/area_pokemon_tile.dart';
import 'package:radicaldex/widgets/area_tile.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/widgets/trainer_pokemon_card.dart';

/// Cheat codes page: TV cheats, monotype teams and Mystery Gifts.
class CodesPage extends StatelessWidget {
  /// Creates the codes page.
  const CodesPage({required this.data, this.code, super.key});

  /// The catalog.
  final DexData data;

  /// Code to highlight when the page opens, if any.
  final String? code;

  @override
  Widget build(BuildContext context) {
    final catalog = CodeCatalog(data);
    final cheats = catalog.cheats.where(
      (entry) => code == null || entry.code == code,
    );
    final teams = catalog.monotypeTeams.where(
      (entry) => code == null || entry.code == code,
    );
    final gifts = catalog.mysteryGifts.where(
      (entry) => code == null || entry.code == code,
    );
    return ListView(
      key: const PageStorageKey('codes-list'),
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        if (cheats.isNotEmpty)
          _heading(
            context,
            'Cheat Codes',
            'Use the console in your room. Redeem New Game+ codes via Mystery Gift at a Pokémon Center.',
          ),
        for (final cheat in cheats) _cheat(context, cheat),
        if (teams.isNotEmpty) ...[
          _heading(
            context,
            'Random Monotype Teams',
            'Available from the start of New Game+ at a Pokémon Center. Choose one type per save.',
          ),
          for (final team in teams) _monotype(team),
        ],
        if (gifts.isNotEmpty) ...[
          _heading(
            context,
            'Mystery Gifts',
            [
              'After entering the Hall of Fame, select Mystery Gift at a Pokémon Center.',
              if (catalog.caseSensitive) 'Case-sensitive.',
              if (catalog.giftsOncePerSave) 'One redemption per code per save.',
            ].join(' '),
          ),
          for (final gift in gifts)
            AreaPokemonTile(
              key: ValueKey(('mystery-gift', gift.code)),
              data: data,
              encounter: gift.encounter,
              footer: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final note in gift.encounter.notes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(note, style: _cardText()),
                    ),
                  _CopyCode(gift.code),
                ],
              ),
            ),
        ],
        if (code != null && cheats.isEmpty && teams.isEmpty && gifts.isEmpty)
          AreaPokemonTileFrame(
            baseColor: CustomThemeData.blackColorShade2,
            body: (_) => _CopyCode(code!),
          ),
      ],
    );
  }

  Widget _cheat(BuildContext context, CheatCode cheat) => AreaPokemonTileFrame(
    baseColor: CustomThemeData.blackColorShade2,
    body: (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CopyCode(cheat.code),
        const SizedBox(height: 7),
        Text(cheat.effect, style: _cardText()),
        if (cheat.code == data.source.carePackageCode)
          TextButton(
            onPressed: () => context.push(carePackagesPath()),
            style: TextButton.styleFrom(foregroundColor: Colors.black87),
            child: const Text(
              'View Care Packages',
              style: TextStyle(decoration: TextDecoration.underline),
            ),
          ),
        if (cheat.newGamePlus)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'New Game+',
              style: _cardText().copyWith(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    ),
  );

  Widget _monotype(MonotypeCode team) => AreaPokemonTileFrame(
    key: ValueKey(('monotype', team.type.id)),
    baseColor: team.type.colors,
    image: TrainerMoveTypeIcon(team.type.name, size: 38),
    body: (_) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          team.type.name,
          style: _cardText().copyWith(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${team.quantity} random Pokémon'
          '${team.level == null ? '' : ' · Lv. ${team.level}'}',
          style: _cardText(),
        ),
        const SizedBox(height: 8),
        _CopyCode(team.code),
      ],
    ),
  );

  TextStyle _cardText() =>
      TextStyle(fontSize: 13, color: Colors.black.withValues(alpha: 0.75));

  Widget _heading(BuildContext context, String title, String subtitle) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
        child: Column(
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: areaTextColor(context),
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: areaMutedTextColor(context),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
}

class _CopyCode extends StatelessWidget {
  const _CopyCode(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final color = areaTextColor(context);
    final border = BorderRadius.circular(8);
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      borderRadius: border,
      child: Tooltip(
        message: 'Copy $code',
        child: InkWell(
          borderRadius: border,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: code));
            if (context.mounted) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(const SnackBar(content: Text('Code copied')));
            }
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              child: Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: Text(
                      code,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(Icons.content_copy, size: 15, color: color),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
