// Draws the app icon from the app's own brand mark (BrandMark in
// lib/shared/cplus.dart). Only needed when the design changes:
//   flutter test test_screens/draw_icons_test.dart
//   dart run flutter_launcher_icons
//   dart run flutter_native_splash:create
import 'dart:io';
import 'dart:ui' as ui;

import 'package:blood_donation_user/config/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = 1024.0;

/// The drop, [share] of the icon's width, on the wine red unless [bare].
Future<void> _draw(String name, {required double share, Color drop = Colors.white, bool bare = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const box = Rect.fromLTWH(0, 0, _size, _size);
  if (!bare) {
    canvas.drawRect(
      box,
      Paint()
        ..shader = const LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [AppTheme.night, AppTheme.nightEnd]).createShader(box),
    );
  }
  const icon = Icons.water_drop_rounded;
  final text = TextPainter(
    textDirection: TextDirection.ltr,
    text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(fontFamily: icon.fontFamily, fontSize: share == 0 ? 1 : _size * share, color: drop, height: 1)),
  )..layout();
  if (share > 0) text.paint(canvas, Offset((_size - text.width) / 2, (_size - text.height) / 2));
  final image = await recorder.endRecording().toImage(_size.toInt(), _size.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('tool/icons/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  testWidgets('app icons', (tester) async {
    await tester.runAsync(() async {
      final exe = Platform.resolvedExecutable.replaceAll(r'\', '/');
      final artifacts = exe.substring(0, exe.indexOf('/artifacts/') + '/artifacts'.length);
      final bytes = File('$artifacts/material_fonts/materialicons-regular.otf').readAsBytesSync();
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
      await _draw('icon', share: 0.62);
      // Android cuts its own shape out of these two, keeping the middle 2/3.
      await _draw('background', share: 0);
      await _draw('foreground', share: 0.44, bare: true);
      await _draw('splash', share: 0.5, drop: AppTheme.brand, bare: true);
    });
  });
}
