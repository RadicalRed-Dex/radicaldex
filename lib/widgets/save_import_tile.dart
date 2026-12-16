import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:radicaldex/screens/save_page.dart';
import 'package:radicaldex/services/catalog_store.dart';
import 'package:radicaldex/services/imported_save.dart';
import 'package:radicaldex/services/save_file.dart';
import 'package:radicaldex/services/save_progress.dart';

/// A file chosen by the user: its bytes and name.
typedef PickedSaveFile = ({Uint8List bytes, String name});

/// Opens the system file picker. Returns `null` when the user cancels.
Future<PickedSaveFile?> pickSaveFile() async {
  final file = await FilePicker.pickFile(dialogTitle: 'Choose a .sav file');
  if (file == null) return null;
  return (bytes: await file.readAsBytes(), name: file.name);
}

/// Settings tile that imports a save and shows what was read from it.
///
/// Rebuild it when [SettingKey.importedSave] changes.
class SaveImportTile extends StatefulWidget {
  /// Creates the tile. [pick] replaces the system picker in tests.
  const SaveImportTile({super.key, this.pick = pickSaveFile, this.open});

  /// Returns the chosen file, or `null` when the user cancels.
  final Future<PickedSaveFile?> Function() pick;

  /// Opens the save page. Defaults to the `/save` route.
  final VoidCallback? open;

  @override
  State<SaveImportTile> createState() => _SaveImportTileState();
}

class _SaveImportTileState extends State<SaveImportTile> {
  bool _busy = false;

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    String message;
    try {
      final file = await widget.pick();
      if (file == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final summary = await ImportedSave.import(file.bytes, file.name);
      message =
          'Save of ${summary.playerName} imported. Hardcore and Minimal '
          'Grinding now follow the save.';
    } on SaveFormatException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Could not read this file.';
    }
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// Whether the catalog in memory has the tables of the randomizers.
  /// An older catalog has none, so nothing is randomized.
  static bool get _catalogHasRandomizer =>
      CatalogStore().tryGetDexData()?.source.json['randomizer'] != null;

  @override
  Widget build(BuildContext context) {
    final save = ImportedSave.load();
    final trailing = _busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : null;
    if (save == null) {
      return ListTile(
        key: const ValueKey('save-import-setting'),
        title: const Text('Import a save'),
        subtitle: const Text(
          'Read the name, modes and randomizers of a Radical Red 4.1 .sav '
          'file.',
        ),
        trailing: trailing ?? const Icon(Icons.upload_file),
        onTap: _busy ? null : _import,
      );
    }
    if (CatalogStore().tryGetDexData() case final data?) {
      // Decoded while the Settings page is read, the save page opens with
      // its sprites already drawn.
      precacheSaveImages(context, data, save);
    }
    final summary = save.summary;
    final open = widget.open ?? () => unawaited(context.push('/save'));
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final tile = Padding(
      key: const ValueKey('save-summary-setting'),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      summary.playerName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'ID ${summary.hexTrainerId} · '
                      'Badges: ${summary.badges.length}/8',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              if (trailing != null)
                trailing
              else ...[
                IconButton(
                  key: const ValueKey('save-reimport'),
                  tooltip: 'Import another save',
                  icon: const Icon(Icons.upload_file),
                  onPressed: _import,
                ),
                IconButton(
                  key: const ValueKey('save-remove'),
                  tooltip: 'Remove the save',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => unawaited(ImportedSave.clear()),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _SaveTag(
                summary.minimalGrinding
                    ? '${summary.difficulty} · Minimal Grinding'
                    : summary.difficulty,
                icon: Icons.tune,
              ),
              if (summary.randomizers.isEmpty)
                const _SaveTag('No randomizer', icon: Icons.shuffle)
              else
                _SaveTag(
                  'Randomizers: ${summary.randomizers.join(', ')}',
                  icon: Icons.shuffle,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                key: const ValueKey('save-open'),
                onPressed: open,
                icon: const Icon(Icons.catching_pokemon),
                label: const Text('Open the save: party, boxes, bag'),
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        SwitchListTile.adaptive(
          key: const ValueKey('save-progress-setting'),
          title: const Text('Use the progress of the save'),
          subtitle: const Text(
            'Mark the Pokémon seen and caught in the Pokédex, and the '
            'defeated trainers.',
          ),
          value: SaveProgress.apply,
          onChanged: (enabled) => unawaited(SaveProgress.setApply(enabled)),
        ),
        if (summary.randomizers.isNotEmpty)
          SwitchListTile.adaptive(
            key: const ValueKey('save-randomizers-setting'),
            title: const Text('Apply the randomizers of the save'),
            subtitle: Text(
              _catalogHasRandomizer
                  ? 'Show the randomized abilities, level-up moves, trainer '
                        'teams and wild, gift and static Pokémon of this game.'
                  : 'The loaded catalog has no randomizer tables. Check for '
                        'a catalog update, then restart the app.',
            ),
            value: ImportedSave.applyRandomizers,
            onChanged: (enabled) =>
                unawaited(ImportedSave.setApplyRandomizers(enabled)),
          ),
      ],
    );
  }
}

/// A small rounded label of the save summary.
class _SaveTag extends StatelessWidget {
  const _SaveTag(this.label, {required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 5,
          children: [
            Icon(icon, size: 14, color: scheme.onSurfaceVariant),
            Flexible(
              child: Text(
                label,
                style: TextStyle(fontSize: 12, color: scheme.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
