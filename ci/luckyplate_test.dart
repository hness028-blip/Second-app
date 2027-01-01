// The "LUCKY GIFT - GOT" plate (owner 1 Jan): on the left, slim, never over the line one types in, and touches go through it.
// WIN_SHOT=<folder> also saves see-through pictures (WIN_FONT: a font file).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/luckystream.dart';
import 'package:second/ui.dart';

void main() {
  for (final (w, h, under, kb) in const [(448.0, 950.0, 573.0, 330.0), (360.0, 720.0, 470.0, 280.0), (412.0, 860.0, 300.0, 300.0)]) {
    testWidgets('$w x $h, mics end at $under', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, h);
      addTearDown(t.view.reset);
      final k = GlobalKey<LuckyStreamLayerState>();
      var sent = 0;
      final key = GlobalKey(), shot = Platform.environment['WIN_SHOT'];
      if (shot != null) {
        await t.runAsync(() async => (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(File(Platform.environment['WIN_FONT']!).readAsBytesSync())))).load());
      }
      Future<void> save(String n) async {
        if (shot == null) return;
        await t.runAsync(() async {
          final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1080 / w);
          File('$shot/plate_${w.toInt()}_$n.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }

      Widget page(bool typing) => MaterialApp(
            home: Material(
              type: MaterialType.transparency,
              child: Stack(children: [
                Positioned(
                  left: 0, right: 0, bottom: typing ? kb : 0, height: 92,
                  child: Row(children: [const Expanded(child: SizedBox(key: Key('field'))), SizedBox(width: 60, height: 92, child: TextButton(onPressed: () => sent++, child: const Text('send')))]),
                ),
                Positioned.fill(child: RepaintBoundary(key: key, child: LuckyStreamLayer(key: k, keep: typing ? kb + 92 : 0))),
              ]),
            ),
          );
      Future<void> wait([int ms = 700]) async {
        for (var i = 0; i < ms ~/ 50; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      }

      await t.pumpWidget(page(false));
      k.currentState!.play(gift: kGifts.first, from: 'Maza', fromPic: '', to: const [(name: 'Ali', pic: '', at: null)], count: 1, won: 700, times: 10, under: under, line: Offset(190, under - 22));
      await wait();
      final plate = find.ancestor(of: find.text('GOT 700'), matching: find.byType(Container)).first;
      var r = t.getRect(plate);
      expect(r.left < 12 && r.right < w / 2, true, reason: '$r');
      expect(r.top > under && r.height <= 28, true); // not over the tabs, slim
      await save('open');
      await t.pumpWidget(page(true)); // the keyboard opens while it stands there
      await wait(200);
      r = t.getRect(plate);
      expect(r.left < 12 && r.right < w / 2, true, reason: '$r');
      expect(r.bottom <= h - kb - 92, true, reason: '$r');
      // the small line "who sent what" stays off the field too, and beside the plate
      final line = t.getRect(find.text('x 1'));
      expect(line.bottom <= h - kb - 92 && line.left > r.right, true, reason: '$line');
      await save('typing');
      await t.tap(find.text('send'));
      expect(sent, 1);
      expect(t.takeException(), null);
      await wait(5000);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
