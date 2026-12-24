# Changelog

## 0.3.0

- Audit resource groups, decoded PNG duplicates and disk usage.
- Import a shared launcher image into a separate migration draft.
- Prune explicitly selected legacy icon groups with reference checks, dry runs and verified backups.

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0]

- Merge the Android/iOS runtime plugin into flutter_native_icon_sync.
- Add generate, doctor, clean, dry runs and hash-checked ownership tracking.
- Generate typed icon selection, build flavors, calendar rules and optional lifecycle scheduling.
- Keep the 0.1 sync command for legacy configs with destructive cleanup disabled.

## [0.1.0] - 2024-09-25

### Added
- Initial release of flutter_native_icon_sync package
- Multi-resolution asset generation for Android (mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi) and iOS (1x, 2x, 3x)
- Support for PNG, JPEG, WebP, and SVG image formats
- Android Adaptive Icons support with foreground/background layers
- iOS Alternate Icons support for multiple app icon sets
- Incremental synchronization to process only changed assets
- Command-line interface with comprehensive options
- SVG to Android VectorDrawable conversion (basic implementation)
- SVG to iOS PDF assets conversion (basic implementation)
- Flexible configuration via pubspec.yaml
- Image optimization capabilities
- Comprehensive error handling and logging
- Example project demonstrating all features
- Extensive unit tests covering core functionality
- Detailed documentation and usage examples

### Features
- **SyncManager**: Core orchestration of asset synchronization process
- **ConfigParser**: Reads and validates configuration from pubspec.yaml
- **ImageAssetProcessor**: Processes raster images (PNG, JPEG, WebP)
- **SvgAssetProcessor**: Handles SVG vector graphics (placeholder implementation)
- **AndroidAdapter**: Writes assets to Android resource directories
- **IOSAdapter**: Creates iOS image sets with Contents.json
- **CLI Tool**: Command-line interface for easy integration
- **Asset Models**: Comprehensive data models for asset information
- **Platform Support**: Full Android and iOS native resource generation

### Configuration Options
- Source path configuration
- Platform targeting (Android, iOS, or both)
- Format support selection
- Image optimization settings
- Incremental update control
- Android-specific settings (densities, adaptive icons, vector drawables)
- iOS-specific settings (scales, alternate icons, PDF assets)

### Developer Experience
- Simple CLI commands for quick synchronization
- Verbose output for debugging
- Error messages with actionable guidance
- Integration examples for CI/CD pipelines
- Comprehensive documentation with examples
- Example project for learning and testing

### Technical Implementation
- Modular architecture with clear separation of concerns
- Extensible processor system for different file formats
- Platform-agnostic asset processing with specialized adapters
- Efficient file system operations with change detection
- Memory-efficient image processing
- Robust error handling and recovery

### Known Limitations
- SVG to VectorDrawable conversion is basic (placeholder implementation)
- WebP encoding falls back to PNG in some cases
- Limited SVG feature support for complex graphics
- No support for animated assets
- No built-in image compression beyond basic optimization

### Future Plans
- Enhanced SVG processing with full VectorDrawable generation
- Support for animated assets (GIFs, Lottie)
- Advanced image optimization with external tools
- Web and Desktop platform support
- Notification icons and splash screen assets
- Integration with popular design tools
- Performance improvements for large asset sets

## [Unreleased]

### Planned
- Full SVG to VectorDrawable conversion implementation
- Enhanced image optimization with external tools
- Support for Web and Desktop platforms
- Notification icons and splash screen asset types
- Integration with design tools (Figma, Sketch)
- Performance optimizations for large asset libraries
- Advanced CLI features (watch mode, interactive config)
