import 'dart:convert';
import 'package:image/image.dart' as img;
import 'package:xml/xml.dart';
import 'config.dart';
import 'plan.dart';

const _key = 'com.finvoras.dynamicicon.name';

void renderNative(Recipe recipe, OutputPlan plan) {
  final android = recipe.platforms.contains('android');
  final ios = recipe.platforms.contains('ios');
  if (android) plan.original(manifest);
  if (ios) plan.original(project);
  if (recipe.icons.isNotEmpty) {
    if (android) {
      _android(recipe, plan);
      if (recipe.background != null) {
        plan.add(
          '$res/values/nis_background.xml',
          utf8.encode(
            '<resources><color name="nis_background">${recipe.background}</color></resources>\n',
          ),
        );
      }
    }
    if (ios) _ios(recipe, plan);
  }
  for (final e in {...recipe.images, ...recipe.icons}.entries) {
    final path = e.value as String;
    plan.sources.add(path);
    final image = img.decodeImage(local(path).readAsBytesSync());
    if (image == null || image.numFrames > 1) {
      throw FormatException('Expected a still raster image: $path');
    }
    final icon = recipe.icons.containsKey(e.key);
    if (icon && image.width != image.height) {
      throw FormatException('Icon must be square: $path');
    }
    final name = resource(e.key);
    img.Image resize(int width) => img.copyResize(
      image,
      width: width,
      height: (image.height * width / image.width).round().clamp(1, 65535),
      interpolation: width < image.width
          ? img.Interpolation.average
          : img.Interpolation.linear,
    );
    if (android) {
      const densities = {
        'mdpi': 1.0,
        'hdpi': 1.5,
        'xhdpi': 2.0,
        'xxhdpi': 3.0,
        'xxxhdpi': 4.0,
      };
      for (final d in densities.entries) {
        final width = ((icon ? 48 : image.width / 4) * d.value).round().clamp(
          1,
          65535,
        );
        plan.add(
          '$res/${icon ? "mipmap" : "drawable"}-${d.key}/$name.png',
          img.encodePng(resize(width)),
        );
        if (icon && recipe.background != null) {
          final size = (108 * d.value).round();
          final canvas = img.Image(width: size, height: size, numChannels: 4);
          img.compositeImage(
            canvas,
            resize((66 * d.value).round()),
            center: true,
          );
          plan.add(
            '$res/drawable-${d.key}/${name}_fg.png',
            img.encodePng(canvas),
          );
        }
      }
      if (icon && recipe.background != null) {
        plan.add(
          '$res/mipmap-anydpi-v26/$name.xml',
          utf8.encode(
            '''<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
  <background android:drawable="@color/nis_background" />
  <foreground android:drawable="@drawable/${name}_fg" />
</adaptive-icon>
''',
          ),
        );
      }
    }
    if (ios) {
      final folder = '$catalog/Nis${e.key}.${icon ? "appiconset" : "imageset"}';
      final images = <JsonMap>[];
      for (final scale in icon ? [1] : [1, 2, 3]) {
        final filename = 'image@$scale.png';
        var output = resize(
          icon ? 1024 : (image.width * scale / 3).round().clamp(1, 65535),
        );
        if (icon) {
          final color = int.parse(
            (recipe.background ?? '#FFFFFF').substring(1),
            radix: 16,
          );
          final canvas = img.Image(width: 1024, height: 1024, numChannels: 3);
          img.fill(
            canvas,
            color: img.ColorRgb8(color >> 16, (color >> 8) & 255, color & 255),
          );
          output = img.compositeImage(canvas, output);
        }
        plan.add('$folder/$filename', img.encodePng(output));
        images.add({
          'idiom': 'universal',
          'filename': filename,
          if (icon) ...{
            'platform': 'ios',
            'size': '1024x1024',
          } else
            'scale': '${scale}x',
        });
      }
      plan.add(
        '$folder/Contents.json',
        utf8.encode(
          jsonEncode({
            'images': images,
            'info': {'author': 'xcode', 'version': 1},
          }),
        ),
      );
    }
  }
}

