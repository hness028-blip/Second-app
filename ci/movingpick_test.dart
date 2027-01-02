// A video as DP, room picture and profile background (owner 2 Jan 2027).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/movdp.dart' show isMovingPic;
import 'package:second/movingpick.dart';
import 'package:second/social.dart' show picOptions;
import 'package:second/state.dart';

Uint8List _head(String brand, {String box = 'ftyp'}) => Uint8List.fromList([0, 0, 0, 24, ...ascii.encode(box), ...ascii.encode(brand), 0, 0, 0, 0]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const ch = MethodChannel('second/keepalive');
  // a small still WebP (2 x 2)
  final webp = base64Decode('UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA');

  test('a video is known by what is inside, photos are not videos', () async {
    for (final b in ['isom', 'mp42', 'qt  ', '3gp4', 'M4V ', 'avc1']) {
      expect(isVideoHead(_head(b)), true, reason: b);
    }
    for (final b in ['heic', 'mif1', 'avif']) {
      expect(isVideoHead(_head(b)), false, reason: b);
    }
    expect(isVideoHead([0x1A, 0x45, 0xDF, 0xA3, 0, 0, 0, 0, 0, 0, 0, 0]), true); // webm, mkv
    expect(isVideoHead(webp), false);
    expect(isVideoHead(ascii.encode('GIF89a......')), false);
    expect(isVideoHead(const [1, 2]), false);
    final f = File('${Directory.systemTemp.path}/no_ending_${DateTime.now().microsecondsSinceEpoch}')..writeAsBytesSync(_head('isom'));
    expect(await isVideoFile(f.path), true);
    f.deleteSync();
    expect(await isVideoFile('/not/there'), false);
  });

  test('the frames of a video become one moving picture that fits', () async {
    Map<Object?, Object?>? asked;
    m.setMockMethodCallHandler(ch, (c) async {
      asked = c.arguments as Map;
      return {'files': [webp, webp, webp], 'w': 240, 'h': 240, 'ms': 125};
    });
    final b = await videoSmall('/v.mp4', 200000);
    expect(isMovingPic(b!), true);
    expect(asked!['most'], 200000);
    expect(asked!['len'], 10000);
    expect(asked!['pics'], 64);
    m.setMockMethodCallHandler(ch, (c) async => null);
    expect(await videoSmall('/v.mp4', 200000), null);
    m.setMockMethodCallHandler(ch, (c) async => throw PlatformException(code: 'x'));
    expect(await videoSmall('/v.mp4', 200000), null);
    m.setMockMethodCallHandler(ch, null);
  });

  for (final cover in [false, true]) {
    for (final vip in [5, 6]) {
      testWidgets('menu: ${cover ? 'background' : 'DP'}, VIP$vip', (t) async {
        Me.uid = '555123';
        Me.vip = vip;
        Me.vipUntil = nowSec() + 99999;
        Me.svip = 0;
        expect(Me.canGif, vip == 6);
        await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => picOptions(c, cover: cover, done: () {}), child: const Text('open'))))));
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        final line = find.text(cover ? 'Moving background (video or GIF)' : 'Moving picture (video or GIF)');
        expect(line, findsOneWidget);
        await t.tap(line);
        await t.pumpAndSettle();
        expect(find.text('From the gallery'), vip == 6 ? findsOneWidget : findsNothing);
        expect(find.text('From files'), vip == 6 ? findsOneWidget : findsNothing);
        expect(find.text('Get VIP'), vip == 6 ? findsNothing : findsOneWidget);
        expect(t.takeException(), null);
      });
    }
  }

  testWidgets('the waiting box goes away, also when the video can not be used', (t) async {
    m.setMockMethodCallHandler(ch, (c) => Future.delayed(const Duration(seconds: 2), () => null));
    late BuildContext x;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      x = c;
      return const SizedBox();
    }))));
    Object? out = 'not yet';
    videoMoving(x, '/v.mp4', 200000).then((v) => out = v);
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Making your moving picture'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(milliseconds: 500));
    expect(out, null);
    expect(find.textContaining('Making your moving picture'), findsNothing);
    expect(find.textContaining('could not be used'), findsOneWidget);
    m.setMockMethodCallHandler(ch, null);
    await t.pumpAndSettle(const Duration(seconds: 5));
  });
}
