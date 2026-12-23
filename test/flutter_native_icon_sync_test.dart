import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_native_icon_sync/flutter_native_icon_sync.dart';
import 'dart:io';
import 'package:path/path.dart' as path;

void main() {
  group('AssetConfig', () {
    test('should create with default values', () {
      const config = AssetConfig(sourcePath: 'assets/');

      expect(config.sourcePath, equals('assets/'));
      expect(config.platforms, equals(['android', 'ios']));
      expect(config.enableGeneralAssets, isTrue);
      expect(config.enableAppIcon, isTrue);
      expect(config.optimizeImages, isTrue);
      expect(config.incrementalUpdate, isTrue);
    });

    test('should create from map', () {
      final map = {
        'source_path': 'custom_assets/',
        'platforms': ['android'],
        'enable_general_assets': false,
        'optimize_images': false,
      };

      final config = AssetConfig.fromMap(map);

      expect(config.sourcePath, equals('custom_assets/'));
      expect(config.platforms, equals(['android']));
      expect(config.enableGeneralAssets, isFalse);
      expect(config.optimizeImages, isFalse);
    });

    test('should convert to map', () {
      const config = AssetConfig(
        sourcePath: 'test_assets/',
        platforms: ['ios'],
        enableAppIcon: false,
      );

      final map = config.toMap();

      expect(map['source_path'], equals('test_assets/'));
      expect(map['platforms'], equals(['ios']));
      expect(map['enable_app_icon'], isFalse);
    });
  });

  group('ImageFormat enum', () {
    test('should have correct extensions', () {
      expect(ImageFormat.png.extension, equals('png'));
      expect(ImageFormat.jpeg.extension, equals('jpg'));
      expect(ImageFormat.webp.extension, equals('webp'));
      expect(ImageFormat.svg.extension, equals('svg'));
      expect(ImageFormat.pdf.extension, equals('pdf'));
    });

    test('should identify vector formats correctly', () {
      expect(ImageFormat.svg.isVector, isTrue);
      expect(ImageFormat.pdf.isVector, isTrue);
      expect(ImageFormat.png.isVector, isFalse);
      expect(ImageFormat.jpeg.isVector, isFalse);
      expect(ImageFormat.webp.isVector, isFalse);
    });

    test('should identify raster formats correctly', () {
      expect(ImageFormat.png.isRaster, isTrue);
      expect(ImageFormat.jpeg.isRaster, isTrue);
      expect(ImageFormat.webp.isRaster, isTrue);
      expect(ImageFormat.svg.isRaster, isFalse);
      expect(ImageFormat.pdf.isRaster, isFalse);
    });
  });

  group('TargetPlatform enum', () {
    test('should have correct names', () {
      expect(TargetPlatform.android.name, equals('android'));
      expect(TargetPlatform.ios.name, equals('ios'));
      expect(TargetPlatform.all.name, equals('all'));
    });

    test('should identify platform inclusion correctly', () {
      expect(TargetPlatform.android.includesAndroid, isTrue);
      expect(TargetPlatform.android.includesIOS, isFalse);

      expect(TargetPlatform.ios.includesAndroid, isFalse);
      expect(TargetPlatform.ios.includesIOS, isTrue);

      expect(TargetPlatform.all.includesAndroid, isTrue);
      expect(TargetPlatform.all.includesIOS, isTrue);
    });
  });

  group('AssetInfo', () {
    late Directory tempDir;
    late File testFile;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync(
        'flutter_native_icon_sync_test',
      );
      testFile = File(path.join(tempDir.path, 'test_icon.png'));
      await testFile.writeAsBytes([0x89, 0x50, 0x4E, 0x47]); // PNG header
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('should create from file', () {
      final assetInfo = AssetInfo.fromFile(testFile);

      expect(assetInfo.name, equals('test_icon'));
      expect(assetInfo.format, equals(ImageFormat.png));
      expect(assetInfo.extension, equals('png'));
      expect(assetInfo.type, equals(AssetType.general));
      expect(assetInfo.isRaster, isTrue);
      expect(assetInfo.isVector, isFalse);
    });

    test('should handle different file extensions', () {
      final jpegFile = File(path.join(tempDir.path, 'test.jpg'));
      final svgFile = File(path.join(tempDir.path, 'test.svg'));

      expect(AssetInfo.fromFile(jpegFile).format, equals(ImageFormat.jpeg));
      expect(AssetInfo.fromFile(svgFile).format, equals(ImageFormat.svg));
    });

    test('should throw on unsupported format', () {
      final unsupportedFile = File(path.join(tempDir.path, 'test.txt'));

      expect(
        () => AssetInfo.fromFile(unsupportedFile),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('should detect modification correctly', () async {
      final assetInfo = AssetInfo.fromFile(testFile);
      final pastTime = DateTime.now().subtract(const Duration(hours: 1));
      final futureTime = DateTime.now().add(const Duration(hours: 1));

      expect(assetInfo.isModifiedSince(pastTime), isTrue);
      expect(assetInfo.isModifiedSince(futureTime), isFalse);
    });
  });

  group('ConfigParser', () {
    late Directory tempDir;
    late File pubspecFile;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync(
        'flutter_native_icon_sync_test',
      );
      pubspecFile = File(path.join(tempDir.path, 'pubspec.yaml'));
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('should return default config when section is missing', () async {
      await pubspecFile.writeAsString('''
name: test_project
version: 1.0.0

dependencies:
  flutter:
    sdk: flutter
''');

      final parser = ConfigParser(projectRoot: tempDir.path);
      final config = await parser.parseConfig();

      expect(config.sourcePath, equals('assets/'));
      expect(config.platforms, equals(['android', 'ios']));
      expect(config.enableGeneralAssets, isTrue);
    });

    test('should parse custom configuration', () async {
      await pubspecFile.writeAsString('''
name: test_project
version: 1.0.0

dependencies:
  flutter:
    sdk: flutter

flutter_native_icon_sync:
  source_path: "custom_assets/"
  platforms:
    - android
  enable_general_assets: false
''');

      final parser = ConfigParser(projectRoot: tempDir.path);
      final config = await parser.parseConfig();

      expect(config.sourcePath, equals('custom_assets/'));
      expect(config.platforms, equals(['android']));
      expect(config.enableGeneralAssets, isFalse);
    });

    test('should throw on missing pubspec.yaml', () async {
      final parser = ConfigParser(projectRoot: tempDir.path);

      expect(
        () => parser.parseConfig(),
        throwsA(isA<ConfigurationException>()),
      );
    });

    test('should throw on invalid YAML', () async {
      await pubspecFile.writeAsString('invalid: yaml: content: [');

      final parser = ConfigParser(projectRoot: tempDir.path);

      expect(
        () => parser.parseConfig(),
        throwsA(isA<ConfigurationException>()),
      );
    });
  });

  group('ImageAssetProcessor', () {
    test('should handle supported formats', () {
      final processor = ImageAssetProcessor();

      expect(processor.canProcess(ImageFormat.png), isTrue);
      expect(processor.canProcess(ImageFormat.jpeg), isTrue);
      expect(processor.canProcess(ImageFormat.webp), isTrue);
      expect(processor.canProcess(ImageFormat.svg), isFalse);
    });

    test('should provide supported output formats', () {
      final processor = ImageAssetProcessor();
      final outputFormats = processor.getSupportedOutputFormats(
        ImageFormat.png,
      );

      expect(outputFormats, contains(ImageFormat.png));
      expect(outputFormats, contains(ImageFormat.jpeg));
      expect(outputFormats, contains(ImageFormat.webp));
    });
  });

  group('AndroidAdapter', () {
    test('should have correct target platform', () {
      final adapter = AndroidAdapter();
      expect(adapter.targetPlatform, equals(TargetPlatform.android));
    });
  });

  group('IOSAdapter', () {
    test('should have correct target platform', () {
      final adapter = IOSAdapter();
      expect(adapter.targetPlatform, equals(TargetPlatform.ios));
    });
  });
}