void _android(Recipe recipe, OutputPlan plan) {
  final doc = XmlDocument.parse(plan.original(manifest));
  final app = doc.findAllElements('application').single;
  final launchers = app.childElements
      .where(
        (element) =>
            ['activity', 'activity-alias'].contains(element.name.local) &&
            element
                .findElements('intent-filter')
                .any(
                  (filter) =>
                      filter
                          .findElements('action')
                          .any(
                            (a) =>
                                a.getAttribute('android:name') ==
                                'android.intent.action.MAIN',
                          ) &&
                      filter
                          .findElements('category')
                          .any(
                            (a) =>
                                a.getAttribute('android:name') ==
                                'android.intent.category.LAUNCHER',
                          ),
                ),
      )
      .toList();
  String? marker(XmlElement e) => e
      .findElements('meta-data')
      .where((m) => m.getAttribute('android:name') == _key)
      .firstOrNull
      ?.getAttribute('android:value');
  final primary = launchers.length == 1
      ? launchers.first
      : launchers.singleWhere(
          (e) => marker(e) == 'default',
          orElse: () => throw const FormatException(
            'Expected a single launcher or a marked default launcher',
          ),
        );
  final target =
      recipe.target ??
      primary.getAttribute('android:targetActivity') ??
      primary.getAttribute('android:name');
  if (target == null ||
      !app
          .findElements('activity')
          .any((e) => e.getAttribute('android:name') == target)) {
    throw FormatException('Missing android_target activity: $target');
  }
  void configure(XmlElement e, String name) {
    final icon = '@mipmap/${resource(name)}';
    e.setAttribute('android:icon', icon);
    if (e.getAttribute('android:roundIcon') != null) {
      e.setAttribute('android:roundIcon', icon);
    }
    final value = name == 'Primary' ? 'default' : 'Nis$name';
    if (marker(e) == null) {
      e.children.add(
        XmlDocument.parse(
          '<meta-data xmlns:android="http://schemas.android.com/apk/res/android" android:name="$_key" android:value="$value"/>',
        ).rootElement.copy(),
      );
    } else {
      e
          .findElements('meta-data')
          .singleWhere((m) => m.getAttribute('android:name') == _key)
          .setAttribute('android:value', value);
    }
  }

  app.setAttribute('android:icon', '@mipmap/nis_primary');
  if (app.getAttribute('android:roundIcon') != null) {
    app.setAttribute('android:roundIcon', '@mipmap/nis_primary');
  }
  configure(primary, 'Primary');
  for (final name in recipe.icons.keys.where((k) => k != 'Primary')) {
    final existing = launchers
        .where((e) => marker(e) == name || marker(e) == 'Nis$name')
        .toList();
    if (existing.isNotEmpty) {
      configure(existing.single, name);
      continue;
    }
    final alias = '.Nis$name';
    if (app.childElements.any((e) => e.getAttribute('android:name') == alias)) {
      throw FormatException('Component already exists: $alias');
    }
    final element = XmlDocument.parse(
      '''<activity-alias xmlns:android="http://schemas.android.com/apk/res/android" android:name="$alias" android:enabled="false" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity-alias>''',
    ).rootElement.copy();
    element.setAttribute('android:targetActivity', target);
    configure(element, name);
    app.children.addAll([XmlText('\n        '), element, XmlText('\n    ')]);
  }
  plan.patch(manifest, doc.toXmlString());
}

void _ios(Recipe recipe, OutputPlan plan) {
  final text = plan.original(project);
  final names = recipe.icons.keys
      .where((k) => k != 'Primary')
      .map((k) => 'Nis$k')
      .join(' ');
  final appIcon = RegExp(
    r'ASSETCATALOG_COMPILER_APPICON_NAME\s*=\s*"?AppIcon"?\s*;',
  );
  if (!appIcon.hasMatch(text)) {
    throw const FormatException('Expected AppIcon build setting in Runner');
  }
  final updated = text.replaceAllMapped(
    appIcon,
    (_) => 'ASSETCATALOG_COMPILER_APPICON_NAME = NisPrimary;',
  );
  if (names.isEmpty) {
    plan.patch(project, updated);
    return;
  }
  final alternate = RegExp(
    r'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES\s*=\s*([^;]+);',
  );
  final result = updated.replaceAllMapped(
    RegExp(r'buildSettings\s*=\s*\{[^{}]*\};'),
    (m) {
      final block = m[0]!;
      const main = 'ASSETCATALOG_COMPILER_APPICON_NAME = NisPrimary;';
      if (!block.contains(main)) return block;
      if (alternate.hasMatch(block)) {
        return block.replaceFirstMapped(alternate, (old) {
          final value = old[1]!.replaceAll('"', '');
          if (!RegExp(r'^[a-zA-Z0-9_ -]+$').hasMatch(value)) {
            throw FormatException('Unsupported alternate icons: $value');
          }
          return 'ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "$value $names";';
        });
      }
      return block.replaceFirst(
        main,
        '$main\n\t\t\t\tASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES = "$names";',
      );
    },
  );
  if (!result.contains(names)) {
    throw const FormatException('Cannot locate Runner buildSettings');
  }
  plan.patch(project, result);
}
