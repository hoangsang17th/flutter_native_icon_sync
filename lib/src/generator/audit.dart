import 'dart:convert';
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'plan.dart';

Iterable<File> _files(String root) sync* {
  local(root);
  final dir = Directory(root);
  if (!dir.existsSync()) return;
  for (final entry in dir.listSync(followLinks: false)) {
    if (entry is Link) throw FormatException('Symlink in scan: ${entry.path}');
    if (entry is File) yield entry;
    if (entry is Directory) yield* _files(entry.path);
  }
}

Iterable<String> _references(OutputPlan plan) sync* {
  for (final path in [project, manifest]) {
    if (local(path).existsSync() || plan.managed.contains(path)) {
      yield plan.original(path);
    }
  }
  final packages = Directory(local('packages').path);
  for (final root in [
    if (packages.existsSync())
      for (final package
          in packages.listSync(followLinks: false).whereType<Directory>())
        for (final sub in ['lib', 'android/src', 'ios/Classes'])
          '${package.path}/$sub',
    'android/app/src',
    'ios/Runner',
    'ios/Runner.xcodeproj',
    'lib',
  ]) {
    for (final file in _files(root)) {
      if (const [
        '.xml',
        '.kt',
        '.java',
        '.swift',
        '.m',
        '.mm',
        '.h',
        '.plist',
        '.storyboard',
        '.xib',
        '.pbxproj',
        '.dart',
        '.json',
      ].contains(p.extension(file.path))) {
        yield utf8.decode(file.readAsBytesSync(), allowMalformed: true);
      }
    }
  }
  for (final path in [
    'pubspec.yaml',
    'android/app/build.gradle',
    'android/app/build.gradle.kts',
  ]) {
    if (local(path).existsSync()) yield local(path).readAsStringSync();
  }
}

class Inventory {
  final groups = <String, List<File>>{};
  final blocked = <String, String>{};
  final duplicates = <List<String>>[];
  int total = 0;
  int candidates = 0;
  final hashes = <String, String>{};

