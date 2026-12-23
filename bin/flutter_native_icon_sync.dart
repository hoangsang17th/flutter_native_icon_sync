import 'dart:io';
import 'package:args/args.dart';
import 'package:flutter_native_icon_sync/src/generator/config.dart';
import 'package:flutter_native_icon_sync/src/generator/native.dart';
import 'package:flutter_native_icon_sync/src/generator/plan.dart';

void main(List<String> args) {
  final parser = ArgParser()
    ..addOption('config', abbr: 'c', defaultsTo: 'pubspec.yaml')
    ..addOption('flavor', abbr: 'f')
    ..addFlag(
      'clean',
      negatable: false,
      help: 'Remove managed files before writing',
    )
    ..addFlag('dry-run', negatable: false)
    ..addFlag('help', abbr: 'h', negatable: false);
  try {
    final flags = parser.parse(args);
    if (flags.flag('help') || args.isEmpty) {
      stdout.writeln(
        'dart run flutter_native_icon_sync <generate|clean|doctor> [options]\n${parser.usage}',
      );
      return;
    }
    if (flags.rest.length != 1 ||
        !['generate', 'clean', 'doctor'].contains(flags.rest.first)) {
      throw const FormatException('Expected generate, clean or doctor');
    }
    final command = flags.rest.single;
    final clean = command == 'clean';
    final doctor = command == 'doctor';
    if (clean && (flags.wasParsed('config') || flags.wasParsed('flavor')) ||
        flags.flag('clean') && command != 'generate') {
      throw const FormatException(
        'clean operates on the active generation only',
      );
    }
    if (!File('pubspec.yaml').existsSync()) {
      throw const FormatException('Run in the app root');
    }
    final plan = OutputPlan();
    if (!clean) {
      final file = flags.option('config')!;
      final recipe = Recipe.load(file, flags.option('flavor'));
      plan.sources.add(file);
      recipe.renderCode(plan);
      renderNative(recipe, plan);
      stdout.writeln(
        'Flavor: ${recipe.flavor} • ${recipe.icons.length} icons • ${recipe.images.length} images',
      );
    }
    final count = plan.apply(
      dryRun: doctor || flags.flag('dry-run'),
      clean: clean,
      rebuild: flags.flag('clean'),
    );
    stdout.writeln('Changes: $count');
    if (doctor && count != 0) exitCode = 2;
  } catch (e) {
    stderr.writeln('native-icons: $e');
    exitCode = 1;
  }
}
