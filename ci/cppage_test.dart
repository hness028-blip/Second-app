// The CP page shows every CP with its real moving design, before anybody takes one (owner 1 Jan).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cpfx.dart';
import 'package:second/state.dart';
import 'package:second/vibe.dart';

void main() {
  testWidgets('all CP designs on the page, a tap shows one big, its button goes on to making it', (t) async {
    final dir = Platform.environment['CP_SHOTS'], fonts = Platform.environment['CP_FONTS'];
    if (fonts != null) {
      await t.runAsync(() async {
        for (final f in [('Roboto', 'Roboto-Regular.ttf'), ('Roboto', 'Roboto-Bold.ttf'), ('Roboto', 'Roboto-Black.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
          final b = File('$fonts/${f.$2}').readAsBytesSync();
          await (FontLoader(f.$1)..addFont(Future.value(ByteData.sublistView(b)))).load();
        }
      });
    }
    t.view.devicePixelRatio = 2.75;
    t.view.physicalSize = const Size(1080, 1920);
    addTearDown(t.view.reset);
    Me.name = 'Sana';
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
        key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark().copyWith(textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Roboto')), home: const CpPage())));
    for (var k = 0; k < 14; k++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 10));
    }
    var n = 0;
    final seen = <int>{};
    Future<void> film(int frames) async {
      for (var k = 0; k < frames; k++) {
        await t.pump(const Duration(milliseconds: 67));
        await t.runAsync(() async {
          await Future.delayed(const Duration(milliseconds: 12));
          final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: dir == null ? 0.5 : 2.75);
          final raw = (await im.toByteData())!;
          seen.add(Object.hashAll([for (var i = 0; i < raw.lengthInBytes ~/ 4; i += 41) raw.getUint32(i * 4)]));
          if (dir != null) File('$dir/p${(n++).toString().padLeft(3, '0')}.rgba').writeAsBytesSync(raw.buffer.asUint8List());
        });
      }
    }

    expect(find.byType(CpDemo), findsNWidgets(6));
    expect(t.takeException(), null);
    await film(dir == null ? 6 : 60);
    expect(seen.length, greaterThan(3)); // they move
    for (final type in ['Couple', 'Brother']) {
      await t.tap(find.text(type));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('$type CP'), findsOneWidget);
      expect(find.byType(CpDemo), findsNWidgets(7));
      expect(t.takeException(), null);
      await film(dir == null ? 2 : type == 'Couple' ? 75 : 25);
      await t.tap(find.text(type == 'Couple' ? 'Close' : 'Make CP'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('Make a Brother CP'), findsOneWidget);
    expect(Me.cps, isEmpty); // looking costs nothing and makes nothing
  });
}
