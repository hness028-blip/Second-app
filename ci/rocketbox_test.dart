// The Treasure Rocket boxes (owner 31 Dec): four rockets that fly, at least 8 different things in every box, everybody gets another one.
// BOX_SHOTS=<folder> also saves pictures of the box and of the prizes.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/flavor.dart';
import 'package:second/giftsound.dart';
import 'package:second/rocketbox.dart';
import 'package:second/state.dart';
import 'package:second/swirlshow.dart';
import 'package:second/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('what is in the boxes', () {
    for (var b = 0; b < 4; b++) {
      final all = boxPrizes(b); // throws when something is not in the Store / Bag
      expect(all.length, greaterThanOrEqualTo(8));
      expect(all.map((p) => p.item.key).toSet().length, all.length);
      expect(all.map((p) => p.slot).toSet(), containsAll(['car', 'frame', 'seat', 'wave', 'badge', 'plate', 'ncolor']));
      Me.bag.clear();
      final got = drawPrizes(b, kOpenerGets, Random(b));
      expect(got.map((p) => p.item.key).toSet().length, kOpenerGets);
      for (final p in got) {
        p.give();
        expect(Me.daysLeft(p.item.key), greaterThanOrEqualTo(p.n));
      }
      // the next one brings things I do not have yet
      expect(drawPrizes(b, kOpenerGets).any((p) => got.any((g) => g.item.key == p.item.key)), false);
      Me.bag.clear();
      final r = Random(7), seen = <String>{};
      for (var i = 0; i < 300; i++) {
        final p = drawRain(b, r);
        if (p.slot == 'coins') expect(p.n, inInclusiveRange(kRainCoins[b] * kCoinX ~/ 2, kRainCoins[b] * kCoinX));
        seen.add(p.item.key);
      }
      expect(seen.length, all.length + 1);
    }
    expect([0, 20000, 100000, 1999999, 9000000].map(rocketStage), [0, 1, 2, 3, 3]);
  });

  test('a won VIP frame goes off when its days are over', () {
    Me.bag.clear();
    Me.frame = 'frame_pulse_svip5';
    Me.bag['frame_pulse_svip5'] = nowSec() + 100;
    Me.expireCheck();
    expect(Me.frame, 'frame_pulse_svip5');
    Me.bag['frame_pulse_svip5'] = nowSec() - 100;
    Me.expireCheck();
    expect(Me.frame, '');
    Me.bag.clear();
  });

  testWidgets('films and sounds', (t) async {
    await t.runAsync(() async {
      var before = 0;
      for (final e in kBoxFilm.entries) {
        expect(File('assets/snd/${GiftSound.of(Gift('x', e.key, 0))}.mp3').existsSync(), true);
        expect(GiftSound.of(Gift('x', e.key, 0)), e.key);
        expect(e.value, greaterThan(before)); // each flies longer than the one before
        before = e.value;
        final f = File('assets/${e.key}.webp');
        if (!f.existsSync()) continue; // already in the pack
        final c = await ui.instantiateImageCodec(f.readAsBytesSync());
        var ms = 0;
        for (var i = 0; i < c.frameCount; i++) {
          final n = await c.getNextFrame();
          ms += n.duration.inMilliseconds;
          n.image.dispose();
        }
        expect(e.value, inInclusiveRange(ms - 60, ms), reason: e.key);
      }
    });
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('the box and the prizes on a phone', (t) async {
    SharedPreferences.setMockInitialValues({});
    Me.name = 'Ayesha';
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = const Size(392 * 2, 860 * 2);
    addTearDown(t.view.reset);
    final dir = Platform.environment['BOX_SHOTS'];
    if (dir != null) {
      // letters in the pictures
      await t.runAsync(() async {
        for (final f in (Platform.environment['BOX_FONTS'] ?? '').split(',').where((f) => f.contains('='))) {
          final b = File(f.split('=')[1]).readAsBytesSync();
          await (FontLoader(f.split('=')[0])..addFont(Future.value(ByteData.sublistView(b)))).load();
        }
      });
    }
    final key = GlobalKey();
    Future<void> shot(String n) async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 120)));
        await t.pump(const Duration(milliseconds: 200));
      }
      if (dir == null) return;
      await t.runAsync(() async {
        final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
        File('$dir/$n.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }

    for (final (i, week) in [5000, 60000, 300000, 2500000].indexed) {
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          key: ValueKey(i),
          debugShowCheckedModeBanner: false,
          theme: ThemeData.dark(),
          home: Scaffold(
            backgroundColor: const Color(0xFF17305A),
            body: Center(
              child: Container(
                width: 392 * .58,
                color: const Color(0xFF2A180E),
                padding: const EdgeInsets.all(8),
                child: SingleChildScrollView(child: RocketTriggers(roomId: 'r$i', week: week, compact: true)),
              ),
            ),
          ),
        ),
      ));
      await shot('box${i + 1}');
      expect(t.takeException(), isNull);
    }
    final ctx = t.element(find.byType(RocketTriggers));
    showBoxPrizes(ctx, 3, drawPrizes(3, 3, Random(3)));
    await t.pump();
    await t.pump(const Duration(milliseconds: 2700));
    await shot('prizes');
    expect(find.text('Tap to close'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tapAt(const Offset(196, 800));
    await t.pump(const Duration(milliseconds: 400));
    showBoxPrizes(ctx, 1, [BoxPrize.coins(1500)], title: 'Sana opened Rocket 2 - your gift');
    await t.pump();
    await t.pump(const Duration(milliseconds: 2700));
    await shot('rain');
    expect(t.takeException(), isNull);
    await t.tapAt(const Offset(196, 800));
    await t.pump(const Duration(milliseconds: 400));

    // OPEN: mine at once (one time, however often the finger taps), the rocket flies, Skip, the prizes
    Me.bag.clear();
    await t.tap(find.text('OPEN'));
    await t.tap(find.text('OPEN'));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(Me.bag.length, kOpenerGets);
    expect(find.byType(VideoGiftShow), findsOneWidget);
    await shot('flight');
    await t.tap(find.text('Skip'));
    await t.pump();
    await t.pump();
    await t.pump(const Duration(milliseconds: 2700));
    expect(find.byType(VideoGiftShow), findsNothing);
    expect(find.text('You got'), findsOneWidget);
    await t.tapAt(const Offset(196, 800));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    expect(find.text('Opened this week'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 50));
  });
}
