// Owner 2 Jan: the moving frames in the Store - rented with coins, worn, and gone with the last day.
// STORE_SHOTS=<folder> also saves a picture of the Store's Frame tab.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/me.dart';
import 'package:second/postframe.dart' show isPostFrame;
import 'package:second/roomhome.dart' show canMoveFrame;
import 'package:second/state.dart';
import 'package:second/storeframes.dart';
import 'package:second/svga.dart' show ZipAnim, kFrameOver;
import 'package:shared_preferences/shared_preferences.dart';

/// a real font, so the pictures can be read
Future<void> _font() async {
  final f = File(Platform.environment['STORE_FONT'] ?? '');
  if (!f.existsSync()) return;
  await (FontLoader('Roboto')..addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
  final m = File('${f.parent.path}/MaterialIcons-Regular.otf');
  if (m.existsSync()) await (FontLoader('MaterialIcons')..addFont(m.readAsBytes().then((b) => ByteData.sublistView(b)))).load();
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  final dir = Platform.environment['STORE_SHOTS'] ?? '';
  if (dir.isEmpty) return;
  await t.runAsync(() async {
    final im = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
    File('$dir/$name.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Me.uid = '555555';
    Me.prettyId = '';
    Me.name = 'Ali';
    Me.bag.clear();
    Me.frame = '';
    Me.gold = 0;
  });

  test('every frame on the shelf is complete', () {
    expect(kStoreFrames, isNotEmpty);
    expect(kStoreFrames.map((f) => f.key).toSet().length, kStoreFrames.length);
    expect(kStoreFrames.map((f) => f.name).toSet().length, kStoreFrames.length);
    for (final f in kStoreFrames) {
      expect(File('assets/${f.pic}.png').existsSync(), true, reason: f.pic);
      expect(File('assets/${f.pic}.zip').existsSync(), true, reason: f.pic);
      expect(kFrameOver.contains(f.pic), true, reason: f.pic);
      expect(f.perDay, greaterThan(0));
      expect(isPostFrame(f.key), false);
      expect(pulseFrameItem(f.key)?.name, f.name); // the Bag finds its name
    }
  });

  test('goes off with its last day; others are left alone', () {
    final k = kStoreFrames.first.key;
    Me.frame = k;
    Me.bag[k] = nowSec() + 100;
    Me.expireCheck();
    expect(Me.frame, k);
    Me.bag[k] = nowSec() - 1;
    Me.expireCheck();
    expect(Me.frame, '');
    Me.frame = 'frame_pulse_post_admin';
    Me.expireCheck();
    expect(Me.frame, 'frame_pulse_post_admin');
  });

  testWidgets('room frames come with VIP and are not sold', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(_font);
    Me.vip = 4;
    Me.vipUntil = nowSec() + 1000;
    addTearDown(() => Me.vip = Me.vipUntil = 0);
    expect([for (final f in const ['star', 'emerald', 'rose']) canMoveFrame(f)], [true, false, false]);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(), home: RepaintBoundary(key: key, child: const StorePage())));
    await t.tap(find.text('Room Frame'));
    await t.pump();
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Yours'), findsOneWidget);
    expect(find.text('Free with VIP6'), findsOneWidget);
    expect(find.text('Free with VIP8'), findsOneWidget);
    expect(find.textContaining('/day'), findsNothing);
    await _shot(t, key, 'store-room-frame-tab');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('rent in the Store, wear, find it in the Bag', (t) async {
    t.view.physicalSize = const Size(1080, 2200);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(_font);
    final f = kStoreFrames.first;
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(), home: RepaintBoundary(key: key, child: const StorePage())));
    await t.tap(find.text('Frame'));
    await t.pump();
    final ctx = t.element(find.byType(StorePage));
    await t.runAsync(() async {
      for (final x in kStoreFrames.take(15)) {
        await precacheImage(AssetImage('assets/${x.pic}.png'), ctx);
      }
    });
    await t.pump();
    expect(find.text('New moving frames'), findsOneWidget);
    // only the ones on the screen move, also after scrolling
    int moving() => t.widgetList<ZipAnim>(find.descendant(of: find.byType(ShelfFrame), matching: find.byType(ZipAnim))).length;
    expect(moving(), inInclusiveRange(3, 15));
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await t.pump();
    await t.pump();
    expect(moving(), inInclusiveRange(3, 15));
    // the VIP and SVIP frames further down too: none moves that nobody sees
    expect(find.descendant(of: find.byType(StorePage), matching: find.byWidgetPredicate((w) => w is ZipAnim && w.asset.contains('frame_pulse_'))).evaluate().length, moving());
    await t.drag(find.byType(ListView).first, const Offset(0, 1500));
    await t.pump();
    await t.pump();
    await _shot(t, key, 'store-frame-tab');

    Future<void> rent7() async {
      await t.tap(find.text(f.name).first);
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await t.tap(find.textContaining('7 days'));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    await rent7(); // no coins: nothing happens
    expect(Me.owned(f.key), false);
    expect(Me.frame, '');
    Me.gold = f.perDay * 7;
    await rent7();
    expect(Me.gold, 0);
    expect(Me.daysLeft(f.key), inInclusiveRange(7, 8));
    expect(Me.frame, f.key);
    expect(wearing(f.key, 'frame'), true);

    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(), home: const BagPage()));
    await t.tap(find.text('Frame'));
    await t.pump();
    expect(find.text(f.name), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });
}
