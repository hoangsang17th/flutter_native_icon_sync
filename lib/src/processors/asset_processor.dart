import 'dart:io';
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import '../models/asset_info.dart';
import '../models/enums.dart';

/// Abstract base class for asset processors
abstract class BaseAssetProcessor {
  /// Processes a source asset into multiple target formats and resolutions
  Future<List<ProcessedAsset>> processAsset(
    AssetInfo sourceAsset,
    TargetPlatform targetPlatform,
    Map<String, dynamic> options,
  );

  /// Checks if this processor can handle the given asset format
  bool canProcess(ImageFormat format);

  /// Gets the supported output formats for the given input format
  List<ImageFormat> getSupportedOutputFormats(ImageFormat inputFormat);
}

/// Processor for bitmap/raster image assets (PNG, JPEG, WebP)
class ImageAssetProcessor extends BaseAssetProcessor {
  @override
  bool canProcess(ImageFormat format) {
    return format.isRaster;
  }

  @override
  List<ImageFormat> getSupportedOutputFormats(ImageFormat inputFormat) {
    return [ImageFormat.png, ImageFormat.jpeg, ImageFormat.webp];
  }

  @override
  Future<List<ProcessedAsset>> processAsset(
    AssetInfo sourceAsset,
    TargetPlatform targetPlatform,
    Map<String, dynamic> options,
  ) async {
    if (!canProcess(sourceAsset.format)) {
      throw UnsupportedError(
        'ImageAssetProcessor cannot process ${sourceAsset.format.extension} files',
      );
    }

    final sourceImage = await _loadImage(sourceAsset.file);
    if (sourceImage == null) {
      throw ProcessingException(
        'Failed to load image: ${sourceAsset.fullPath}',
      );
    }

    final List<ProcessedAsset> results = [];

    if (targetPlatform == TargetPlatform.all) {
      // Process for both platforms
      results.addAll(
        await _processForPlatform(
          sourceAsset,
          sourceImage,
          TargetPlatform.android,
          options,
        ),
      );
      results.addAll(
        await _processForPlatform(
          sourceAsset,
          sourceImage,
          TargetPlatform.ios,
          options,
        ),
      );
    } else {
      // Process for specific platform
      results.addAll(
        await _processForPlatform(
          sourceAsset,
          sourceImage,
          targetPlatform,
          options,
        ),
      );
    }

    return results;
  }

  /// Processes image for a specific platform
  Future<List<ProcessedAsset>> _processForPlatform(
    AssetInfo sourceAsset,
    img.Image sourceImage,
    TargetPlatform platform,
    Map<String, dynamic> options,
  ) async {
    final List<ProcessedAsset> results = [];
    final scales = _getScalesForPlatform(platform);

    for (final scale in scales) {
      final processedImage = await _resizeImage(sourceImage, scale);
      final processedFile = await _saveProcessedImage(
        processedImage,
        sourceAsset,
        scale,
        options,
      );

      if (processedFile != null) {
        final processedAsset = ProcessedAsset(
          sourceAsset: sourceAsset,
          processedFile: processedFile,
          targetPlatform: platform,
          scale: scale,
          format: _getOutputFormat(sourceAsset.format, options),
          fileSize: await processedFile.length(),
          fileName: path.basename(processedFile.path),
          metadata: {
            'originalWidth': sourceImage.width,
            'originalHeight': sourceImage.height,
            'processedWidth': processedImage.width,
            'processedHeight': processedImage.height,
            'scale': scale,
          },
        );

        results.add(processedAsset);
      }
    }

    return results;
  }

  /// Loads an image from file
  Future<img.Image?> _loadImage(File file) async {
    try {
      final bytes = await file.readAsBytes();
      return img.decodeImage(bytes);
    } catch (e) {
      stdout.writeln('Error loading image ${file.path}: $e');
      return null;
    }
  }

  /// Resizes image according to the scale factor
  Future<img.Image> _resizeImage(img.Image sourceImage, String scale) async {
    final scaleFactor = _parseScaleFactor(scale);

    if (scaleFactor == 1.0) {
      return sourceImage;
    }

    final newWidth = (sourceImage.width * scaleFactor).round();
    final newHeight = (sourceImage.height * scaleFactor).round();

    return img.copyResize(
      sourceImage,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.cubic,
    );
  }

