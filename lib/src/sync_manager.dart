import 'dart:io';
import 'package:path/path.dart' as path;
import 'models/asset_config.dart';
import 'models/asset_info.dart';
import 'models/enums.dart';
import 'parsers/config_parser.dart';
import 'processors/asset_processor.dart';
import 'adapters/platform_adapter.dart';

/// Main synchronization manager that orchestrates the entire asset sync process
class SyncManager {
  /// The Flutter project root directory
  final String projectRoot;

  /// Configuration parser for reading pubspec.yaml
  late final ConfigParser _configParser;

  /// Asset processors for different file types
  late final Map<ImageFormat, BaseAssetProcessor> _processors;

  /// Platform adapters for writing assets
  late final Map<TargetPlatform, PlatformAdapter> _adapters;

  SyncManager({required this.projectRoot}) {
    _configParser = ConfigParser(projectRoot: projectRoot);
    _initializeProcessors();
    _initializeAdapters();
  }

  /// Initializes asset processors for different file formats
  void _initializeProcessors() {
    _processors = {
      ImageFormat.png: ImageAssetProcessor(),
      ImageFormat.jpeg: ImageAssetProcessor(),
      ImageFormat.webp: ImageAssetProcessor(),
      ImageFormat.svg: SvgAssetProcessor(),
    };
  }

  /// Initializes platform adapters
  void _initializeAdapters() {
    _adapters = {
      TargetPlatform.android: AndroidAdapter(),
      TargetPlatform.ios: IOSAdapter(),
    };
  }

  /// Main synchronization method
  /// Returns true if synchronization was successful
  Future<bool> syncAssets({Map<String, dynamic> options = const {}}) async {
    try {
      stdout.writeln('Starting asset synchronization...');

      // 1. Parse configuration
      final config = await _configParser.parseConfig();
      await _configParser.validateConfig(config);

      stdout.writeln('Configuration loaded: ${config.platforms.length} platform(s)');

      // 2. Discover source assets
      final sourceAssets = await _discoverSourceAssets(config);
      stdout.writeln('Found ${sourceAssets.length} source asset(s)');

      if (sourceAssets.isEmpty) {
        stdout.writeln('No assets found to synchronize.');
        return true;
      }

      // 3. Filter assets for incremental update if enabled
      final assetsToProcess = config.incrementalUpdate
          ? await _filterChangedAssets(sourceAssets, config)
          : sourceAssets;

      if (assetsToProcess.isEmpty) {
        stdout.writeln('No assets need updating (incremental mode).');
        return true;
      }

      stdout.writeln('Processing ${assetsToProcess.length} asset(s)...');

      // 4. Process assets for each target platform
      final allProcessedAssets = <ProcessedAsset>[];

      for (final platform in config.platforms) {
        final targetPlatform = _parseTargetPlatform(platform);
        final processedAssets = await _processAssetsForPlatform(
          assetsToProcess,
          targetPlatform,
          config,
          options,
        );
        allProcessedAssets.addAll(processedAssets);
      }

      stdout.writeln('Generated ${allProcessedAssets.length} processed asset(s)');

      // 5. Write assets to platform directories
      await _writeAssetsToPlatforms(allProcessedAssets, config, options);

      // 6. Update tracking info for incremental updates
      if (config.incrementalUpdate) {
        await _updateTrackingInfo(sourceAssets);
      }

      stdout.writeln('Asset synchronization completed successfully!');
      return true;
    } catch (e, stackTrace) {
      stdout.writeln('Error during asset synchronization: $e');
      if (options['verbose'] == true) {
        stdout.writeln('Stack trace: $stackTrace');
      }
      return false;
    }
  }

  /// Discovers source assets from the configured source path
  Future<List<AssetInfo>> _discoverSourceAssets(AssetConfig config) async {
    final sourcePath = _configParser.getFullSourcePath(config.sourcePath);
    final sourceDir = Directory(sourcePath);

    if (!await sourceDir.exists()) {
      throw SynchronizationException(
        'Source directory does not exist: $sourcePath',
      );
    }

    final assets = <AssetInfo>[];

    await for (final entity in sourceDir.list(recursive: true)) {
      if (entity is File) {
        final extension = path
            .extension(entity.path)
            .toLowerCase()
            .replaceFirst('.', '');

        if (config.supportedFormats.contains(extension)) {
          try {
            final assetInfo = AssetInfo.fromFile(
              entity,
              type: _determineAssetType(entity.path, config),
            );
            assets.add(assetInfo);
          } catch (e) {
            stdout.writeln('Warning: Could not process ${entity.path}: $e');
          }
        }
      }
    }

    return assets;
  }

  /// Determines the asset type based on file path and config
  AssetType _determineAssetType(String filePath, AssetConfig config) {
    final fileName = path.basename(filePath).toLowerCase();

    // Check for app icon patterns
    if (fileName.contains('icon') || fileName.contains('launcher')) {
      return AssetType.launcher;
    }

    // Check for notification icon patterns
    if (fileName.contains('notification')) {
      return AssetType.notification;
    }

    // Check for splash screen patterns
    if (fileName.contains('splash')) {
      return AssetType.splash;
    }

    // Default to general asset
    return AssetType.general;
  }

