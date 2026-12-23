/// Configuration model for asset synchronization
class AssetConfig {
  /// The source directory for assets (relative to project root)
  final String sourcePath;

  /// The target platforms (android, ios, or both)
  final List<String> platforms;

  /// Whether to include general image assets synchronization
  final bool enableGeneralAssets;

  /// Whether to include app icon launcher synchronization
  final bool enableAppIcon;

  /// Configuration specific to Android
  final AndroidConfig? android;

  /// Configuration specific to iOS
  final IOSConfig? ios;

  /// Supported image formats
  final List<String> supportedFormats;

  /// Whether to optimize image sizes
  final bool optimizeImages;

  /// Whether to perform incremental updates (only process changed files)
  final bool incrementalUpdate;

  const AssetConfig({
    required this.sourcePath,
    this.platforms = const ['android', 'ios'],
    this.enableGeneralAssets = true,
    this.enableAppIcon = true,
    this.android,
    this.ios,
    this.supportedFormats = const ['png', 'jpg', 'jpeg', 'webp', 'svg'],
    this.optimizeImages = true,
    this.incrementalUpdate = true,
  });

  factory AssetConfig.fromMap(Map<String, dynamic> map) {
    return AssetConfig(
      sourcePath: map['source_path'] ?? 'assets/',
      platforms: List<String>.from(map['platforms'] ?? ['android', 'ios']),
      enableGeneralAssets: map['enable_general_assets'] ?? true,
      enableAppIcon: map['enable_app_icon'] ?? true,
      android: map['android'] != null
          ? AndroidConfig.fromMap(Map<String, dynamic>.from(map['android']))
          : null,
      ios: map['ios'] != null
          ? IOSConfig.fromMap(Map<String, dynamic>.from(map['ios']))
          : null,
      supportedFormats: List<String>.from(
        map['supported_formats'] ?? ['png', 'jpg', 'jpeg', 'webp', 'svg'],
      ),
      optimizeImages: map['optimize_images'] ?? true,
      incrementalUpdate: map['incremental_update'] ?? true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'source_path': sourcePath,
      'platforms': platforms,
      'enable_general_assets': enableGeneralAssets,
      'enable_app_icon': enableAppIcon,
      'android': android?.toMap(),
      'ios': ios?.toMap(),
      'supported_formats': supportedFormats,
      'optimize_images': optimizeImages,
      'incremental_update': incrementalUpdate,
    };
  }

  @override
  String toString() {
    return 'AssetConfig(sourcePath: $sourcePath, platforms: $platforms, '
        'enableGeneralAssets: $enableGeneralAssets, enableAppIcon: $enableAppIcon)';
  }
}

/// Android-specific configuration
class AndroidConfig {
  /// The target resource directory (relative to android/app/src/main/)
  final String resourcePath;

  /// Configuration for Adaptive Icons
  final AdaptiveIconConfig? adaptiveIcon;

  /// Whether to generate VectorDrawable from SVG
  final bool generateVectorDrawable;

  /// Density configurations for multi-resolution assets
  final List<String> densities;

  const AndroidConfig({
    this.resourcePath = 'res/',
    this.adaptiveIcon,
    this.generateVectorDrawable = true,
    this.densities = const ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'],
  });

  factory AndroidConfig.fromMap(Map<String, dynamic> map) {
    return AndroidConfig(
      resourcePath: map['resource_path'] ?? 'res/',
      adaptiveIcon: map['adaptive_icon'] != null
          ? AdaptiveIconConfig.fromMap(
              Map<String, dynamic>.from(map['adaptive_icon']),
            )
          : null,
      generateVectorDrawable: map['generate_vector_drawable'] ?? true,
      densities: List<String>.from(
        map['densities'] ?? ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'],
      ),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'resource_path': resourcePath,
      'adaptive_icon': adaptiveIcon?.toMap(),
      'generate_vector_drawable': generateVectorDrawable,
      'densities': densities,
    };
  }
}

/// iOS-specific configuration
class IOSConfig {
  /// The target assets directory (relative to ios/Runner/)
  final String assetsPath;

  /// Configuration for alternate app icons
  final List<AlternateIconConfig> alternateIcons;

  /// Whether to generate PDF vector assets from SVG
  final bool generatePdfAssets;

  /// Scale factors for multi-resolution assets
  final List<String> scales;

  const IOSConfig({
    this.assetsPath = 'Assets.xcassets/',
    this.alternateIcons = const [],
    this.generatePdfAssets = true,
    this.scales = const ['1x', '2x', '3x'],
  });

  factory IOSConfig.fromMap(Map<String, dynamic> map) {
    return IOSConfig(
      assetsPath: map['assets_path'] ?? 'Assets.xcassets/',
      alternateIcons:
          (map['alternate_icons'] as List<dynamic>?)
              ?.map(
                (e) =>
                    AlternateIconConfig.fromMap(Map<String, dynamic>.from(e)),
              )
              .toList() ??
          [],
      generatePdfAssets: map['generate_pdf_assets'] ?? true,
      scales: List<String>.from(map['scales'] ?? ['1x', '2x', '3x']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'assets_path': assetsPath,
      'alternate_icons': alternateIcons.map((e) => e.toMap()).toList(),
      'generate_pdf_assets': generatePdfAssets,
      'scales': scales,
    };
  }
}

/// Configuration for Android Adaptive Icons
class AdaptiveIconConfig {
  /// Path to the foreground layer image
  final String? foregroundPath;

  /// Path to the background layer image
  final String? backgroundPath;

  /// Background color (if not using background image)
  final String? backgroundColor;

  /// Whether the foreground should be monochrome
  final bool monochromeIcon;

  const AdaptiveIconConfig({
    this.foregroundPath,
    this.backgroundPath,
    this.backgroundColor,
    this.monochromeIcon = false,
  });

  factory AdaptiveIconConfig.fromMap(Map<String, dynamic> map) {
    return AdaptiveIconConfig(
      foregroundPath: map['foreground_path'],
      backgroundPath: map['background_path'],
      backgroundColor: map['background_color'],
      monochromeIcon: map['monochrome_icon'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'foreground_path': foregroundPath,
      'background_path': backgroundPath,
      'background_color': backgroundColor,
      'monochrome_icon': monochromeIcon,
    };
  }
}

/// Configuration for iOS Alternate Icons
class AlternateIconConfig {
  /// The name/identifier for this alternate icon
  final String name;

  /// Path to the icon image
  final String path;

  /// Description of this alternate icon
  final String? description;

  const AlternateIconConfig({
    required this.name,
    required this.path,
    this.description,
  });

  factory AlternateIconConfig.fromMap(Map<String, dynamic> map) {
    return AlternateIconConfig(
      name: map['name'],
      path: map['path'],
      description: map['description'],
    );
  }

  Map<String, dynamic> toMap() {
    return {'name': name, 'path': path, 'description': description};
  }
}
