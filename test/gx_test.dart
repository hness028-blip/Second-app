// Draws the full-room gifts exactly as the app does and writes the pictures into the build log (base64),
// so they can be looked at before an APK goes out. Run with --enable-impeller: phones use Impeller.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/gxshow.dart';

Future<ui.Image> _frame(String f, int n) async {
  final c = await ui.instantiateImageCodec(File('assets/$f').readAsBytesSync());
  late ui.Image i;
  for (var k = 0; k <= n; k++) {
    i = (await c.getNextFrame()).image;
  }
  return i;
}

void main() {
  testWidgets('gx', (t) async {
    await t.runAsync(() async {
      const w = 216.0, h = 288.0;
      final names = ['flame', 'pearl', 'storm', 'king', 'volt', 'vintage', 'plane', 'tiger', 'macaw', 'heli'];
      final rec = ui.PictureRecorder();
      final cv = Canvas(rec);
      cv.drawRect(const Rect.fromLTWH(0, 0, w * 5, h * 2), Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(w * 5, h * 2), [const Color(0xFF7A2A55), const Color(0xFF1C4A6A)]));
      for (var i = 0; i < names.length; i++) {
        final c = await _frame('gx_${names[i]}_c.webp', 38), a = await _frame('gx_${names[i]}_a.webp', 38);
        cv.save();
        cv.translate((i % 5) * w, (i ~/ 5) * h);
        gxPainter(c, a, 1.9, names[i]).paint(cv, const Size(w, h));
        cv.restore();
      }
      final img = await rec.endRecording().toImage((w * 5).toInt(), (h * 2).toInt());
      final png = (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final b = base64Encode(png);
      // ignore: avoid_print
      print('GXBEGIN');
      for (var k = 0; k < b.length; k += 900) {
        // ignore: avoid_print
        print('GX:${b.substring(k, k + 900 > b.length ? b.length : k + 900)}');
      }
    });
  }, timeout: const Timeout(Duration(minutes: 4)));
}
