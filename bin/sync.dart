#!/usr/bin/env dart

import 'dart:io';
import 'package:args/args.dart';
import 'package:path/path.dart' as path;
import 'package:flutter_native_icon_sync/flutter_native_icon_sync.dart';

/// Command-line interface for Flutter Native Icon Sync
void main(List<String> args) async {
  final parser = ArgParser()
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Show usage information',
    )
    ..addFlag(
      'verbose',
      abbr: 'v',
      negatable: false,
      help: 'Show verbose output',
    )
    ..addFlag(
      'cleanup',
      negatable: false,
      help: 'Legacy cleanup is disabled. Use the managed clean command.',
      defaultsTo: false,
    )
    ..addOption(
      'config',
      abbr: 'c',
      help: 'Path to pubspec.yaml (default: current directory)',
    )
    ..addMultiOption(
      'platform',
      abbr: 'p',
      help: 'Target platforms (android, ios, or both)',
      allowed: ['android', 'ios'],
    )
    ..addOption(
      'source',
      abbr: 's',
      help: 'Source directory for assets (overrides pubspec.yaml config)',
    );

  late final ArgResults results;
  try {
    results = parser.parse(args);
  } catch (e) {
    stdout.writeln('Error parsing arguments: $e');
    _printUsage(parser);
    exit(1);
  }

  // Show help
  if (results['help'] == true) {
    _printUsage(parser);
    exit(0);
  }

  // Determine project root
  final configPath = results['config'] as String?;
  final projectRoot = configPath != null
      ? path.dirname(configPath)
      : Directory.current.path;

  // Validate project root
  if (!await _isFlutterProject(projectRoot)) {
    stdout.writeln('Error: Not a Flutter project directory.');
    stdout.writeln('Make sure pubspec.yaml exists and contains Flutter dependencies.');
    exit(1);
  }

  // Build options from command line arguments
  final options = <String, dynamic>{
    'verbose': results['verbose'] == true,
    'cleanup': results['cleanup'] == true,
  };

  // Override platforms if specified
  final platforms = results['platform'] as List<String>;
  if (platforms.isNotEmpty) {
    options['override_platforms'] = platforms;
  }

  // Override source path if specified
  final sourcePath = results['source'] as String?;
  if (sourcePath != null) {
    options['override_source_path'] = sourcePath;
  }

  // Run synchronization
  await _runSync(projectRoot, options);
}

/// Prints usage information
void _printUsage(ArgParser parser) {
  stdout.writeln('Flutter Native Icon Sync - Synchronize assets to native platforms');
  stdout.writeln('');
  stdout.writeln('Usage: dart run flutter_native_icon_sync:sync [options]');
  stdout.writeln('   or: flutter pub run flutter_native_icon_sync:sync [options]');
  stdout.writeln('');
  stdout.writeln('Options:');
  stdout.writeln(parser.usage);
  stdout.writeln('');
  stdout.writeln('Examples:');
  stdout.writeln('  # Sync all assets for all platforms');
  stdout.writeln('  dart run flutter_native_icon_sync:sync');
  stdout.writeln('');
  stdout.writeln('  # Sync only for Android with verbose output');
  stdout.writeln('  dart run flutter_native_icon_sync:sync -p android -v');
  stdout.writeln('');
  stdout.writeln('  # Sync with custom source directory');
  stdout.writeln('  dart run flutter_native_icon_sync:sync -s assets/icons');
  stdout.writeln('');
  stdout.writeln('  # Show help');
  stdout.writeln('  dart run flutter_native_icon_sync:sync -h');
}

/// Checks if the directory is a Flutter project
Future<bool> _isFlutterProject(String projectPath) async {
  final pubspecFile = File(path.join(projectPath, 'pubspec.yaml'));

  if (!await pubspecFile.exists()) {
    return false;
  }

  try {
    final content = await pubspecFile.readAsString();
    return content.contains('flutter:') &&
        (content.contains('sdk: flutter') || content.contains('flutter_test:'));
  } catch (e) {
    return false;
  }
}

/// Runs the asset synchronization process
Future<void> _runSync(String projectRoot, Map<String, dynamic> options) async {
  final verbose = options['verbose'] == true;

  try {
    if (verbose) {
      stdout.writeln('Project root: $projectRoot');
      stdout.writeln('Options: $options');
      stdout.writeln('');
    }

    if (options['cleanup'] == true ||
        File(
          path.join(projectRoot, '.native_icon_sync/state.json'),
        ).existsSync()) {
      throw StateError(
        'Use dart run flutter_native_icon_sync generate --clean for managed files.',
      );
    }
    final syncManager = SyncManager(projectRoot: projectRoot);

    stdout.writeln('🔄 Starting asset synchronization...');
    final stopwatch = Stopwatch()..start();

    final success = await syncManager.syncAssets(options: options);

    stopwatch.stop();

    if (success) {
      stdout.writeln('✅ Asset synchronization completed successfully!');
      if (verbose) {
        stdout.writeln('⏱️  Total time: ${stopwatch.elapsedMilliseconds}ms');
      }
      exit(0);
    } else {
      stdout.writeln('❌ Asset synchronization failed.');
      exit(1);
    }
  } catch (e, stackTrace) {
    stdout.writeln('❌ Fatal error during synchronization: $e');
    if (verbose) {
      stdout.writeln('Stack trace:');
      stdout.writeln(stackTrace);
    }
    exit(1);
  }
}
