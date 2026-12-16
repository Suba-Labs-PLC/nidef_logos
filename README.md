# nidef_logos

A Flutter package to use logos from [nidef.et](https://nidef.et/). Call sites follow [`flutter_any_logo`](https://pub.dev/packages/flutter_any_logo): a named logo, optionally inside a category, then `.image()`.

The artwork is the SVG catalog also published for the web as [`nidef-et-svg`](https://www.npmjs.com/package/nidef-et-svg). This package does not bundle those files. It pins one catalog release and loads each SVG when you draw it, the same way [`nidef_fonts`](https://pub.dev/packages/nidef_fonts) loads fonts.

Regenerate the pin with `dart run tool/update_catalog.dart`.

## Usage

```dart
import 'package:nidef_logos/nidef_logos.dart';

NidefLogos.abayBank.image(height: 48);

NidefLogos.finance.commercialBankOfEthiopia.image(height: 48);

NidefLogos.nidefLogoOnly.image(
  height: 48,
  theme: NidefLogoTheme.onDark,
);
```

`NidefLogos.get` and `NidefLogos.metadata` accept the display name, the slug, the SDK name, or the generated member name:

```dart
NidefLogos.get('Abay Bank').image(height: 32);
NidefLogos.get('abay-bank').image(height: 32);
```

`NidefLogos.logos` lists every mark. `NidefLogos.finance.values` lists one category. `NidefLogos.asMap()` is the generated member name to the logo record.

### Themes

Each logo has a `colour`, `mono`, and `onDark` slot. Omit `theme` to use the catalog default, which is the colour mark. Some mono and on-dark slots reuse the colour file until a distinct drawing is published. Those variants share one downloaded copy.

### Local copy

The first request for a file needs the network. After the response matches the catalog length and SHA-256, mobile and desktop keep it under the application support directory in `nidef_logos/`. The file name is the hash, so every variant that points at the same artwork uses that one file. Later launches read the cache and check the hash again before drawing.

The web target has no on-device file cache. A loaded logo still stays in memory until the page is reloaded. To paint without the network, bundle the SVG and turn fetching off.

An in-memory copy is kept for the session on every target, including tests and web.

### Bundle an asset

Put the file in an asset directory and list that directory in `pubspec.yaml`. Either of these names matches:

| Asset suffix | Variant |
| --- | --- |
| `abay-bank/primary-color.svg` | the `primary-color` variant |
| `abay-bank-primary-color.svg` | the same variant |

```yaml
flutter:
  assets:
    - assets/logos/
```

```dart
NidefLogos.config.allowRuntimeFetching = false;
```

With fetching off, a logo that is not in the asset bundle throws when you draw it.

### Wait for the first frame

`image()` starts the load. Wait when you want the mark on the first frame:

```dart
final logo = NidefLogos.ethiopianAirlines;
await logo.bytes();
```

`NidefLogos.pendingLogos()` completes when every load started so far has finished. `bytes()` returns the verified SVG.

### Rights

Trademarks stay with their owners. Nidef is an independent catalog and is not affiliated with or endorsed by those owners. Each `NidefLogo` carries `rightsNotice` and `usageGuidance` from the catalog. Use a mark to identify its owner, and do not imply endorsement.

## Update the catalog

```sh
dart run tool/update_catalog.dart
```

The command reads `https://nidef.et/api/v1/catalog`, checks the published SHA-256 of `logos.json`, and rewrites `lib/src/generated/`.
