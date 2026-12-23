import 'dart:async';
import 'package:flutter/widgets.dart';

/// Opt-in only. Run once after the first frame, on resume, and at local midnight
/// while in the foreground. Call [dispose] to switch back to manual mode.
class IconSchedule {
  IconSchedule({required this.apply, required this.onError}) {
    _listener = AppLifecycleListener(
      onResume: _check,
      onStateChange: (state) {
        if (state != AppLifecycleState.resumed) _timer?.cancel();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  final Future<bool> Function() apply;
  final void Function(Object error, StackTrace trace) onError;
  late final AppLifecycleListener _listener;
  Timer? _timer;
  bool _disposed = false;
  bool _running = false;

  Future<void> _check() async {
    if (_disposed ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _timer?.cancel();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(midnight.difference(now), _check);
    if (_running) return;
    _running = true;
    try {
      await apply();
    } catch (error, trace) {
      if (!_disposed) onError(error, trace);
    } finally {
      _running = false;
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _listener.dispose();
  }
}
