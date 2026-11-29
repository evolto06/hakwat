// Writes the PNG launcher icons for Android versions without adaptive icons
// (before 8.0). Newer versions use the vector layers in
// android/app/src/main/res/drawable/ic_launcher_*.xml, which this mirrors.
//
// Run from the project root after changing the mark:
//   flutter test tool/generate_launcher_icons.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hakwat/app/theme.dart';

/// The mark on the 108-unit adaptive-icon grid, matching the vector file.
final _plates = [
  (const Rect.fromLTWH(28, 39, 8, 30), AppColors.done),
  (const Rect.fromLTWH(40, 39, 8, 30), AppColors.done),
  (const Rect.fromLTWH(52, 39, 8, 30), AppColors.accent),
];
const _bar = Rect.fromLTWH(64, 51.5, 16, 5);

/// The part of the 108-unit grid a legacy icon shows: a little more than the
/// 72 units an adaptive icon keeps, so the mark has room inside the tile.
const _crop = Rect.fromLTWH(14, 14, 80, 80);

const _sizes = {
  'mdpi': 48,
  'hdpi': 72,
  'xhdpi': 96,
  'xxhdpi': 144,
  'xxxhdpi': 192,
};

Future<List<int>> _render(int size) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final px = size.toDouble();

  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, px, px),
      Radius.circular(px * 0.22),
    ),
    Paint()..color = AppColors.background,
  );

  final scale = px / _crop.width;
  canvas
    ..scale(scale)
    ..translate(-_crop.left, -_crop.top);
  for (final (rect, color) in _plates) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(3)),
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }
  canvas.drawRRect(
    RRect.fromRectAndRadius(_bar, const Radius.circular(2.5)),
    Paint()
      ..color = AppColors.outline
      ..isAntiAlias = true,
  );

  final image = await recorder.endRecording().toImage(size, size);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('write legacy launcher icons', () async {
    for (final MapEntry(key: density, value: size) in _sizes.entries) {
      final file = File(
        'android/app/src/main/res/mipmap-$density/ic_launcher.png',
      );
      await file.writeAsBytes(await _render(size));
    }
  });
}
