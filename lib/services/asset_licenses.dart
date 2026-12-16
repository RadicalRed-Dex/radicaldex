import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Licenses of the third-party files bundled in the app's own assets, which
/// Flutter does not list by itself: the Nunito font, the Material Symbols
/// icon and AdeptCharon's type symbols. They are shown on the page opened by "Open source licenses".
class AssetLicenses {
  AssetLicenses._();

  static bool _registered = false;

  /// Adds the bundled licenses to [LicenseRegistry]. Safe to call twice.
  static void register() {
    if (_registered) return;
    _registered = true;
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const [
        'Nunito',
      ], await rootBundle.loadString('assets/licenses/nunito-ofl.txt'));
      yield LicenseEntryWithLineBreaks(
        const ['Material Symbols'],
        await rootBundle.loadString(
          'assets/licenses/material-symbols-apache-2.0.txt',
        ),
      );
      yield LicenseEntryWithLineBreaks(
        const ['Type symbols (AdeptCharon)'],
        await rootBundle.loadString(
          'assets/licenses/type-symbols-adeptcharon.txt',
        ),
      );
    });
  }
}
