import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_icon_sync/dynamic_app_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.finvoras/dynamic_app_icon');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'isSupported' => true,
        'current' => 'Mint',
        _ => null,
      };
    });
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    test('select, read and restore on $platform', () async {
      debugDefaultTargetPlatformOverride = platform;
      expect(await DynamicAppIcon.isSupported(), isTrue);
      await DynamicAppIcon.setIcon('Mint');
      expect(await DynamicAppIcon.current(), 'Mint');
      await DynamicAppIcon.reset();
      expect(calls.map((c) => c.method), [
        'isSupported',
        'setIcon',
        'current',
        'setIcon',
      ]);
      expect(calls[1].arguments, 'Mint');
      expect(calls.last.arguments, isNull);
    });
  }

  test('reject invalid names before invoking native code', () async {
    for (final name in ['', ' Mint', 'default']) {
      await expectLater(DynamicAppIcon.setIcon(name), throwsArgumentError);
    }
    expect(calls, isEmpty);
  });

  test('desktop does not invoke native code', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    expect(await DynamicAppIcon.isSupported(), isFalse);
    await expectLater(DynamicAppIcon.reset(), throwsUnsupportedError);
    expect(calls, isEmpty);
  });

  test('prevent simultaneous updates and unlock after native errors', () async {
    final response = Completer<Object?>();
    messenger.setMockMethodCallHandler(channel, (_) => response.future);
    final first = DynamicAppIcon.setIcon('Mint');
    await expectLater(
      DynamicAppIcon.reset(),
      throwsA(isA<PlatformException>().having((e) => e.code, 'code', 'busy')),
    );
    response.completeError(PlatformException(code: 'unknown_icon'));
    await expectLater(
      first,
      throwsA(
        isA<PlatformException>().having((e) => e.code, 'code', 'unknown_icon'),
      ),
    );
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    await DynamicAppIcon.reset();
  });
}
