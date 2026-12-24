# Flutter Native Icon Sync

Sync Android and iOS launcher icons from Flutter assets, remove stale generated files, and switch icons at runtime. Audit older resources and review duplicate PNGs before cleanup. Use one YAML configuration for asset generation, typed Dart bindings, build flavors, and optional date-based changes.

[Example app](example/README.md) · [Example configuration](example/native_icons.yaml) · [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/hoangsang17th/flutter_native_icon_sync/issues)

| Goal | Use |
|---|---|
| Inspect and retire legacy icons | `audit`, `migrate`, and `prune` |
| Share images with native views | `images` |
| Set the default launcher icon | `icons.Primary` |
| Offer an icon picker | Add named icons and call `NativeIcon.iconNavy.apply()` |
| Use a seasonal icon | `schedule`, `fallback`, and `IconSchedule` |
| Customize a build | `flavors` and `--flavor` |
| Preview, validate, or remove outputs | `--dry-run`, `doctor`, and `clean` |

Runtime switching selects icons bundled with the installed app. Adding a new image requires a new build. Store listings, splash screens, and images displayed by Flutter are managed separately.

## Quick start

Use Dart 3.8.1 or later and Flutter 3.32 or later. Run commands from the Flutter application directory. Install the plugin as a regular dependency so the runtime channel is registered.

```sh
flutter pub add flutter_native_icon_sync
```

Add this top-level section to the app's `pubspec.yaml`. Provide two square icon images. The optional brand image can have any aspect ratio.

```yaml
flutter_native_icon_sync:
  icons:
    Primary: assets/icons/app.png
    Navy: assets/icons/navy.png
  images:
    Brand: assets/images/brand.png
```

For native images alone, omit `icons`. For launcher icons alone, omit `images`. Add the source files to `flutter.assets` only if Flutter also needs to load them at runtime.

```sh
dart run flutter_native_icon_sync generate --dry-run
dart run flutter_native_icon_sync generate
dart run flutter_native_icon_sync doctor
flutter run
```

Review the native configuration diff before committing. Generation writes the icon enum to `lib/generated/native_icons.g.dart`. From `lib/main.dart`, connect the following functions to your settings UI.

```dart
import 'package:flutter/services.dart';
import 'package:flutter_native_icon_sync/dynamic_app_icon.dart';
import 'generated/native_icons.g.dart';

Future<void> chooseIcon(NativeIcon icon) async {
  try {
    if (!await DynamicAppIcon.isSupported()) return;
    await icon.apply();
  } on PlatformException catch (error) {
    if (error.code == 'busy') return;
    rethrow; // Let the caller report the error in the UI.
  }
}

Future<void> selectNavy() => chooseIcon(NativeIcon.iconNavy);
Future<void> restoreDefault() => chooseIcon(NativeIcon.iconPrimary);
```

Rebuild the native app after installing the plugin or changing the asset configuration. Once installed, the app can switch between bundled icons without rebuilding.

## Audit and remove old icons

Changing the source path while keeping the same icon key updates the same native targets. Removing or renaming a key also removes its obsolete generated files on the next `generate` when the state file is intact. Keep stable keys for icons already shipped. Test upgrades with each alternate selected before retiring an Android alias.

### Inspect an existing project

```sh
dart run flutter_native_icon_sync audit --details
```

Run this read-only command from the app root, even before configuring the generator. It groups Android main-source-set mipmaps and drawables and top-level Runner app icon and image sets. Each row shows a file count and on-disk bytes, including asset metadata. These numbers do not predict installed size or release download savings. Matching pixels are reported after decoding PNGs to RGBA. Different densities, dark mode variants and separate resource names may intentionally share pixels.

| Status | Meaning |
|---|---|
| managed | Use the YAML recipe and generate to change these files. |
| referenced | A name occurs in source or in the original configuration restored by clean. |
| protected | Reserved names, drawables, image sets or unsupported formats. |
| review | No matching reference found. Inspect before removal. |

