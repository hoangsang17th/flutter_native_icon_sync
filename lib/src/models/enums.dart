/// Represents different types of image assets that can be processed
enum AssetType {
  /// General image assets (icons, images used in both Flutter and native)
  general,

  /// App launcher icons
  launcher,

  /// Notification icons (Android specific)
  notification,

  /// Splash screen images
  splash,

  /// Navigation bar icons
  navigationBar,
}

/// Represents the target platform for asset synchronization
enum TargetPlatform {
  /// Android platform
  android,

  /// iOS platform
  ios,

  /// Both Android and iOS platforms
  all,
}

/// Represents different image formats supported by the package
enum ImageFormat {
  /// PNG format
  png,

  /// JPEG format
  jpeg,

  /// WebP format
  webp,

  /// SVG format (vector graphics)
  svg,

  /// PDF format (iOS vector assets)
  pdf,
}

extension ImageFormatExtension on ImageFormat {
  /// Gets the file extension for this image format
  String get extension {
    switch (this) {
      case ImageFormat.png:
        return 'png';
      case ImageFormat.jpeg:
        return 'jpg';
      case ImageFormat.webp:
        return 'webp';
      case ImageFormat.svg:
        return 'svg';
      case ImageFormat.pdf:
        return 'pdf';
    }
  }

  /// Checks if this format is a vector format
  bool get isVector {
    return this == ImageFormat.svg || this == ImageFormat.pdf;
  }

  /// Checks if this format is a raster/bitmap format
  bool get isRaster {
    return !isVector;
  }
}

/// Extension methods for AssetType enum
extension AssetTypeExtension on AssetType {
  /// Gets the string representation of the asset type
  String get name {
    switch (this) {
      case AssetType.general:
        return 'general';
      case AssetType.launcher:
        return 'launcher';
      case AssetType.notification:
        return 'notification';
      case AssetType.splash:
        return 'splash';
      case AssetType.navigationBar:
        return 'navigation_bar';
    }
  }
}

/// Extension methods for TargetPlatform enum
extension TargetPlatformExtension on TargetPlatform {
  /// Gets the string representation of the target platform
  String get name {
    switch (this) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.ios:
        return 'ios';
      case TargetPlatform.all:
        return 'all';
    }
  }

  /// Checks if this platform includes Android
  bool get includesAndroid {
    return this == TargetPlatform.android || this == TargetPlatform.all;
  }

  /// Checks if this platform includes iOS
  bool get includesIOS {
    return this == TargetPlatform.ios || this == TargetPlatform.all;
  }
}
