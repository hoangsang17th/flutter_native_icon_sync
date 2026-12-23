import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Manages launcher icons bundled by the host application.
abstract final class DynamicAppIcon {
  static const _channel = MethodChannel('com.finvoras/dynamic_app_icon');
  static bool _busy = false;

  /// Platform check only. Use [isSupported] to also check native configuration.
  static bool get isMobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<bool> isSupported() async =>
      isMobile && (await _channel.invokeMethod<bool>('isSupported') ?? false);

  /// The current alternate name, or null for the original icon.
  static Future<String?> current() {
    _checkPlatform();
    return _channel.invokeMethod<String>('current');
  }

  /// Uses the exact iOS asset name or Android launcher metadata value.
  static Future<void> setIcon(String name) async {
    if (name.isEmpty || name.trim() != name || name == 'default') {
      throw ArgumentError.value(
        name,
        'name',
        'Expected an alternate icon name',
      );
    }
    await _change(name);
  }

  static Future<void> reset() => _change(null);

  static Future<void> _change(String? name) async {
    _checkPlatform();
    if (_busy) {
      throw PlatformException(code: 'busy', message: 'Icon change in progress');
    }
    _busy = true;
    try {
      await _channel.invokeMethod<void>('setIcon', name);
    } finally {
      _busy = false;
    }
  }

  static void _checkPlatform() {
    if (!isMobile) throw UnsupportedError('App icons require Android or iOS');
  }
}
