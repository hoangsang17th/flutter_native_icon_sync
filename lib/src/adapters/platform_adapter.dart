import 'dart:io';
import 'dart:convert';
import 'package:path/path.dart' as path;
import '../models/asset_info.dart';
import '../models/enums.dart';

/// Abstract base class for platform adapters
abstract class PlatformAdapter {
  /// The target platform this adapter handles
  TargetPlatform get targetPlatform;

  /// Writes processed assets to the native platform directories
  Future<void> writeAssets(
    List<ProcessedAsset> assets,
    String targetDirectory,
    Map<String, dynamic> options,
  );

  /// Creates necessary directory structure for the platform
  Future<void> createDirectoryStructure(String targetDirectory);

  /// Cleans up old assets before writing new ones (optional)
  Future<void> cleanupOldAssets(
    String targetDirectory,
    List<ProcessedAsset> newAssets,
  );

  /// Validates that the target directory structure is correct
  Future<bool> validateTargetDirectory(String targetDirectory);
}

/// Platform adapter for Android native resources
class AndroidAdapter extends PlatformAdapter {
  @override
  TargetPlatform get targetPlatform => TargetPlatform.android;

  @override
  Future<void> writeAssets(
    List<ProcessedAsset> assets,
    String targetDirectory,
    Map<String, dynamic> options,
  ) async {
    await createDirectoryStructure(targetDirectory);

    for (final asset in assets) {
      await _writeAssetToAndroidRes(asset, targetDirectory, options);
    }

    // Generate any necessary resource files (like vector drawables)
    await _generateResourceFiles(assets, targetDirectory, options);
  }

  @override
  Future<void> createDirectoryStructure(String targetDirectory) async {
    final resDir = Directory(targetDirectory);
    if (!await resDir.exists()) {
      await resDir.create(recursive: true);
    }

    // Create drawable directories for different densities
    final densities = [
      'drawable',
      'drawable-mdpi',
      'drawable-hdpi',
      'drawable-xhdpi',
      'drawable-xxhdpi',
      'drawable-xxxhdpi',
    ];

    for (final density in densities) {
      final densityDir = Directory(path.join(targetDirectory, density));
      if (!await densityDir.exists()) {
        await densityDir.create(recursive: true);
      }
    }
  }

  @override
  Future<void> cleanupOldAssets(
    String targetDirectory,
    List<ProcessedAsset> newAssets,
  ) async {
    // Get all current asset names from new assets
    final newAssetNames = newAssets
        .map((asset) => path.basenameWithoutExtension(asset.fileName))
        .toSet();

    // Clean up drawable directories
    final densities = [
      'drawable',
      'drawable-mdpi',
      'drawable-hdpi',
      'drawable-xhdpi',
      'drawable-xxhdpi',
      'drawable-xxxhdpi',
    ];

    for (final density in densities) {
      final densityDir = Directory(path.join(targetDirectory, density));
      if (await densityDir.exists()) {
        await for (final entity in densityDir.list()) {
          if (entity is File) {
            final baseName = path.basenameWithoutExtension(entity.path);
            if (!newAssetNames.contains(baseName)) {
              stdout.writeln('Removing old asset: ${entity.path}');
              await entity.delete();
            }
          }
        }
      }
    }
  }

  @override
  Future<bool> validateTargetDirectory(String targetDirectory) async {
    final resDir = Directory(targetDirectory);
    return await resDir.exists();
  }

  /// Writes a single asset to the appropriate Android resource directory
  Future<void> _writeAssetToAndroidRes(
    ProcessedAsset asset,
    String targetDirectory,
    Map<String, dynamic> options,
  ) async {
    final targetPath = path.join(targetDirectory, asset.getTargetPath());
    final targetDir = Directory(path.dirname(targetPath));

    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final targetFile = File(targetPath);
    await asset.processedFile.copy(targetFile.path);

    stdout.writeln('Android: Copied ${asset.fileName} to ${asset.getTargetPath()}');
  }

  /// Generates additional resource files like VectorDrawables
  Future<void> _generateResourceFiles(
    List<ProcessedAsset> assets,
    String targetDirectory,
    Map<String, dynamic> options,
  ) async {
    // Group assets by source name to generate vector drawables if needed
    final svgAssets = assets
        .where((asset) => asset.sourceAsset.format == ImageFormat.svg)
        .toList();

    for (final svgAsset in svgAssets) {
      await _generateVectorDrawable(svgAsset, targetDirectory, options);
    }
  }

