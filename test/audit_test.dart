import 'dart:io';
import 'package:flutter_native_icon_sync/src/generator/audit.dart';
import 'package:flutter_native_icon_sync/src/generator/config.dart';
import 'package:flutter_native_icon_sync/src/generator/plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  late Directory cwd, root;
  File file(String path) => File(path)..parent.createSync(recursive: true);
  File png(String path) =>
      file(path)
        ..writeAsBytesSync(img.encodePng(img.Image(width: 2, height: 2)));
  const old = '$res/mipmap-mdpi/old.png';
  setUp(() {
    cwd = Directory.current;
    root = Directory.systemTemp.createTempSync();
    Directory.current = root;
    file('pubspec.yaml').writeAsStringSync('name: demo');
  });
  tearDown(() {
    Directory.current = cwd;
    root.deleteSync(recursive: true);
  });

  test('find matching pixels, preview and back up every density', () {
    final a = png(old);
    final b = png('$res/mipmap-hdpi/old.png');
    final inventory = Inventory(OutputPlan());
    expect(inventory.duplicates.single, unorderedEquals([old, b.path]));
    expect(inventory.candidates, a.lengthSync() + b.lengthSync());
    inventory.prune(['mipmap:old'], true);
    expect(Directory('.native_icon_sync').existsSync(), false);
    inventory.prune(['mipmap:old'], false);
    expect(a.existsSync() || b.existsSync(), false);
    expect(
      Directory(
        '.native_icon_sync/backups',
      ).listSync(recursive: true).whereType<File>(),
      hasLength(2),
    );
  });
  test('protect local notifications, adaptive groups and managed files', () {
    png(old);
    file(
      'packages/core/lib/notifications.dart',
    ).writeAsStringSync("const icon='old';");
    png('$res/mipmap-hdpi/other.png');
    file(
      '$res/mipmap-anydpi-v26/other.xml',
    ).writeAsStringSync('<adaptive-icon/>');
    png('$res/mipmap-hdpi/nis_primary.png');
    final inventory = Inventory(OutputPlan());
    expect(inventory.blocked['mipmap:old'], 'referenced');
    expect(inventory.candidates, 0);
    expect(() => inventory.prune(['mipmap:old'], false), throwsFormatException);
  });
  test('restore configuration references protect legacy icons', () {
    png(old);
    file(manifest).writeAsStringSync('@mipmap/old');
    final plan = OutputPlan()..patch(manifest, 'new');
    plan.apply(dryRun: false, clean: false, rebuild: false);
    expect(Inventory(OutputPlan()).blocked['mipmap:old'], 'referenced');
  });
  test('only remove selected appiconsets and reject changed files', () {
    const path = '$catalog/Legacy.appiconset/icon.png';
    final icon = png(path);
    file('$catalog/Legacy.appiconset/Contents.json').writeAsStringSync('{}');
    png(old);
    final inventory = Inventory(OutputPlan());
    inventory.prune(['appiconset:Legacy'], false);
    expect(icon.parent.existsSync(), false);
    File(old).writeAsStringSync('changed');
    expect(() => inventory.prune(['mipmap:old'], false), throwsStateError);
    expect(File(old).readAsStringSync(), 'changed');
  });
  test('migration previews, creates a usable config and refuses overwrite', () {
    png('logo.png');
    file('flutter_launcher_icons.yaml').writeAsStringSync(
      'flutter_launcher_icons:\n  android: launcher_icon\n  image_path: logo.png',
    );
    migrate(null, true);
    expect(File(migrationFile).existsSync(), false);
    migrate(null, false);
    final recipe = Recipe.load(migrationFile, null);
    expect(recipe.platforms, ['android']);
    expect(recipe.icons['Primary'], 'logo.png');
    expect(() => migrate(null, false), throwsA(isA<FileSystemException>()));
  });
}
