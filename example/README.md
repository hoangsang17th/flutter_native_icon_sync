# Icon switching demo

Run these commands from the example directory. Flutter creates the Android and iOS host projects. Keep the existing lib/main.dart and pubspec.yaml.

```sh
flutter create --platforms=android,ios --no-pub .
flutter pub get
dart run ../tool/example_assets.dart
dart run flutter_native_icon_sync generate -c native_icons.yaml --flavor prod
dart run flutter_native_icon_sync doctor -c native_icons.yaml --flavor prod
flutter run
```

Choose Navy and return to the home screen to check the icon. Choose Primary to restore it. To try the development variant, regenerate with --flavor dev and rebuild. Both configurations use the same native target, so this demo does not pass a flavor to flutter run.

The sample image script skips existing files in assets/icons and assets/images. Replace them with your own designs if desired.

```sh
dart run flutter_native_icon_sync clean --dry-run
dart run flutter_native_icon_sync clean
```

Cleanup preserves source images. Regenerate before running the demo again. See the [package README](../README.md) for scheduling and flavor options.