  Inventory(OutputPlan plan) {
    final managed = plan.managed;
    final pixels = <String, List<String>>{};
    for (final root in [res, catalog]) {
      for (final f in _files(root)) {
        final parts = p.split(p.relative(f.path, from: root));
        final folder = parts.first;
        final android = root == res;
        if (parts.length < 2 ||
            (android
                ? !RegExp(r'^(mipmap|drawable)(-|$)').hasMatch(folder)
                : !RegExp(r'\.(appiconset|imageset)$').hasMatch(folder))) {
          continue;
        }
        final name = android
            ? p.basename(f.path).split('.').first
            : p.basenameWithoutExtension(folder);
        final id = android
            ? '${folder.split("-").first}:$name'
            : '${p.extension(folder).substring(1)}:$name';
        (groups[id] ??= []).add(f);
        final bytes = f.readAsBytesSync();
        total += bytes.length;
        hashes[f.path] = fingerprint(bytes);
        if (managed.contains(f.path)) {
          blocked[id] = 'managed';
        } else if (name.startsWith(android ? 'nis_' : 'Nis') ||
            !(android
                ? folder.startsWith('mipmap') &&
                      p.basename(f.path) == '$name.png' &&
                      parts.length == 2
                : folder.endsWith('.appiconset') &&
                      parts.length == 2 &&
                      (f.path.endsWith('.png') ||
                          p.basename(f.path) == 'Contents.json'))) {
          blocked[id] = 'protected';
        }
        if (f.path.endsWith('.png')) {
          final image = img.decodePng(bytes);
          if (image == null) {
            blocked[id] = 'invalid PNG';
            continue;
          }
          final key =
              '${image.width}x${image.height}:${fingerprint(image.getBytes(order: img.ChannelOrder.rgba))}';
          (pixels[key] ??= []).add(f.path);
        }
      }
    }
    duplicates.addAll(pixels.values.where((v) => v.length > 1));
    final refs = _references(plan).toList();
    for (final id in groups.keys) {
      final name = id.split(':').last;
      if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(name) ||
          refs.any(
            RegExp(
              '\\b${RegExp.escape(name)}\\b',
              caseSensitive: false,
            ).hasMatch,
          )) {
        blocked.putIfAbsent(id, () => 'referenced');
      }
      if (!blocked.containsKey(id)) candidates += size(id);
    }
  }
  int size(String id) => groups[id]!.fold(0, (n, f) => n + f.lengthSync());

  void report(bool details) {
    for (final id in groups.keys.toList()..sort()) {
      stdout.writeln(
        '$id  ${blocked[id] ?? "review"}  ${groups[id]!.length} files  ${size(id)} bytes',
      );
      if (details) {
        for (final f in groups[id]!) {
          stdout.writeln('  ${f.path}');
        }
      }
    }
    for (final paths in duplicates) {
      stdout.writeln('Matching pixels: ${paths.join(", ")}');
    }
    stdout.writeln(
      'Scanned: $total bytes. Review candidates: $candidates bytes.',
    );
  }

  void prune(List<String> ids, bool dry) {
    if (ids.isEmpty) {
      throw const FormatException('Select --resource from audit results');
    }
    final files = <File>[];
    for (final id in ids.toSet()) {
      if (!groups.containsKey(id) || blocked.containsKey(id)) {
        throw FormatException('Cannot prune $id: ${blocked[id] ?? "unknown"}');
      }
      files.addAll(groups[id]!);
    }
    for (final f in files) {
      stdout.writeln('Prune ${f.path}');
    }
    if (dry) return;
    local('.native_icon_sync/backups').parent.createSync(recursive: true);
    final dir = Directory('.native_icon_sync/backups')
      ..createSync(recursive: true);
    final backup = dir.createTempSync('prune-').path;
    stdout.writeln('Backup: $backup');
    for (final f in files) {
      final copy = local('$backup/${f.path}');
      copy.parent.createSync(recursive: true);
      local(f.path).copySync(copy.path);
      if (fingerprint(copy.readAsBytesSync()) != hashes[f.path]) {
        throw StateError('Backup mismatch: ${f.path}');
      }
    }
    for (final f in files) {
      if (fingerprint(local(f.path).readAsBytesSync()) != hashes[f.path]) {
        throw StateError('Changed: ${f.path}');
      }
      f.deleteSync();
    }
    for (final dir in files.map((f) => f.parent.path).toSet()) {
      if (dir.endsWith('.appiconset') && Directory(dir).listSync().isEmpty) {
        Directory(dir).deleteSync();
      }
    }
  }
}

const migrationFile = 'native_icons.migrated.yaml';
void migrate(String? input, bool dry) {
  final path =
      input ??
      (local('flutter_launcher_icons.yaml').existsSync()
          ? 'flutter_launcher_icons.yaml'
          : 'pubspec.yaml');
  final doc = loadYaml(local(path).readAsStringSync()) as Map;
  final config = doc['flutter_launcher_icons'] ?? doc['flutter_icons'];
  if (config is! Map) {
    throw const FormatException('Missing flutter_launcher_icons configuration');
  }
  final platforms = <String>[];
  final sources = <String>{};
  for (final os in ['android', 'ios']) {
    final enabled = config[os];
    if (enabled != true && enabled is! String) continue;
    platforms.add(os);
    final source = config['image_path_$os'] ?? config['image_path'];
    if (source is! String || !local(source).existsSync()) {
      throw FormatException('Missing $os image: $source');
    }
    sources.add(source);
  }
  if (sources.length != 1) {
    throw const FormatException(
      'Migration requires one shared image for enabled platforms',
    );
  }
  final ignored = config.keys.where(
    (k) => ![
      'android',
      'ios',
      'image_path',
      'image_path_android',
      'image_path_ios',
    ].contains(k),
  );
  if (ignored.isNotEmpty) {
    stdout.writeln('Review unsupported settings: ${ignored.join(", ")}');
  }
  final yaml =
      'flutter_native_icon_sync:\n  platforms: ${jsonEncode(platforms)}\n  icons:\n    Primary: ${jsonEncode(sources.single)}\n';
  stdout.writeln(yaml);
  if (dry) return;
  final output = local(migrationFile)..createSync(exclusive: true);
  output.writeAsStringSync(yaml);
  stdout.writeln('Review $migrationFile before generate -c $migrationFile');
}
