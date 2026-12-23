import 'package:flutter/widgets.dart';
import 'package:flutter_native_icon_sync/icon_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('schedule follows foreground lifecycle and manual opt-out', (
    tester,
  ) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var calls = 0;
    var errors = 0;
    final schedule = IconSchedule(
      apply: () async {
        calls++;
        if (calls == 2) throw StateError('unsupported');
        return true;
      },
      onError: (_, trace) => errors++,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(calls, 1);
    Future<void> resume() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
    }

    await resume();
    expect(calls, 2);
    expect(errors, 1);
    schedule.dispose();
    await resume();
    expect(calls, 2);
  });
}