  /// Filters assets that have changed since last sync (incremental update)
  Future<List<AssetInfo>> _filterChangedAssets(
    List<AssetInfo> allAssets,
    AssetConfig config,
  ) async {
    // Load tracking info from previous run
    final trackingInfo = await _loadTrackingInfo();

    final changedAssets = <AssetInfo>[];

    for (final asset in allAssets) {
      final lastSyncTime = trackingInfo[asset.fullPath];
      if (lastSyncTime == null || asset.isModifiedSince(lastSyncTime)) {
        changedAssets.add(asset);
      }
    }

    return changedAssets;
  }

  /// Loads tracking information for incremental updates
  Future<Map<String, DateTime>> _loadTrackingInfo() async {
    final trackingFile = File(
      path.join(projectRoot, '.flutter_native_icon_sync_cache'),
    );

    if (!await trackingFile.exists()) {
      return {};
    }

    try {
      final content = await trackingFile.readAsString();
      final lines = content.split('\n');
      final trackingInfo = <String, DateTime>{};

      for (final line in lines) {
        if (line.isEmpty) continue;
        final parts = line.split('|');
        if (parts.length >= 2) {
          final filePath = parts[0];
          final timestamp = DateTime.tryParse(parts[1]);
          if (timestamp != null) {
            trackingInfo[filePath] = timestamp;
          }
        }
      }

      return trackingInfo;
    } catch (e) {
      stdout.writeln('Warning: Could not load tracking info: $e');
      return {};
    }
  }

  /// Updates tracking information for incremental updates
  Future<void> _updateTrackingInfo(List<AssetInfo> processedAssets) async {
    final trackingFile = File(
      path.join(projectRoot, '.flutter_native_icon_sync_cache'),
    );

    final lines = <String>[];
    for (final asset in processedAssets) {
      lines.add('${asset.fullPath}|${asset.lastModified.toIso8601String()}');
    }

    await trackingFile.writeAsString(lines.join('\n'));
  }

  /// Processes assets for a specific target platform
  Future<List<ProcessedAsset>> _processAssetsForPlatform(
    List<AssetInfo> assets,
    TargetPlatform targetPlatform,
    AssetConfig config,
    Map<String, dynamic> options,
  ) async {
    final processedAssets = <ProcessedAsset>[];

    for (final asset in assets) {
      final processor = _processors[asset.format];
      if (processor == null) {
        stdout.writeln(
          'Warning: No processor available for ${asset.format.extension} files',
        );
        continue;
      }

      try {
        final processed = await processor.processAsset(
          asset,
          targetPlatform,
          _buildProcessorOptions(config, options),
        );
        processedAssets.addAll(processed);
      } catch (e) {
        stdout.writeln('Error processing ${asset.name}: $e');
        continue;
      }
    }

    return processedAssets;
  }

  /// Writes processed assets to platform directories
  Future<void> _writeAssetsToPlatforms(
    List<ProcessedAsset> allAssets,
    AssetConfig config,
    Map<String, dynamic> options,
  ) async {
    // Group assets by platform
    final assetsByPlatform = <TargetPlatform, List<ProcessedAsset>>{};

    for (final asset in allAssets) {
      assetsByPlatform.putIfAbsent(asset.targetPlatform, () => []).add(asset);
    }

    // Write assets for each platform
    for (final entry in assetsByPlatform.entries) {
      final platform = entry.key;
      final assets = entry.value;
      final adapter = _adapters[platform];

      if (adapter == null) {
        stdout.writeln('Warning: No adapter available for platform ${platform.name}');
        continue;
      }

      final targetDirectory = _getTargetDirectory(platform, config);

      try {
        // Clean up old assets if requested
        if (options['cleanup'] == true) {
          await adapter.cleanupOldAssets(targetDirectory, assets);
        }

        // Write new assets
        await adapter.writeAssets(assets, targetDirectory, options);

        stdout.writeln(
          'Successfully wrote ${assets.length} asset(s) for ${platform.name}',
        );
      } catch (e) {
        stdout.writeln('Error writing assets for ${platform.name}: $e');
        rethrow;
      }
    }
  }

  /// Gets the target directory for a platform
  String _getTargetDirectory(TargetPlatform platform, AssetConfig config) {
    switch (platform) {
      case TargetPlatform.android:
        final androidConfig = config.android ?? const AndroidConfig();
        return _configParser.getAndroidResourcePath(androidConfig);
      case TargetPlatform.ios:
        final iosConfig = config.ios ?? const IOSConfig();
        return _configParser.getIOSAssetsPath(iosConfig);
      case TargetPlatform.all:
        throw ArgumentError(
          'Cannot get target directory for TargetPlatform.all',
        );
    }
  }

  /// Builds options for processors
  Map<String, dynamic> _buildProcessorOptions(
    AssetConfig config,
    Map<String, dynamic> userOptions,
  ) {
    return {
      'optimize_images': config.optimizeImages,
      'jpeg_quality': 85,
      'webp_quality': 85,
      ...userOptions,
    };
  }

  /// Parses target platform string
  TargetPlatform _parseTargetPlatform(String platformString) {
    switch (platformString.toLowerCase()) {
      case 'android':
        return TargetPlatform.android;
      case 'ios':
        return TargetPlatform.ios;
      default:
        throw ArgumentError('Unsupported platform: $platformString');
    }
  }
}

/// Exception thrown during synchronization process
class SynchronizationException implements Exception {
  final String message;

  const SynchronizationException(this.message);

  @override
  String toString() => 'SynchronizationException: $message';
}
