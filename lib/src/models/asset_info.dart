import 'dart:io';
import 'package:path/path.dart' as path;
import '../models/enums.dart';

/// Represents a processed asset with metadata and file information
class ProcessedAsset {
  /// The original asset information
  final AssetInfo sourceAsset;

  /// The processed file (resized, optimized, converted)
  final File processedFile;

  /// The target platform this asset is processed for
  final TargetPlatform targetPlatform;

  /// The resolution/density scale (e.g., '2x', 'xhdpi')
  final String scale;

  /// The final format of the processed asset
  final ImageFormat format;

  /// File size of the processed asset in bytes
  final int fileSize;

  /// The target file name (without path)
  final String fileName;

  /// Additional metadata about the processing
  final Map<String, dynamic> metadata;

  const ProcessedAsset({
    required this.sourceAsset,
    required this.processedFile,
    required this.targetPlatform,
    required this.scale,
    required this.format,
    required this.fileSize,
    required this.fileName,
    this.metadata = const {},
  });

  /// Gets the relative path for this asset within the target platform structure
  String getTargetPath() {
    switch (targetPlatform) {
      case TargetPlatform.android:
        return _getAndroidPath();
      case TargetPlatform.ios:
        return _getIOSPath();
      case TargetPlatform.all:
        throw ArgumentError('Cannot get target path for TargetPlatform.all');
    }
  }

  String _getAndroidPath() {
    final densityFolder = _getDensityFolder(scale);

    // For vector drawables, place in drawable/ folder
    if (format == ImageFormat.svg) {
      return path.join('res', 'drawable', '$fileName.xml');
    }

    // For raster images, place in appropriate density folder
    return path.join('res', densityFolder, fileName);
  }

  String _getIOSPath() {
    // For iOS, assets go into Assets.xcassets
    final assetName = path.basenameWithoutExtension(fileName);

    // For vector assets (PDF), place directly in imageset
    if (format == ImageFormat.pdf) {
      return path.join(
        'Assets.xcassets',
        '$assetName.imageset',
        '$assetName.pdf',
      );
    }

    // For raster images, include scale in filename
    final scaleSuffix = scale == '1x' ? '' : '@${scale.replaceAll('x', '')}x';
    final extension = format.extension;
    return path.join(
      'Assets.xcassets',
      '$assetName.imageset',
      '$assetName$scaleSuffix.$extension',
    );
  }

  String _getDensityFolder(String scale) {
    switch (scale) {
      case '1x':
        return 'drawable-mdpi';
      case '1.5x':
        return 'drawable-hdpi';
      case '2x':
        return 'drawable-xhdpi';
      case '3x':
        return 'drawable-xxhdpi';
      case '4x':
        return 'drawable-xxxhdpi';
      default:
        return 'drawable-xhdpi'; // Default to xhdpi
    }
  }

  @override
  String toString() {
    return 'ProcessedAsset(sourceAsset: ${sourceAsset.name}, '
        'targetPlatform: ${targetPlatform.name}, '
        'scale: $scale, format: ${format.extension}, '
        'fileSize: ${(fileSize / 1024).toStringAsFixed(2)}KB)';
  }
}

/// Represents information about a source asset file
class AssetInfo {
  /// The source file
  final File file;

  /// The asset type (general, launcher, etc.)
  final AssetType type;

  /// The original format of the asset
  final ImageFormat format;

  /// The name identifier for this asset (without extension)
  final String name;

  /// The full path to the source file
  final String fullPath;

  /// File size in bytes
  final int fileSize;

  /// Last modified timestamp
  final DateTime lastModified;

  /// Additional metadata from the source
  final Map<String, dynamic> metadata;

  const AssetInfo({
    required this.file,
    required this.type,
    required this.format,
    required this.name,
    required this.fullPath,
    required this.fileSize,
    required this.lastModified,
    this.metadata = const {},
  });

  factory AssetInfo.fromFile(File file, {AssetType type = AssetType.general}) {
    final filename = path.basename(file.path);
    final nameWithoutExt = path.basenameWithoutExtension(filename);
    final extension = path
        .extension(filename)
        .toLowerCase()
        .replaceFirst('.', '');

    // Determine format from extension
    ImageFormat format;
    switch (extension) {
      case 'png':
        format = ImageFormat.png;
        break;
      case 'jpg':
      case 'jpeg':
        format = ImageFormat.jpeg;
        break;
      case 'webp':
        format = ImageFormat.webp;
        break;
      case 'svg':
        format = ImageFormat.svg;
        break;
      case 'pdf':
        format = ImageFormat.pdf;
        break;
      default:
        throw ArgumentError('Unsupported image format: $extension');
    }

    final stat = file.statSync();

    return AssetInfo(
      file: file,
      type: type,
      format: format,
      name: nameWithoutExt,
      fullPath: file.absolute.path,
      fileSize: stat.size,
      lastModified: stat.modified,
    );
  }

  /// Checks if this asset has been modified since the given timestamp
  bool isModifiedSince(DateTime timestamp) {
    return lastModified.isAfter(timestamp);
  }

  /// Gets the file extension for this asset
  String get extension => format.extension;

  /// Checks if this asset is a vector format
  bool get isVector => format.isVector;

  /// Checks if this asset is a raster format
  bool get isRaster => format.isRaster;

  @override
  String toString() {
    return 'AssetInfo(name: $name, type: ${type.name}, '
        'format: ${format.extension}, '
        'fileSize: ${(fileSize / 1024).toStringAsFixed(2)}KB)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! AssetInfo) return false;
    return fullPath == other.fullPath && lastModified == other.lastModified;
  }

  @override
  int get hashCode => Object.hash(fullPath, lastModified);
}