  /// Generates Android VectorDrawable XML from SVG (placeholder)
  Future<void> _generateVectorDrawable(
    ProcessedAsset svgAsset,
    String targetDirectory,
    Map<String, dynamic> options,
  ) async {
    // This is a placeholder implementation
    // In a full implementation, this would parse SVG and generate VectorDrawable XML

    final vectorDrawablePath = path.join(
      targetDirectory,
      'drawable',
      '${path.basenameWithoutExtension(svgAsset.fileName)}.xml',
    );

    final vectorDrawableContent = '''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <!-- SVG to VectorDrawable conversion would go here -->
    <path android:fillColor="#FF000000" android:pathData="M12,2L12,2z"/>
</vector>''';

    final vectorDrawableFile = File(vectorDrawablePath);
    await vectorDrawableFile.writeAsString(vectorDrawableContent);

    stdout.writeln('Android: Generated VectorDrawable at $vectorDrawablePath');
  }
}

/// Platform adapter for iOS native resources
class IOSAdapter extends PlatformAdapter {
  @override
  TargetPlatform get targetPlatform => TargetPlatform.ios;

  @override
  Future<void> writeAssets(
    List<ProcessedAsset> assets,
    String targetDirectory,
    Map<String, dynamic> options,
  ) async {
    await createDirectoryStructure(targetDirectory);

    // Group assets by name to create Image Sets
    final assetGroups = <String, List<ProcessedAsset>>{};
    for (final asset in assets) {
      final baseName = path.basenameWithoutExtension(asset.fileName);
      assetGroups.putIfAbsent(baseName, () => []).add(asset);
    }

    for (final entry in assetGroups.entries) {
      await _createImageSet(entry.key, entry.value, targetDirectory, options);
    }
  }

  @override
  Future<void> createDirectoryStructure(String targetDirectory) async {
    final assetsDir = Directory(targetDirectory);
    if (!await assetsDir.exists()) {
      await assetsDir.create(recursive: true);
    }
  }

  @override
  Future<void> cleanupOldAssets(
    String targetDirectory,
    List<ProcessedAsset> newAssets,
  ) async {
    // Get all current asset names from new assets
    final newAssetNames = newAssets
        .map((asset) => path.basenameWithoutExtension(asset.fileName))
        .toSet();

    // Clean up old image sets
    final assetsDir = Directory(targetDirectory);
    if (await assetsDir.exists()) {
      await for (final entity in assetsDir.list()) {
        if (entity is Directory && entity.path.endsWith('.imageset')) {
          final baseName = path.basenameWithoutExtension(
            path.basename(entity.path),
          );
          if (!newAssetNames.contains(baseName)) {
            stdout.writeln('Removing old imageset: ${entity.path}');
            await entity.delete(recursive: true);
          }
        }
      }
    }
  }

  @override
  Future<bool> validateTargetDirectory(String targetDirectory) async {
    final assetsDir = Directory(targetDirectory);
    return await assetsDir.exists();
  }

  /// Creates an iOS Image Set with Contents.json
  Future<void> _createImageSet(
    String assetName,
    List<ProcessedAsset> assets,
    String targetDirectory,
    Map<String, dynamic> options,
  ) async {
    final imageSetDir = Directory(
      path.join(targetDirectory, '$assetName.imageset'),
    );
    if (!await imageSetDir.exists()) {
      await imageSetDir.create(recursive: true);
    }

    // Copy asset files to the image set directory
    for (final asset in assets) {
      final targetPath = path.join(imageSetDir.path, asset.fileName);
      await asset.processedFile.copy(targetPath);
      stdout.writeln('iOS: Copied ${asset.fileName} to imageset $assetName');
    }

    // Generate Contents.json
    await _generateContentsJson(assetName, assets, imageSetDir.path);
  }

  /// Generates Contents.json for the Image Set
  Future<void> _generateContentsJson(
    String assetName,
    List<ProcessedAsset> assets,
    String imageSetPath,
  ) async {
    final images = <Map<String, dynamic>>[];

    for (final asset in assets) {
      final scale = asset.scale.replaceAll('x', '');
      images.add({
        'filename': asset.fileName,
        'idiom': 'universal',
        'scale': '${scale}x',
      });
    }

    // Sort images by scale
    images.sort((a, b) {
      final scaleA =
          int.tryParse(a['scale'].toString().replaceAll('x', '')) ?? 1;
      final scaleB =
          int.tryParse(b['scale'].toString().replaceAll('x', '')) ?? 1;
      return scaleA.compareTo(scaleB);
    });

    final contentsJson = {
      'images': images,
      'info': {'author': 'flutter_native_icon_sync', 'version': 1},
    };

    final contentsFile = File(path.join(imageSetPath, 'Contents.json'));
    const encoder = JsonEncoder.withIndent('  ');
    await contentsFile.writeAsString(encoder.convert(contentsJson));

    stdout.writeln('iOS: Generated Contents.json for imageset $assetName');
  }
}
