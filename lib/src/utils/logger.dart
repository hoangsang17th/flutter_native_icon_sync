import 'dart:io';
import 'package:logging/logging.dart';

/// A simple logger utility for the Flutter Native Icon Sync package
class SyncLogger {
  static final Logger _logger = Logger('flutter_native_icon_sync');

  /// Initialize the logger with appropriate level and handler
  static void init({bool verbose = false}) {
    Logger.root.level = verbose ? Level.ALL : Level.INFO;
    Logger.root.onRecord.listen((record) {
      stdout.writeln('${record.level.name}: ${record.time}: ${record.message}');
      if (record.error != null) {
        stdout.writeln('Error: ${record.error}');
      }
      if (record.stackTrace != null) {
        stdout.writeln('Stack trace: ${record.stackTrace}');
      }
    });
  }

  /// Log an info message
  static void info(String message) => _logger.info(message);

  /// Log a warning message
  static void warning(String message) => _logger.warning(message);

  /// Log an error message
  static void error(String message, [Object? error, StackTrace? stackTrace]) =>
      _logger.severe(message, error, stackTrace);

  /// Log a debug message
  static void debug(String message) => _logger.fine(message);

  /// Log a verbose/finest message
  static void verbose(String message) => _logger.finest(message);
}
