import 'dart:convert';
import 'dart:io';
import 'package:flutter_native_icon_sync/src/generator/config.dart';
import 'package:flutter_native_icon_sync/src/generator/native.dart';
import 'package:flutter_native_icon_sync/src/generator/plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

const source = '''
flutter_native_icon_sync:
  icons:
    Primary: logo.png
    Navy: logo.png
  images:
    Brand: logo.png
  adaptive_background: "#104050"
  flavors:
    dev:
      icons:
        Navy: dev.png
      schedule:
        - from: "2026-12-01"
          until: "2027-01-01"
          icon: Navy
      fallback: Primary
''';
const xml =
    '''<manifest xmlns:android="http://schemas.android.com/apk/res/android">
<application android:icon="@mipmap/original">
<activity android:name=".MainActivity" android:exported="true">
<intent-filter><action android:name="android.intent.action.MAIN"/><category android:name="android.intent.category.LAUNCHER"/></intent-filter>
</activity>
<receiver android:name=".Widget"/>
</application></manifest>''';
const pbx =
    'buildSettings = { ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon; };';

void main() {
  late Directory root;
  late Directory previous;

  void write(String file, String data) {
    File(file).parent.createSync(recursive: true);
    File(file).writeAsStringSync(data);
  }

  OutputPlan build([String? flavor]) {
    final recipe = Recipe.load('pubspec.yaml', flavor);
    final plan = OutputPlan();
    recipe.renderCode(plan);
    renderNative(recipe, plan);
    return plan;
  }

  setUp(() {
    previous = Directory.current;
    root = Directory.systemTemp.createTempSync('native_icons_test_');
    Directory.current = root;
    write('pubspec.yaml', source);
    write(manifest, xml);
    write(project, pbx);
    for (final name in ['logo.png', 'dev.png']) {
      final image = img.Image(width: 32, height: 32);
      img.fill(
        image,
        color: img.ColorRgb8(name == 'logo.png' ? 50 : 210, 20, 15),
      );
      File(name).writeAsBytesSync(img.encodePng(image));
    }
  });
  tearDown(() {
    Directory.current = previous;
    root.deleteSync(recursive: true);
  });

  test('generate, verify, rebuild, switch flavor and restore original app', () {
    final other = '$res/drawable-mdpi/keep.png';
    write(other, 'keep');
    final plan = build();
    expect(plan.apply(dryRun: true, clean: false), greaterThan(0));
    expect(File(ledger).existsSync(), isFalse);
    expect(File(manifest).readAsStringSync(), xml);
    plan.apply(dryRun: false, clean: false);
    expect(File(manifest).readAsStringSync(), contains('.NisNavy'));
    expect(
      File('$res/values/nis_background.xml').readAsStringSync(),
      contains('#104050'),
    );
    expect(
      File('$res/mipmap-anydpi-v26/nis_primary.xml').readAsStringSync(),
      contains('@color/nis_background'),
    );
    expect(File(manifest).readAsStringSync(), contains('.Widget'));
    expect(File(project).readAsStringSync(), contains('NisNavy'));
    expect(File('$res/mipmap-anydpi-v26/nis_primary.xml').existsSync(), isTrue);
    expect(
      img
          .decodePng(
            File('$res/mipmap-xxxhdpi/nis_primary.png').readAsBytesSync(),
          )!
          .width,
      192,
    );
    final ios = img.decodePng(
      File('$catalog/NisPrimary.appiconset/image@1.png').readAsBytesSync(),
    )!;
    expect(ios.width, 1024);
    expect(ios.hasAlpha, isFalse);
    expect(build().apply(dryRun: true, clean: false), 0);
    build('dev').apply(dryRun: false, clean: false, rebuild: true);
    final code = File(bindings).readAsStringSync();
    expect(code, contains("flavor = 'dev'"));
    expect(code, contains("DateTime.parse('2027-01-01')"));
    expect(
      img
          .decodePng(File('$res/mipmap-mdpi/nis_navy.png').readAsBytesSync())!
          .getPixel(1, 1)
          .r,
      210,
    );
    OutputPlan().apply(dryRun: false, clean: true);
    expect(File(manifest).readAsStringSync(), xml);
    expect(File(project).readAsStringSync(), pbx);
    expect(File(other).readAsStringSync(), 'keep');
    expect(File(ledger).existsSync(), isFalse);
    expect(File(bindings).existsSync(), isFalse);
    expect(Directory('$catalog/NisNavy.appiconset').existsSync(), isFalse);
    expect(OutputPlan().apply(dryRun: false, clean: true), 0);
  });

  test('reject malformed dates, undeclared icons, paths and flavors', () {
    expect(() => build('staging'), throwsFormatException);
    for (final invalid in [
      source.replaceAll('2026-12-01', '2026-02-31'),
      source.replaceAll('icon: Navy', 'icon: Other'),
      source.replaceAll('logo.png', '../logo.png'),
    ]) {
      write('pubspec.yaml', invalid);
      expect(() => build('dev'), throwsFormatException);
    }
    expect(File(manifest).readAsStringSync(), xml);
  });

  test('protect untracked and manually modified assets', () {
    write(
      'pubspec.yaml',
      'flutter_native_icon_sync:\n  platforms: [android]\n  images: {Brand: logo.png}',
    );
    const file = '$res/drawable-mdpi/nis_brand.png';
    write(file, 'original');
    expect(() => build(), throwsStateError);
    File(file).deleteSync();
    build().apply(dryRun: false, clean: false);
    write(file, 'manual edit');
    expect(() => OutputPlan(), throwsStateError);
    expect(File(file).readAsStringSync(), 'manual edit');
    expect(File(manifest).readAsStringSync(), xml);
  });

  test('refuse unrelated cleanup targets and symlinks', () {
    write(
      ledger,
      jsonEncode({
        'version': 1,
        'files': {'logo.png': 'x'},
        'originals': {},
      }),
    );
    expect(() => OutputPlan(), throwsFormatException);
    Link('link.png').createSync('logo.png');
    expect(() => local('link.png'), throwsFormatException);
  });
}
