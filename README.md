<p align="center">
  <img src="docs/img/icon.svg" width="96" alt="Radical Dex icon">
</p>

<h1 align="center">Radical Dex</h1>

<p align="center">
  An unofficial, offline-friendly companion app for the <b>Pokémon Radical Red 4.1</b> fan game.<br>
  Android · Open source · Free · No ads
</p>

<p align="center">
  <a href="../../releases/latest">Download the latest APK</a> ·
  <a href="PRIVACY.md">Privacy</a> ·
  <a href="#disclaimer">Disclaimer</a>
</p>

---

## What it does

**Look things up**
- Full Radical Red dex: stats by level cap, abilities (normal and hidden), evolutions, learnsets, locations
- Moves, abilities, items and natures, with search, filters and sorting
- Every area with its wild Pokémon, trainers, items and tutors
- Trainers in game order or by class, with their teams
- Extras: cheat codes, mystery gifts, Wonder Egg pools, raid dens, Battle Simulator, care packages

**Bring your own save (read-only)**
- Open your `.sav` file: the app never modifies it
- See your party, PC boxes, bag, money, Battle Points, Hall of Fame and progress
- Mark seen / caught Pokémon and defeated trainers across the catalog
- Randomizer runs: abilities, learnsets, wild, trainer, gift, egg and raid Pokémon are shown as randomized in *your* game


<p align="center">
  <img src="docs/screenshots/pokedex.jpg" width="160">
  <img src="docs/screenshots/pokemon.jpg" width="160">
  <img src="docs/screenshots/area.jpg" width="160">
  <img src="docs/screenshots/trainer.jpg" width="160">
  <img src="docs/screenshots/save.jpg" width="160">
</p>

## Install

1. Download `radicaldex-<version>.apk` from the [latest release](../../releases/latest).
2. Check the SHA-256 shown in the release notes (optional).
3. Open the file on your phone and allow the install from this source.

Requires Android 7.0 or later. The app is Android only.

## Your data

Your save file, your caught list and your settings stay on your device.
The app connects to the internet only to download the game catalog from GitHub
and, only if you turn the option on, to send anonymous crash reports.
Details in [PRIVACY.md](PRIVACY.md).

## Build from source

```sh
flutter pub get
dart run tool/build_release.dart apk        # or appbundle / ipa
```

The Dart code is obfuscated. Symbols are written to `build/symbols/<version>/`:
keep them for every published version to read crash stack traces.
Crash reporting is only built in when `--dart-define=SENTRY_DSN=<dsn>` is passed.

<details>
<summary>Version numbers (maintainers)</summary>

| Number | Where | Raise it when |
| --- | --- | --- |
| `schemaVersion` | `SCHEMA_VERSION` in the exporter's `config.py`, checked by `CatalogSource` | The layout of data.json or sprites.bin changes in a way older apps cannot read. Raise it in the exporter and the app together, and publish the app first. |
| `catalogVersion` | `CATALOG_VERSION` in the exporter's `config.py` | Before every catalog publication. The app refuses a catalog with a lower number, and `tool/sign_catalog.dart sign` refuses a number that does not rise. |
| `CatalogStore.catalogRevision` | `lib/services/catalog_store.dart` | The app reads the same data.json differently (import code or stored models), so that each device downloads the catalog again once. |
| `_format` | `lib/services/startup_page_cache.dart` | The layout of the startup page cache (`catalog.json.pages`) changes. Old files are then ignored and rebuilt. |

</details>

## Roadmap

- Wider Android device compatibility testing

Ideas and bugs: [open an issue](../../issues).

## Credits

- **Pokémon Radical Red** is made by soupercell and its team. Play it, it's great.
- Font: [Nunito](https://fonts.google.com/specimen/Nunito) (SIL Open Font License).
- Type symbols: [Original Pokémon Type Symbols](https://www.deviantart.com/adeptcharon/art/Original-Pokemon-Type-Symbols-941519958) by **AdeptCharon**, used with the author's permission. Not covered by the GPL-3.0 license.
- Some screens of the Pokémon pages are inspired by the design of **dataDex 3.2**, a great Pokédex app for the main games.

See [NOTICE.md](NOTICE.md) for the full list of third-party assets and their licenses.

## Disclaimer

Radical Dex is an unofficial, free, non-commercial fan project.
It is not affiliated with, endorsed, sponsored or approved by Nintendo,
Game Freak, Creatures Inc., The Pokémon Company, or the developers of Pokémon Radical Red.

Pokémon and Pokémon character names are trademarks of Nintendo, Creatures Inc. and Game Freak.
All game names, images and data remain the property of their respective owners and are
used here for reference only. No copyright or trademark infringement is intended.

This app does not include, distribute or link to any game ROM.
Rights holders can contact the maintainer through [an issue](../../issues) or
radicaldex.contact@gmail.com and the content in question will be removed promptly.

## License

Source code: [GPL-3.0](LICENSE). This license covers the app's own code only,
not the Pokémon or Radical Red names, images and data shown by the app.
