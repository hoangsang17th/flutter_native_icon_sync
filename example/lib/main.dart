import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_icon_sync/dynamic_app_icon.dart';

void main() => runApp(const MaterialApp(home: IconDemo()));

class IconDemo extends StatefulWidget {
  const IconDemo({super.key});
  @override
  State<IconDemo> createState() => _IconDemoState();
}

class _IconDemoState extends State<IconDemo> {
  bool _busy = false;
  String _message = 'Choose an icon';

  Future<void> _choose(String? name) async {
    setState(() => _busy = true);
    try {
      if (!await DynamicAppIcon.isSupported()) {
        _message = 'Check platform support and icon configuration';
        return;
      }
      if (name == null) {
        await DynamicAppIcon.reset();
      } else {
        await DynamicAppIcon.setIcon(name);
      }
      _message = await DynamicAppIcon.current() ?? 'Primary';
    } on PlatformException catch (e) {
      _message = e.message ?? e.code;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_message),
          FilledButton(
            onPressed: _busy ? null : () => _choose('NisNavy'),
            child: const Text('Navy'),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _choose(null),
            child: const Text('Primary'),
          ),
        ],
      ),
    ),
  );
}
