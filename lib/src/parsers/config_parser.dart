import 'dart:io';
import 'package:yaml/yaml.dart';
import 'package:path/path.dart' as path;
import '../models/asset_config.dart';

/// Parses configuration from pubspec.yaml for flutter_native_icon_sync
class ConfigParser {
  /// The path to the Flutter project root
  final String projectRoot;

  /// The parsed pubspec.yaml content
  late final YamlMap _pubspecContent;

  ConfigParser({required this.projectRoot});

  /// Parses the configuration from pubspec.yaml
  /// Returns a default configuration if flutter_native_icon_sync section is not found
  Future<AssetConfig> parseConfig() async {
    await _loadPubspecYaml();

    final syncConfig = _pubspecContent['flutter_native_icon_sync'];

    if (syncConfig == null) {
      stdout.writeln(
        'No flutter_native_icon_sync configuration found in pubspec.yaml. Using defaults.',
      );
      return _getDefaultConfig();
    }

    if (syncConfig is! YamlMap) {
      throw ConfigurationException(
        'flutter_native_icon_sync configuration must be a map in pubspec.yaml',
      );
    }

    return _parseAssetConfig(syncConfig);
  }

  /// Loads and parses the pubspec.yaml file
  Future<void> _loadPubspecYaml() async {
    final pubspecFile = File(path.join(projectRoot, 'pubspec.yaml'));

    if (!await pubspecFile.exists()) {
      throw ConfigurationException(
        'pubspec.yaml not found in project root: $projectRoot',
      );
    }

    try {
      final content = await pubspecFile.readAsString();
      _pubspecContent = loadYaml(content) as YamlMap;
    } catch (e) {
      throw ConfigurationException('Failed to parse pubspec.yaml: $e');
    }
  }

  /// Parses AssetConfig from the YAML configuration
  AssetConfig _parseAssetConfig(YamlMap config) {
    try {
      // Convert YamlMap to regular Map for easier processing
      final configMap = _yamlMapToMap(config);
      return AssetConfig.fromMap(configMap);
    } catch (e) {
      throw ConfigurationException(
        'Invalid configuration in flutter_native_icon_sync section: $e',
      );
    }
  }

  /// Returns a default configuration
  AssetConfig _getDefaultConfig() {
    return AssetConfig(
      sourcePath: 'assets/',
      platforms: ['android', 'ios'],
      enableGeneralAssets: true,
      enableAppIcon: true,
      android: const AndroidConfig(),
      ios: const IOSConfig(),
    );
  }

  /// Recursively converts YamlMap to regular Map
  dynamic _yamlMapToMap(dynamic yaml) {
    if (yaml is YamlMap) {
      return yaml.map(
        (key, value) => MapEntry(key.toString(), _yamlMapToMap(value)),
      );
    } else if (yaml is YamlList) {
      return yaml.map(_yamlMapToMap).toList();
    } else {
      return yaml;
    }
  }

  /// Validates that the configuration paths exist
  Future<void> validateConfig(AssetConfig config) async {
    await _validateSourcePath(config.sourcePath);
    await _validatePlatformDirectories(config.platforms);
  }

  /// Validates that the source path exists
  Future<void> _validateSourcePath(String sourcePath) async {
    final fullPath = path.isAbsolute(sourcePath)
        ? sourcePath
        : path.join(projectRoot, sourcePath);

    final sourceDir = Directory(fullPath);
    if (!await sourceDir.exists()) {
      throw ConfigurationException('Source path does not exist: $sourcePath');
    }
  }

  /// Validates that the platform directories exist (android/ios)
  Future<void> _validatePlatformDirectories(List<String> platforms) async {
    for (final platform in platforms) {
      switch (platform.toLowerCase()) {
        case 'android':
          await _validateAndroidDirectory();
          break;
        case 'ios':
          await _validateIOSDirectory();
          break;
        default:
          throw ConfigurationException(
            'Unsupported platform: $platform. Supported: android, ios',
          );
      }
    }
  }

  /// Validates that the Android directory structure exists
  Future<void> _validateAndroidDirectory() async {
    final androidDir = Directory(path.join(projectRoot, 'android'));
    if (!await androidDir.exists()) {
      throw ConfigurationException(
        'Android directory not found. Make sure this is a Flutter project with Android support.',
      );
    }

    final appDir = Directory(path.join(projectRoot, 'android', 'app'));
    if (!await appDir.exists()) {
      throw ConfigurationException(
        'Android app directory not found at android/app/',
      );
    }
  }

  /// Validates that the iOS directory structure exists
  Future<void> _validateIOSDirectory() async {
    final iosDir = Directory(path.join(projectRoot, 'ios'));
    if (!await iosDir.exists()) {
      throw ConfigurationException(
        'iOS directory not found. Make sure this is a Flutter project with iOS support.',
      );
    }

    final runnerDir = Directory(path.join(projectRoot, 'ios', 'Runner'));
    if (!await runnerDir.exists()) {
      throw ConfigurationException(
        'iOS Runner directory not found at ios/Runner/',
      );
    }
  }

  /// Gets the full path for the source directory
  String getFullSourcePath(String sourcePath) {
    return path.isAbsolute(sourcePath)
        ? sourcePath
        : path.join(projectRoot, sourcePath);
  }

  /// Gets the full path for Android resources
  String getAndroidResourcePath(AndroidConfig androidConfig) {
    return path.join(
      projectRoot,
      'android',
      'app',
      'src',
      'main',
      androidConfig.resourcePath,
    );
  }

  /// Gets the full path for iOS assets
  String getIOSAssetsPath(IOSConfig iosConfig) {
    return path.join(projectRoot, 'ios', 'Runner', iosConfig.assetsPath);
  }

  /// Gets project name from pubspec.yaml
  String getProjectName() {
    final name = _pubspecContent['name'];
    if (name == null || name.toString().isEmpty) {
      throw ConfigurationException('Project name not found in pubspec.yaml');
    }
    return name.toString();
  }

  /// Gets Flutter assets declared in pubspec.yaml
  List<String> getFlutterAssets() {
    final flutter = _pubspecContent['flutter'];
    if (flutter is! YamlMap) {
      return [];
    }

    final assets = flutter['assets'];
    if (assets is! YamlList) {
      return [];
    }

    return assets.map((asset) => asset.toString()).toList();
  }
}

/// Exception thrown when there's an issue with configuration
class ConfigurationException implements Exception {
  final String message;

  const ConfigurationException(this.message);

  @override
  String toString() => 'ConfigurationException: $message';
}
