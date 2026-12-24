import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

const manifest = 'android/app/src/main/AndroidManifest.xml';
const project = 'ios/Runner.xcodeproj/project.pbxproj';
const catalog = 'ios/Runner/Assets.xcassets';
const res = 'android/app/src/main/res';
const bindings = 'lib/generated/native_icons.g.dart';
const ledger = '.native_icon_sync/state.json';

String fingerprint(List<int> bytes) => sha256.convert(bytes).toString();

/// All paths (including those supplied by a previous run) must stay in the app.
File local(String path) {
  if (path.isEmpty ||
      p.isAbsolute(path) ||
      p.normalize(path) != path ||
      path.contains('\\') ||
      p.split(path).contains('..')) {
    throw FormatException('Invalid relative path: $path');
  }
  var part = '';
  for (final segment in p.split(path)) {
    part = p.join(part, segment);
    if (FileSystemEntity.isLinkSync(part)) {
      throw FormatException('Refusing symbolic link: $part');
    }
  }
  return File(path);
}

bool _ownedPath(String path) =>
    path == bindings ||
    path == '$res/values/nis_background.xml' ||
    RegExp(
      r'^android/app/src/main/res/(drawable|mipmap)-(m|h|xh|xxh|xxxh)dpi/nis_[a-z0-9_]+\.png$',
    ).hasMatch(path) ||
    RegExp(
      r'^android/app/src/main/res/mipmap-anydpi-v26/nis_[a-z0-9_]+\.xml$',
    ).hasMatch(path) ||
    RegExp(
      r'^ios/Runner/Assets\.xcassets/Nis[a-zA-Z0-9_]+\.(appiconset|imageset)/(Contents\.json|[a-z0-9_@]+\.png)$',
    ).hasMatch(path);

class OutputPlan {
  Set<String> get managed => _old.keys.toSet();
  final Map<String, List<int>> files = {};
  final Map<String, String> _old = {};
  final Map<String, String> _originals = {};
  final Map<String, String> _nextOriginals = {};
  final Set<String> sources = {};

  OutputPlan() {
    final state = local(ledger);
    if (!state.existsSync()) return;
    final data = jsonDecode(state.readAsStringSync()) as Map;
    if (data['version'] != 1) {
      throw const FormatException('Invalid state version');
    }
    _old.addAll(Map<String, String>.from(data['files'] as Map));
    _originals.addAll(Map<String, String>.from(data['originals'] as Map));
    for (final path in {..._old.keys, ..._originals.keys}) {
      if (path == project || path == manifest) {
        if (!_originals.containsKey(path) || !_old.containsKey(path)) {
          throw FormatException('Incomplete native backup: $path');
        }
      } else if (!_ownedPath(path) || _originals.containsKey(path)) {
        throw FormatException('Invalid managed path: $path');
      }
      final f = local(path);
      if (f.existsSync() && fingerprint(f.readAsBytesSync()) != _old[path]) {
        throw StateError(
          'Edited since generation: $path. Save your changes and restore the generated version before cleaning.',
        );
      }
    }
  }

  String original(String path) =>
      _originals[path] ?? local(path).readAsStringSync();

  void patch(String path, String text) {
    if (path != manifest && path != project) throw ArgumentError(path);
    final before = original(path);
    if (text == before) return;
    _nextOriginals[path] = before;
    files[path] = utf8.encode(text);
  }

  void add(String path, List<int> bytes) {
    if (!_ownedPath(path) || files.containsKey(path)) {
      throw FormatException('Invalid or duplicate output: $path');
    }
    if (!_old.containsKey(path) && local(path).existsSync()) {
      throw StateError('Unmanaged file already exists: $path');
    }
    files[path] = bytes;
  }

  /// Materialize only after decoding images, validating config and checking collisions.
  int apply({required bool dryRun, required bool clean, bool rebuild = false}) {
    final next = <String, List<int>?>{for (final path in _old.keys) path: null};
    for (final e in _originals.entries) {
      next[e.key] = utf8.encode(e.value);
    }
    next.addAll(files);
    next[ledger] = clean
        ? null
        : utf8.encode(
            jsonEncode({
              'version': 1,
              'files': files.map(
                (key, value) => MapEntry(key, fingerprint(value)),
              ),
              'originals': _nextOriginals,
            }),
          );
    final backup = <String, List<int>?>{};
    for (final e in next.entries) {
      if (sources.contains(e.key)) {
        throw StateError('Source overlaps output: ${e.key}');
      }
      final f = local(e.key);
      final old = f.existsSync() ? f.readAsBytesSync() : null;
      if (old == null && e.value == null) continue;
      if (!rebuild &&
          old != null &&
          e.value != null &&
          fingerprint(old) == fingerprint(e.value!)) {
        continue;
      }
      backup[e.key] = old;
      stdout.writeln('${e.value == null ? "DELETE" : "WRITE"} ${e.key}');
    }
    if (dryRun) return backup.length;
    void write(String path, List<int>? bytes) {
      final f = local(path);
      if (bytes == null) {
        if (f.existsSync()) f.deleteSync();
        if (path.startsWith('$catalog/') &&
            f.parent.existsSync() &&
            f.parent.listSync().isEmpty) {
          f.parent.deleteSync();
        }
      } else {
        f.parent.createSync(recursive: true);
        f.writeAsBytesSync(bytes, flush: true);
      }
    }

    try {
      if (rebuild) {
        for (final path in _old.keys.where(_ownedPath)) {
          write(path, null);
        }
      }
      for (final path in backup.keys) {
        write(path, next[path]);
      }
    } catch (_) {
      for (final e in backup.entries.toList().reversed) {
        write(e.key, e.value);
      }
      rethrow;
    }
    return backup.length;
  }
}