  /// Saves the processed image to a temporary file
  Future<File?> _saveProcessedImage(
    img.Image processedImage,
    AssetInfo sourceAsset,
    String scale,
    Map<String, dynamic> options,
  ) async {
    try {
      final outputFormat = _getOutputFormat(sourceAsset.format, options);
      final tempDir = Directory.systemTemp.createTempSync(
        'flutter_native_icon_sync',
      );

      final fileName =
          '${sourceAsset.name}_${scale.replaceAll('.', '_')}.${outputFormat.extension}';
      final outputFile = File(path.join(tempDir.path, fileName));

      Uint8List encodedBytes;
      switch (outputFormat) {
        case ImageFormat.png:
          encodedBytes = img.encodePng(processedImage);
          break;
        case ImageFormat.jpeg:
          final quality = options['jpeg_quality'] as int? ?? 85;
          encodedBytes = img.encodeJpg(processedImage, quality: quality);
          break;
        case ImageFormat.webp:
          // WebP encoding might not be available in all versions
          // Fall back to PNG if not supported
          try {
            encodedBytes = img.encodePng(processedImage); // Fallback to PNG
          } catch (e) {
            encodedBytes = img.encodePng(processedImage);
          }
          break;
        default:
          throw UnsupportedError(
            'Unsupported output format: ${outputFormat.extension}',
          );
      }

      await outputFile.writeAsBytes(encodedBytes);
      return outputFile;
    } catch (e) {
      stdout.writeln('Error saving processed image: $e');
      return null;
    }
  }

  /// Gets the appropriate scales for the target platform
  List<String> _getScalesForPlatform(TargetPlatform platform) {
    switch (platform) {
      case TargetPlatform.android:
        return ['1x', '1.5x', '2x', '3x', '4x'];
      case TargetPlatform.ios:
        return ['1x', '2x', '3x'];
      case TargetPlatform.all:
        throw ArgumentError('Cannot get scales for TargetPlatform.all');
    }
  }

  /// Parses scale factor from scale string
  double _parseScaleFactor(String scale) {
    final scaleWithoutX = scale.replaceAll('x', '');
    return double.tryParse(scaleWithoutX) ?? 1.0;
  }

  /// Determines the output format based on source format and options
  ImageFormat _getOutputFormat(
    ImageFormat sourceFormat,
    Map<String, dynamic> options,
  ) {
    final preferredFormat = options['output_format'] as String?;

    if (preferredFormat != null) {
      switch (preferredFormat.toLowerCase()) {
        case 'png':
          return ImageFormat.png;
        case 'jpeg':
        case 'jpg':
          return ImageFormat.jpeg;
        case 'webp':
          return ImageFormat.webp;
      }
    }

    // Default: keep same format, or PNG if unsupported
    switch (sourceFormat) {
      case ImageFormat.png:
      case ImageFormat.jpeg:
      case ImageFormat.webp:
        return sourceFormat;
      default:
        return ImageFormat.png; // Default fallback
    }
  }
}

/// Processor for SVG vector graphics
class SvgAssetProcessor extends BaseAssetProcessor {
  @override
  bool canProcess(ImageFormat format) {
    return format == ImageFormat.svg;
  }

  @override
  List<ImageFormat> getSupportedOutputFormats(ImageFormat inputFormat) {
    return [ImageFormat.png, ImageFormat.pdf]; // PDF for iOS, PNG for fallback
  }

  @override
  Future<List<ProcessedAsset>> processAsset(
    AssetInfo sourceAsset,
    TargetPlatform targetPlatform,
    Map<String, dynamic> options,
  ) async {
    if (!canProcess(sourceAsset.format)) {
      throw UnsupportedError(
        'SvgAssetProcessor cannot process ${sourceAsset.format.extension} files',
      );
    }

    // For now, we'll convert SVG to PNG at different resolutions
    // In a full implementation, this would generate VectorDrawable for Android
    // and PDF assets for iOS

    return _convertSvgToPng(sourceAsset, targetPlatform, options);
  }

  /// Converts SVG to PNG at different resolutions (placeholder implementation)
  Future<List<ProcessedAsset>> _convertSvgToPng(
    AssetInfo sourceAsset,
    TargetPlatform targetPlatform,
    Map<String, dynamic> options,
  ) async {
    // This is a placeholder implementation
    // In a real implementation, you would use a library like flutter_svg
    // or call external tools like inkscape/rsvg-convert

    stdout.writeln(
      'SVG processing not fully implemented yet for ${sourceAsset.fullPath}',
    );
    return [];
  }
}

/// Exception thrown when asset processing fails
class ProcessingException implements Exception {
  final String message;

  const ProcessingException(this.message);

  @override
  String toString() => 'ProcessingException: $message';
}
