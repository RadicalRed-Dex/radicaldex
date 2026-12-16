import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:radicaldex/services/api.dart';
import 'package:radicaldex/services/crash_reports.dart';
import 'package:radicaldex/services/frame_probe.dart';
import 'package:radicaldex/widgets/theme.dart';
import 'package:radicaldex/services/settings.dart';
import 'package:radicaldex/models/display_options.dart';
import 'package:radicaldex/widgets/save_import_tile.dart';

/// Settings page: imported save, Pokédex filters, Hardcore mode, optional trainers, trainer
/// page layout and crash reports.
class SettingsPage extends StatefulWidget {
  /// Creates the settings page. [pickSave] replaces the system file picker
  /// in tests.
  const SettingsPage({super.key, this.pickSave = pickSaveFile});

  /// Opens the file picker of the save import.
  final Future<PickedSaveFile?> Function() pickSave;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _checking = false;

  Future<void> _checkForUpdate() async {
    final messenger = ScaffoldMessenger.of(context);
    final api = Api();
    setState(() => _checking = true);
    final result = await api.checkForUpdate();
    if (!mounted) return;
    setState(() => _checking = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          CatalogUpdate.upToDate => 'The catalog is up to date.',
          CatalogUpdate.ready =>
            'A new catalog is ready. Restart the app to use it.',
          CatalogUpdate.applied => 'The catalog was downloaded.',
          CatalogUpdate.failed => 'Could not check for updates.',
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controlsTheme = CustomThemeData.darkControls(Theme.of(context));
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Theme(
        data: controlsTheme,
        child: ValueListenableBuilder(
          valueListenable: Settings.listenable([
            SettingKey.hardcore,
            SettingKey.minimalGrinding,
            SettingKey.showAllTrainers,
            SettingKey.trainerPageLayout,
            SettingKey.hideMega,
            SettingKey.hideAltForms,
            SettingKey.hideNotCaught,
            SettingKey.crashReports,
            SettingKey.importedSave,
            SettingKey.applySaveRandomizers,
            SettingKey.applySaveProgress,
          ]),
          builder: (context, settings, _) => ListView(
            children: [
              SaveImportTile(pick: widget.pickSave),
              const Divider(height: 33, indent: 16, endIndent: 16),
              SwitchListTile.adaptive(
                key: const ValueKey('hide-mega-setting'),
                title: const Text('Hide Mega Evolutions'),
                subtitle: const Text(
                  'Hide Mega Evolutions in the Pokédex list.',
                ),
                value: Settings.flag(SettingKey.hideMega),
                onChanged: (on) => Settings.setFlag(SettingKey.hideMega, on),
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('hide-alt-forms-setting'),
                title: const Text('Hide Alternate Forms'),
                subtitle: const Text(
                  'Hide other forms of the same Pokémon in the Pokédex list.',
                ),
                value: Settings.flag(SettingKey.hideAltForms),
                onChanged: (on) =>
                    Settings.setFlag(SettingKey.hideAltForms, on),
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('hide-not-caught-setting'),
                title: const Text('Hide not caught'),
                subtitle: const Text(
                  'Show the Pokémon you have not caught as silhouettes.',
                ),
                value: Settings.flag(SettingKey.hideNotCaught),
                onChanged: (on) =>
                    Settings.setFlag(SettingKey.hideNotCaught, on),
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('hardcore-setting'),
                title: const Text('Hardcore'),
                subtitle: Text(
                  Settings.flag(SettingKey.hardcore)
                      ? 'Hardcore mode'
                      : 'Default mode',
                ),
                value: Settings.flag(SettingKey.hardcore),
                onChanged: (enabled) {
                  FrameProbe.mark('mode', enabled ? 'hardcore' : 'default');
                  unawaited(Settings.setFlag(SettingKey.hardcore, enabled));
                },
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('minimal-grinding-setting'),
                title: const Text('Minimal Grinding'),
                subtitle: Text(
                  Settings.flag(SettingKey.hardcore)
                      ? 'Always on in Hardcore mode'
                      : 'Use the Minimal Grinding rules of the game.',
                ),
                value:
                    Settings.flag(SettingKey.hardcore) ||
                    Settings.flag(SettingKey.minimalGrinding),
                onChanged: Settings.flag(SettingKey.hardcore)
                    ? null
                    : (enabled) {
                        FrameProbe.mark(
                          'mode',
                          enabled ? 'minimal-grinding' : 'default',
                        );
                        unawaited(
                          Settings.setFlag(SettingKey.minimalGrinding, enabled),
                        );
                      },
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('show-all-trainers-setting'),
                title: const Text('Show all trainers'),
                subtitle: const Text(
                  'Include optional trainers with a dashed border.',
                ),
                value: Settings.flag(SettingKey.showAllTrainers),
                onChanged: (on) =>
                    Settings.setFlag(SettingKey.showAllTrainers, on),
              ),
              ListTile(
                key: const ValueKey('trainer-layout-setting'),
                title: const Text('Trainer page layout'),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<TrainerPageLayout>(
                      segments: const [
                        ButtonSegment(
                          value: TrainerPageLayout.list,
                          label: Text('List'),
                        ),
                        ButtonSegment(
                          value: TrainerPageLayout.compact,
                          label: Text('Compact'),
                        ),
                      ],
                      selected: {Settings.trainerPageLayout},
                      onSelectionChanged: (value) =>
                          Settings.setTrainerPageLayout(value.single),
                    ),
                  ),
                ),
              ),
              SwitchListTile.adaptive(
                key: const ValueKey('crash-reports-setting'),
                title: const Text('Send crash reports'),
                subtitle: const Text(
                  'Send error reports, without personal data, to help '
                  'fix bugs.',
                ),
                value: Settings.crashReportsEnabled,
                onChanged: (enabled) async {
                  await Settings.setFlag(SettingKey.crashReports, enabled);
                  if (enabled) {
                    await CrashReports.start(enabled: true);
                  } else {
                    await CrashReports.stop();
                  }
                },
              ),
              ListTile(
                key: const ValueKey('catalog-update-setting'),
                title: const Text('Check for catalog updates'),
                subtitle: Text(
                  _checking
                      ? 'Checking…'
                      : 'Download the latest Radical Red data.',
                ),
                trailing: _checking
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                onTap: _checking ? null : _checkForUpdate,
              ),
              ListTile(
                key: const ValueKey('licenses-setting'),
                title: const Text('Open source licenses'),
                subtitle: const Text(
                  'Fonts, icons and libraries used by the app.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(context.push('/settings/licenses')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Flutter's license page in the dark theme of the settings: on its own, the
/// page uses the light card color of the app theme.
class AppLicensePage extends StatelessWidget {
  /// Creates the license page.
  const AppLicensePage({super.key});

  @override
  Widget build(BuildContext context) => Theme(
    // The dark controls theme of the settings page: on its own, the page
    // uses the dark text of the app theme on the dark background below.
    data: CustomThemeData.darkControls(Theme.of(context)).copyWith(
      cardColor: CustomThemeData.blackColor,
      scaffoldBackgroundColor: CustomThemeData.blackColor,
      highlightColor: CustomThemeData.selectedControlColor,
    ),
    child: const LicensePage(
      applicationName: 'Radical Dex',
      applicationLegalese:
          'Unofficial fan app. Not affiliated with Nintendo, '
          'Game Freak, Creatures, The Pokémon Company or the '
          'Radical Red team.',
    ),
  );
}
