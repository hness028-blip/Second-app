// Owner 1 Jan: who sent which gift stands right of the All / Chat / Gifts tabs, in their row: over no seat, no tab, no message.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/giftfly.dart';
import 'package:second/luckystream.dart';
import 'package:second/fx.dart' show giftByName;

void main() {
  final shot = Platform.environment['LINE_SHOT'], fonts = Platform.environment['LINE_FONTS'];
  final key = GlobalKey();
  Future<void> save(WidgetTester t, String n, double w) async {
    if (shot == null || w != 412) return;
    await t.runAsync(() async {
      final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1080 / w);
      File('$shot/$n.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  for (final w in [320.0, 360.0, 412.0]) {
    final h = w * 2404 / 1080, line = Offset(w * .405, h * .549); // measured on the owner's screenshot, with the owner's search icon
    Future<void> start(WidgetTester t, Widget c) async {
      if (fonts != null) {
        await t.runAsync(() async {
          final r = FontLoader('Roboto');
          for (final f in ['Regular', 'Bold', 'Black', 'BlackItalic']) {
            r.addFont(File('$fonts/Roboto-$f.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
          }
          await r.load();
          await (FontLoader('MaterialIcons')..addFont(File('$fonts/MaterialIcons-Regular.otf').readAsBytes().then((b) => ByteData.sublistView(b)))).load();
        });
      }
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, h);
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(key: key, child: Material(type: MaterialType.transparency, child: Stack(children: [Positioned.fill(child: c)])))));
    }

    Future<void> run(WidgetTester t, int n) async {
      for (var i = 0; i < n; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    void inRow(Rect r) {
      expect(r.left, greaterThanOrEqualTo(line.dx - .5));
      expect(r.right, lessThanOrEqualTo(w - 5.5));
      expect(r.center.dy, closeTo(line.dy, 1));
      expect(r.height, lessThanOrEqualTo(28.5));
    }

    testWidgets('a gift with its own show, phone $w wide', (t) async {
      await start(t, GiftFly(gift: giftByName('Love Swans'), label: 'A very long name of somebody → somebody else with a long name  x99  combo x12', show: Offset(w / 2, h * .72), targets: const [], top: h * .5, line: line, onDone: () {}));
      await run(t, 9);
      expect(t.takeException(), isNull);
      inRow(t.getRect(find.descendant(of: find.byType(GiftLabel), matching: find.byType(Container))));
      // the number is never cut off
      expect(t.renderObject<RenderParagraph>(find.text('  x99  combo x12')).didExceedMaxLines, false);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('small gifts, phone $w wide', (t) async {
      final k = GlobalKey<LuckyStreamLayerState>();
      await start(t, LuckyStreamLayer(key: k));
      for (var i = 0; i < 3; i++) {
        k.currentState!.play(gift: giftByName('Golden Rose Bud'), from: 'Affi', fromPic: '', to: [for (final s in const [.1, .3, .7]) (name: 'P$s', pic: '', at: Offset(w * s, h * .24))], count: 99, combo: 12, won: 5000, times: 5, under: line.dy + 16, line: line);
        await run(t, 2);
      }
      await run(t, 5);
      expect(t.takeException(), isNull);
      expect(find.text('x 99'), findsOneWidget); // one line, not four
      expect(find.text(' +2'), findsOneWidget);
      inRow(t.getRect(find.ancestor(of: find.text('x 99'), matching: find.byType(FittedBox)).first));
      await save(t, 'small', w);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('picture, phone $w wide', (t) async {
      await start(t, GiftFly(gift: giftByName('Love Swans'), label: 'Affi → Rameen  x1', show: Offset(w / 2, h * .72), targets: const [], top: h * .5, line: line, onDone: () {}));
      await run(t, 9);
      inRow(t.getRect(find.descendant(of: find.byType(GiftLabel), matching: find.byType(Container))));
      await save(t, 'big', w);
      await t.pumpWidget(const SizedBox());
    });
  }
}
