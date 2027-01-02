// The CP page shows every CP with its real moving design, before anybody takes one (owner 1 Jan).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cpcouple.dart';
import 'package:second/cpfx.dart';
import 'package:second/fx.dart' show myTags;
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
        final serif = Platform.environment['CP_SERIF'];
        if (serif != null) await (FontLoader('serif')..addFont(Future.value(ByteData.sublistView(File(serif).readAsBytesSync())))).load();
      });
    }
    t.view.devicePixelRatio = 2.75;
    t.view.physicalSize = const Size(1080, 2800);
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

    expect(find.byType(CpDemo), findsNWidgets(7));
    expect(t.takeException(), null);
    await film(dir == null ? 6 : 60);
    expect(seen.length, greaterThan(3)); // they move
    for (final type in ['Couple', 'Brother']) {
      await t.tap(find.text(type));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('$type CP'), findsOneWidget);
      expect(find.byType(CpDemo), findsNWidgets(8));
      expect(t.takeException(), null);
      await film(dir == null ? 2 : type == 'Couple' ? 75 : 25);
      await t.tap(find.text(type == 'Couple' ? 'Close' : 'Make CP'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('Make a Brother CP'), findsOneWidget);
    expect(Me.cps, isEmpty); // looking costs nothing and makes nothing
  });

  testWidgets('the Couple Heart is bought once for 50,000, then put on and taken off', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.75;
    addTearDown(t.view.reset);
    Me.name = 'Sana';
    Me.bag = {};
    Me.gold = kCoupleHeartPrice - 1;
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: CoupleHeartCard())));
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }

    final button = find.descendant(of: find.byType(CoupleHeartCard), matching: find.byType(FilledButton));
    await tap(button);
    await tap(find.text('Buy')); // one coin short
    expect(CoupleHeart.mine, false);
    expect(Me.gold, kCoupleHeartPrice - 1);
    expect(myTags()['cpArt'], '');
    Me.gold = kCoupleHeartPrice + 7;
    await tap(button);
    await tap(find.text('Cancel'));
    expect(Me.gold, kCoupleHeartPrice + 7);
    await tap(button);
    await tap(find.text('Buy'));
    expect(Me.gold, 7);
    expect(CoupleHeart.on, true);
    expect(myTags()['cpArt'], 'couple');
    await tap(button); // off: free
    expect(CoupleHeart.on, false);
    expect(myTags()['cpArt'], '');
    await tap(button); // on again: free
    expect(CoupleHeart.on, true);
    expect(Me.gold, 7);
    expect(kCoupleHeartPrice, 50000);
    await t.pump(const Duration(seconds: 5));
  });

  test('one partner with the Couple Heart is enough, and only for a Love CP', () {
    expect(cpCoupleOn({'cpArt': 'couple'}, {}), true);
    expect(cpCoupleOn({'cpArt': ''}, {'cpArt': 'couple'}), true);
    expect(cpCoupleOn({}, {'cpArt': ''}), false);
  });
}
