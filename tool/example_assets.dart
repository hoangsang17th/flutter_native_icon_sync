import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  if (!File('native_icons.yaml').existsSync()) {
    throw StateError('Run from the example directory.');
  }
  final colors = {
    'icons/app': img.ColorRgb8(15, 122, 95),
    'icons/navy': img.ColorRgb8(10, 29, 64),
    'icons/dev': img.ColorRgb8(120, 47, 145),
    'images/brand': img.ColorRgb8(10, 98, 155),
  };
  for (final item in colors.entries) {
    final file = File('assets/${item.key}.png');
    if (file.existsSync()) continue;
    final canvas = img.Image(width: 1024, height: 1024);
    img.fill(canvas, color: item.value);
    img.fillCircle(
      canvas,
      x: 512,
      y: 512,
      radius: 276,
      color: img.ColorRgb8(255, 255, 255),
    );
    img.fillCircle(canvas, x: 512, y: 512, radius: 145, color: item.value);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(img.encodePng(canvas));
  }
}