The text scan covers Android app sources, Runner sources and project settings, lib, local packages/*/{lib,android/src,ios/Classes}, pubspec.yaml and app Gradle files. Common names and comments can cause false positives. External dependencies, computed names, binary files, other targets and remote notification payloads can hide real uses. Review notification defaults, widgets, flavors and native lookups separately. Keep the state file with the generated outputs. Restore edited generated files or missing state from version control before cleanup.

### Import flutter_launcher_icons

```sh
dart run flutter_native_icon_sync migrate --dry-run
dart run flutter_native_icon_sync migrate
dart run flutter_native_icon_sync generate -c native_icons.migrated.yaml --dry-run
```

Migration reads flutter_launcher_icons.yaml first, then pubspec.yaml if the first file is absent. Pass `-c path/to/config.yaml` to select another input. It imports enabled Android/iOS platforms and a shared primary image, prints unsupported settings and creates a separate draft without overwriting existing files. Different platform images require manual configuration. Review adaptive icons, flavors, alternate names and activity settings. Merge the draft into the existing recipe or use the separate file consistently. Run generate after review. Migration leaves the old generator, native files and source images intact.

### Prune one reviewed resource group

```sh
dart run flutter_native_icon_sync prune --resource mipmap:old_logo --dry-run
dart run flutter_native_icon_sync prune --resource mipmap:old_logo
```

Use exact IDs from audit. Repeat `--resource` for additional groups such as `appiconset:OldLogo`. Only reviewed, unreferenced PNG mipmap groups and simple PNG app icon sets are eligible. Adaptive XML groups and reserved generator names are protected. Every selected group is validated before deletion. The command copies all selected files to a unique directory under `.native_icon_sync/backups/`, checks their hashes and prints the backup location. Keep backups out of version control and Flutter assets.

To undo a prune, copy the contents of the printed backup directory into the app root, preserving relative paths. For example, on macOS or Linux replace the placeholder below with the printed directory. Review existing files before overwriting them.

```sh
cp -Ri .native_icon_sync/backups/prune-XXXXXX/. .
```

Run audit again and test each flavor. The doctor command checks generated output drift separately.

## Configuration

Place the following section at the root of `pubspec.yaml` or in a separate file such as `native_icons.yaml`. For a separate file, add `-c native_icons.yaml` to both generate and doctor. All paths are relative to the app root, even when the configuration lives in a subdirectory.

```yaml
flutter_native_icon_sync:
  platforms: [android, ios]
  adaptive_background: "#10243C"
  icons:
    Primary: assets/icons/app.png
    Navy: assets/icons/navy.png
    Holiday: assets/icons/holiday.png
  images:
    Brand: assets/images/brand.png
    EmptyWallet: assets/images/empty_wallet.png
  schedule:
    - icon: Holiday
      from: "2026-12-20"
      until: "2027-01-02"
  fallback: Primary
  flavors:
    dev:
      icons:
        Primary: assets/icons/app_dev.png
      schedule: []
      fallback: Navy
    qa:
      icons:
        Primary: assets/icons/app_qa.png
      schedule: []
      fallback: null
    prod: {}
```

| Field | Behavior |
|---|---|
| `platforms` | Defaults to Android and iOS. Use `[android]` or `[ios]` for a single platform. |
| `icons` | Requires `Primary` when provided. Use square images, ideally 1024 × 1024 PNGs without rounded corners. Other entries become alternate icons. |
| `images` | Maps native resource names to still raster images. PNG, JPEG, and static WebP are suitable inputs. Rasterize SVGs first. |
| Names | Start with an uppercase ASCII letter, followed by letters, digits, or underscores. All image and icon names must be unique ignoring case. |
| `adaptive_background` | Quoted `#RRGGBB` color. Enables adaptive icons on Android API 26+. Also fills transparent iOS icon pixels. The default iOS fill is white. |
| `android_target` | Optional target activity name exactly as declared in the manifest, such as `.MainActivity`. Useful with a separate launcher activity. |
| `schedule` | Ordered local date ranges. The first matching rule wins. |
| `fallback` | Icon to use outside all date ranges. Omit it or set it to null to keep the current icon. |
| `flavors` | Overrides the base configuration. Maps such as icons and images merge by name. Lists such as schedule are replaced. |

The CLI validates selected inputs before writing files. It rejects invalid identifiers, dates, unknown flavors, animated images, non-square icons, absolute paths, parent traversal, and symbolic links in managed paths.

## Commands

Run each command after `dart run flutter_native_icon_sync`.

| Command | Result |
|---|---|
| `generate` | Create or update outputs and remove obsolete managed files. Skip unchanged writes. |
| `generate --dry-run` | Preview file changes without writing. |
| `generate --clean` | Validate inputs, remove previously managed resources, then rebuild them. |
| `clean --dry-run` | Preview files to delete and native configuration files to restore. |
| `clean` | Remove generated files and restore the original native configuration. Source images are not required. |
| `doctor` | Compare the current project with expected output without writing. Exit 0 for a match, 2 for pending changes, or 1 for errors and conflicts. |
| `--help` | List CLI options. |

### Build flavors and CI

```sh
dart run flutter_native_icon_sync generate -c native_icons.yaml --flavor dev
dart run flutter_native_icon_sync doctor -c native_icons.yaml --flavor dev
flutter run --flavor dev -t lib/main_dev.dart
```

The generator selects images, rules, and the `NativeIcon.flavor` constant. It does not create Gradle product flavors or Xcode schemes. Apps that use Dart entry points alone can run `flutter run -t lib/main_dev.dart`.

**One generated configuration is active per working directory.** Without a flavor, the CLI uses the base configuration and the name `base`. Use separate checkouts for parallel builds. Keep icon names consistent across flavors when shared Dart code references the same enum values.

```sh
set -e
flutter pub get
dart run flutter_native_icon_sync generate --flavor prod
dart run flutter_native_icon_sync doctor --flavor prod
flutter analyze
flutter test
flutter build appbundle --flavor prod -t lib/main_prod.dart
```

For a repository with committed outputs, run doctor before generation to detect missing updates. Doctor checks file consistency. Platform builds and device tests are still needed.

### Cleanup and recovery

The CLI stores output hashes and original copies of the native configuration files it changes in `.native_icon_sync/state.json`. If you commit generated files, commit the matching state file and configuration together. Review the state file before sharing it since it may contain the original Android manifest and Xcode project settings.

- Clean removes only managed outputs, including the generated Dart file. It preserves source images and unrelated native assets. Without a state file, clean has nothing to remove.
- If a managed file was edited manually, generation stops. Save the edits separately, restore the generated version from source control, run clean, then apply your changes to the original inputs and generate again.
- Before editing the manifest or Xcode project directly, clean first. If the state file is lost, restore it from the same revision as the outputs.
- Prefer `generate --clean` when the app imports generated Dart bindings. After a standalone clean, generate again before compiling.
- The tool attempts to roll back failed writes. Use source control for recovery after interruptions. Avoid concurrent writes in the same checkout.

## Runtime API

| API | Result |
|---|---|
| `NativeIcon.values` | Available choices for this build. |
| `NativeIcon.iconNavy.nativeName` | The generated native name `NisNavy`. The primary icon has a null native name. |
| `await NativeIcon.current()` | Active enum value, or null for an unrecognized native icon. |
| `await NativeIcon.iconPrimary.apply()` | Restore the original icon. |
| `NativeIcon.scheduled(DateTime(2026, 12, 25))` | Preview a rule without calling the platform. |
| `await NativeIcon.applySchedule()` | Return true after successfully requesting a different icon. Skip unsupported platforms, unmatched rules, and redundant requests. |
| `DynamicAppIcon.isMobile` | Platform check for showing mobile-only controls. |
| `await DynamicAppIcon.isSupported()` | Check platform support and native configuration. |

For manually configured native icons, call `DynamicAppIcon.setIcon('NisNavy')`, `DynamicAppIcon.current()`, and `DynamicAppIcon.reset()` directly. The generated enum catches misspelled icon names at compile time.

### Seasonal icons

The example selects Holiday from local midnight on December 20, 2026 up to, but excluding, January 2, 2027. The fallback restores Primary on January 2. With no fallback, the last selected icon remains active. Dates are explicit and do not repeat annually.

Automatic scheduling is opt-in. Import `package:flutter_native_icon_sync/icon_schedule.dart` and the generated enum, then add this code to a long-lived widget's State.

```dart
IconSchedule? _schedule;

@override
void initState() {
  super.initState();
  _schedule = IconSchedule(
    apply: () => NativeIcon.applySchedule(),
    onError: (error, stack) => debugPrint('Icon update failed: $error'),
  );
}

@override
void dispose() {
  _schedule?.dispose();
  super.dispose();
}
```

The listener checks after the first foreground frame, when the app resumes, and at local midnight while active. A terminated app must reopen before the rule can run. The OS may show a confirmation or delay a launcher update. To let a manual selection take priority, dispose the listener before calling `apply()` and persist the user's preference.

## Generated resources

| Source | Android | iOS |
|---|---|---|
| `icons.Primary` | `@mipmap/nis_primary` | `NisPrimary.appiconset` |
| `icons.Navy` | `@mipmap/nis_navy` | `NisNavy.appiconset` |
| `images.Brand` | `R.drawable.nis_brand` | `UIImage(named: "NisBrand")` |

Android icon sizes are 48, 72, 96, 144, and 192 pixels from mdpi to xxxhdpi. Adaptive icons also include a 108 dp canvas, 66 dp foreground content, and a background color resource. Use transparent foreground artwork and check launcher masks. For regular images, the source size represents xxxhdpi.

iOS uses `ios/Runner/Assets.xcassets`. Each app icon set contains one opaque universal 1024 × 1024 image. Regular images have 1x, 2x, and 3x variants, with the original representing 3x.

### Native project requirements

- Android expects one MAIN/LAUNCHER entry in `android/app/src/main/AndroidManifest.xml`. If several exist, mark one with `<meta-data android:name="com.finvoras.dynamicicon.name" android:value="default"/>`. Alternates use the same metadata key with their individual names. Preserve component names across upgrades.
- If MainActivity handles deep links or widgets, use a separate launcher activity and specify `android_target: .MainActivity`. Keep the target enabled and declare it before the aliases. The plugin changes only marked launcher entries. Android 13+ uses a batch update. Older versions enable the destination before disabling others.
- iOS expects a standard Runner project with `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;`. Review the diff for multi-target projects, custom catalogs, xcconfig overrides, or complex alternate icon lists. The plugin includes CocoaPods and Swift Package Manager integration. No App Group is required for icon switching.
- Use one generator at a time to manage launcher entries and app icon build settings.

## Troubleshooting

| Symptom | Check |
|---|---|
| Icon missing | Verify the selected flavor, run doctor, and install a fresh build. Hot reload cannot replace native resources. |
| `unknown_icon` | Check case and the Nis prefix. Prefer the generated enum. |
| `busy` | Wait for the current update to finish before requesting another. |
| `unsupported` | Check launcher metadata and alternate icons. A primary-only build has no alternate choices. |
| `launcher` | Check duplicate metadata, multiple enabled launchers, and platform error details. |
| `MissingPluginException` | Verify the regular dependency, run flutter pub get, and rebuild the native app. |
| `Edited since generation` | Save your changes and follow the recovery steps above. |
| `Unmanaged file already exists` | Choose a different logical name or move the conflicting file after reviewing it. |

Test fresh installs and upgrades with an alternate icon already selected. Try each icon, launch from the home screen, verify widgets and deep links, then restore the primary icon. Confirm that only one launcher icon is active.

## Migration and development

1. Replace the former `flutter_dynamic_app_icon` dependency with `flutter_native_icon_sync` and import `package:flutter_native_icon_sync/dynamic_app_icon.dart`. Remove any duplicate icon handlers from MainActivity or AppDelegate.
2. For projects that used `dart run flutter_native_icon_sync:sync`, migrate files into the new images and icons maps. The legacy command targets 0.1 configurations. Old output is not automatically claimed by the new generator.
3. Preview with `generate --dry-run`, review the changes, and generate. Switch string-based calls to the typed enum as needed. Update CocoaPods with `pod install` if required.

For local development, clone the repository and run `flutter pub get`, `dart analyze lib bin test tool example/lib`, and `flutter test`. See the [example instructions](example/README.md) to build a sample app.
