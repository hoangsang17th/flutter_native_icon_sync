import 'dart:convert';
import 'package:yaml/yaml.dart';
import 'plan.dart';

typedef JsonMap = Map<String, dynamic>;
JsonMap mapping(dynamic value, String key) {
  if (value is! Map) throw FormatException('$key must be a map');
  return JsonMap.from(value);
}

void fields(JsonMap data, List<String> allowed) {
  final unknown = data.keys.where((key) => !allowed.contains(key));
  if (unknown.isNotEmpty) {
    throw FormatException('Unknown fields: ${unknown.join(", ")}');
  }
}

String nameOf(String name) {
  if (!RegExp(r'^[A-Z][a-zA-Z0-9_]*$').hasMatch(name)) {
    throw FormatException('Use PascalCase identifiers: $name');
  }
  return name;
}

String identifier(String name) => 'icon${nameOf(name)}';
String resource(String name) => 'nis_${name.toLowerCase()}';

class Recipe {
  final String flavor;
  final JsonMap config;
  Recipe._(this.flavor, this.config);

  factory Recipe.load(String file, String? selected) {
    final yaml = mapping(loadYaml(local(file).readAsStringSync()), file);
    final data = mapping(
      yaml['flutter_native_icon_sync'],
      'flutter_native_icon_sync',
    );
    final flavors = mapping(data.remove('flavors') ?? {}, 'flavors');
    final flavor = selected ?? 'base';
    if (selected != null) {
      if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9_-]*$').hasMatch(selected) ||
          !flavors.containsKey(selected)) {
        throw FormatException('Unknown flavor: $selected');
      }
      final overlay = mapping(flavors[selected], selected);
      for (final entry in overlay.entries) {
        final base = data[entry.key];
        data[entry.key] = base is Map && entry.value is Map
            ? {...base, ...entry.value as Map}
            : entry.value;
      }
    }
    fields(data, [
      'icons',
      'images',
      'platforms',
      'schedule',
      'fallback',
      'adaptive_background',
      'android_target',
    ]);
    final recipe = Recipe._(flavor, data);
    if (recipe.icons.isEmpty && recipe.images.isEmpty) {
      throw const FormatException('Provide icons or images');
    }
    if (recipe.icons.isNotEmpty && !recipe.icons.containsKey('Primary')) {
      throw const FormatException('icons.Primary is required');
    }
    final names = <String>{};
    for (final name in [...recipe.icons.keys, ...recipe.images.keys]) {
      if (!names.add(nameOf(name).toLowerCase())) {
        throw FormatException('Duplicate name: $name');
      }
    }
    if (recipe.platforms.isEmpty ||
        recipe.platforms.any((p) => !['android', 'ios'].contains(p))) {
      throw const FormatException('platforms must include android or ios');
    }
    if (recipe.background != null &&
        !RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(recipe.background!)) {
      throw const FormatException('adaptive_background requires #RRGGBB');
    }
    if (recipe.icons.isEmpty &&
        (data.containsKey('schedule') || data.containsKey('fallback'))) {
      throw const FormatException('Schedules require icons');
    }
    return recipe;
  }

  JsonMap get icons => mapping(config['icons'] ?? {}, 'icons');
  JsonMap get images => mapping(config['images'] ?? {}, 'images');
  List<String> get platforms =>
      List<String>.from(config['platforms'] ?? ['android', 'ios']);
  String? get background => config['adaptive_background'] as String?;
  String? get target => config['android_target'] as String?;

  String _ref(dynamic name) {
    if (!icons.containsKey(name)) {
      throw FormatException('Unknown scheduled icon: $name');
    }
    return 'NativeIcon.${identifier(name)}';
  }

  String generateDart() {
    final out = StringBuffer('''// GENERATED CODE - DO NOT MODIFY BY HAND.
// flutter_native_icon_sync, flavor: $flavor
import 'package:flutter_native_icon_sync/dynamic_app_icon.dart';

enum NativeIcon {
''');
    for (final key in icons.keys) {
      final value = key == 'Primary' ? 'null' : "'Nis$key'";
      out.writeln(
        '  ${identifier(key)}($value)${key == icons.keys.last ? ";" : ","}',
      );
    }
    out.writeln('''

  const NativeIcon(this.nativeName);
  final String? nativeName;
  static const flavor = '$flavor';

  Future<void> apply() => nativeName == null
      ? DynamicAppIcon.reset()
      : DynamicAppIcon.setIcon(nativeName!);

  static Future<NativeIcon?> current() async {
    final name = await DynamicAppIcon.current();
    for (final icon in values) {
      if (icon.nativeName == name) return icon;
    }
    return null;
  }

  static NativeIcon? scheduled(DateTime now) {''');
    for (final item in config['schedule'] as List? ?? []) {
      final rule = mapping(item, 'schedule');
      fields(rule, ['from', 'until', 'icon']);
      final dates = ['from', 'until'].map((key) {
        final value = rule[key].toString();
        final date = DateTime.tryParse(value);
        if (date == null ||
            value.length != 10 ||
            date.toIso8601String().substring(0, 10) != value) {
          throw FormatException('Use a valid YYYY-MM-DD date: $value');
        }
        return value;
      }).toList();
      if (dates.first.compareTo(dates.last) >= 0) {
        throw const FormatException('from must precede until');
      }
      out.writeln(
        "    if (!now.isBefore(DateTime.parse('${dates.first}')) &&\n        now.isBefore(DateTime.parse('${dates.last}'))) {\n      return ${_ref(rule['icon'])};\n    }",
      );
    }
    final fallback = config['fallback'];
    out.writeln('''    return ${fallback == null ? 'null' : _ref(fallback)};
  }

  static Future<bool> applySchedule({DateTime? now}) async {
    final desired = scheduled(now ?? DateTime.now());
    if (desired == null || !await DynamicAppIcon.isSupported()) return false;
    if (await current() == desired) return false;
    await desired.apply();
    return true;
  }
}''');
    return out.toString();
  }

  void renderCode(OutputPlan plan) {
    if (icons.isNotEmpty) plan.add(bindings, utf8.encode(generateDart()));
  }
}
