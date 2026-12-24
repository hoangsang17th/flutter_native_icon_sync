import 'dart:io';
import 'package:flutter_native_icon_sync/src/generator/audit.dart';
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
    ..addMultiOption(
      'resource',
      help: 'Unreferenced resource group to back up and remove',
    )
    ..addFlag('details', negatable: false)
    ..addFlag('help', abbr: 'h', negatable: false);
  try {
    final flags = parser.parse(args);
    if (flags.flag('help') || args.isEmpty) {
      stdout.writeln(
        'dart run flutter_native_icon_sync <generate|clean|doctor|audit|migrate|prune> [options]\n${parser.usage}',
      );
      return;
    }
    if (flags.rest.length != 1 ||
        ![
          'generate',
          'clean',
          'doctor',
          'audit',
          'migrate',
          'prune',
        ].contains(flags.rest.first)) {
      throw const FormatException('Unknown command. See --help.');
    }
    final command = flags.rest.single;
    if (flags.wasParsed('resource') && command != 'prune' ||
        flags.wasParsed('details') && command != 'audit') {
      throw const FormatException(
        'Use --resource with prune and --details with audit',
      );
    }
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
    if (command == 'migrate' || command == 'audit' || command == 'prune') {
      if (flags.wasParsed('flavor') ||
          command != 'migrate' && flags.wasParsed('config')) {
        throw const FormatException('Use app-wide scan without flavor/config');
      }
      final dry = flags.flag('dry-run');
      if (command == 'migrate') {
        migrate(flags.wasParsed('config') ? flags.option('config') : null, dry);
      } else {
        final inventory = Inventory(OutputPlan());
        if (command == 'audit') {
          inventory.report(flags.flag('details'));
        } else {
          inventory.prune(flags.multiOption('resource'), dry);
        }
      }
      return;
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
