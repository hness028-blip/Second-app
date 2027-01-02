// The eight frames out of the owner's video (1 Jan), without the SVIP wording: 4 seconds, over the photo, on a mic and big.
// FRAMES8_SHOTS=<folder> also saves a picture of them.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/me.dart';
import 'package:second/svga.dart';

void main() {
  const all = ['frame_pulse_v1', 'frame_pulse_v2', 'frame_pulse_v3', 'frame_pulse_v4', 'frame_pulse_v5', 'frame_pulse_v6', 'frame_pulse_v7', 'frame_pulse_v8'];
  test('pictures, hole, over the photo', () {
    for (final f in all) {
      final z = ZipDecoder().decodeBytes(File('assets/$f.zip').readAsBytesSync());
      expect(z.files.length, 40);
      expect(File('assets/$f.png').existsSync(), true);
      expect(kFrameHole[f]!.length, 3);
      expect(kFrameOver.contains(f), true);
    }
  });

  testWidgets('on a mic and big', (t) async {
    t.view.physicalSize = const Size(1200, 1560);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final k = GlobalKey();
    Widget face(double d) => Container(width: d, height: d, color: const Color(0xFF7FB2E5), alignment: Alignment.center, child: Icon(Icons.person, size: d * 0.8, color: Colors.white));
    await t.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: k,
        child: ColoredBox(
          color: const Color(0xFF1B1530),
          child: Wrap(spacing: 20, runSpacing: 30, children: [
            for (final f in all)
              SizedBox(
                width: 280,
                height: 360,
                child: Column(children: [
                  HoleFrame(frame: f, size: 240, child: face),
                  const SizedBox(height: 30),
                  HoleFrame(frame: f, size: 60, bigPhoto: true, child: face),
                ]),
              ),
          ]),
        ),
      ),
    ));
    // until every still picture has given way to the moving one
    bool still() => t.widgetList<RawImage>(find.byType(RawImage)).any((r) => r.image == null || r.image!.width == 320);
    for (var i = 0; i < 100 && still(); i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(still(), false);
    expect(find.byType(RawImage), findsNWidgets(16));
    final a = {for (final r in t.widgetList<RawImage>(find.byType(RawImage))) r.image};
    await t.pump(const Duration(seconds: 1));
    final b = {for (final r in t.widgetList<RawImage>(find.byType(RawImage))) r.image};
    expect(a.intersection(b), isEmpty); // every one of them moves
    final out = Platform.environment['FRAMES8_SHOTS'];
    if (out != null) {
      await t.runAsync(() async {
        final im = await (k.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage();
        final d = await im.toByteData(format: ui.ImageByteFormat.png);
        File('$out/frames8.png').writeAsBytesSync(d!.buffer.asUint8List());
      });
    }
    await t.pumpWidget(const SizedBox());
  });
}
