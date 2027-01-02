// A card of its own for every VIP / SVIP level, the CP line on it, and the own video (owner 1 Jan 2027).
// CARD_SHOTS=folder keeps pictures of the cards.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/procard.dart';
import 'package:second/social.dart' show showUserCard;
import 'package:second/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each level its own card', () {
    for (var i = 1; i <= 8; i++) {
      expect(cardKey({'vip': i}), 'x$i');
      expect(cardKey({'vip': 3, 'sv': i}), 's$i'); // SVIP stands above VIP
    }
    expect(cardKey({}), null);
    expect(cardKey({'sid': '143'}), 's8');
    for (final k in kCardTint.keys) {
      for (final f in ['vcard_wing_$k', 'vcard_body_$k', 'still_vcard_$k', if (cardHasFire(k)) 'vcard_fire_$k']) {
        expect(File('assets/$f.webp').lengthSync(), greaterThan(2000), reason: f);
      }
    }
    expect(kCardTint.length, 16);
  });

  test('frame: the worn one, else the one of the level, none when taken off', () {
    expect(cardFrame({}, 's6'), 'frame_pulse_svip6');
    expect(cardFrame({}, 'x2'), 'frame_pulse_vipx2');
    expect(cardFrame({'fr': 'frame_pulse_post_admin'}, 's6'), 'frame_pulse_post_admin');
    expect(cardFrame({'fr': 'none'}, 's6'), '');
  });

  test('CPs: everybody once, Love first', () {
    expect(cardCps({'cps': ['A|Brother', 'B|Couple', 'A|Sister', 'C|Cousin'], 'cp': 'A|Brother'}), [('B', 'Couple'), ('A', 'Brother'), ('C', 'Cousin')]);
    expect(cardCps({'cp': 'A|Brother'}), [('A', 'Brother')]);
    expect(cardCps({'cp': ''}), isEmpty);
    for (final p in kCpSeatPic.values) {
      expect(File('assets/vcard_cp_$p.webp').existsSync(), true);
    }
    expect(CardCpData.level({'a_b': 0}, 'b', 'a'), 1);
  });

  test('own video shows for SVIP only', () {
    expect(CardVideo.idOf({'sv': 2, 'cvid': '5_ab'}), '5_ab');
    expect(CardVideo.idOf({'vip': 8, 'cvid': '5_ab'}), ''); // SVIP over: the video rests
    expect(CardVideo.idOf({'cvid': '5_ab'}), '');
    expect(CardVideo.idOf({'sv': 2, 'cvid': '../x'}), '');
    Me.cardVid = '5_ab';
    expect(CardVideo.mine, CardVideo.may ? '5_ab' : '');
    Me.cardVid = '';
  });

  final dir = Platform.environment['CARD_SHOTS'];
  if (dir != null) {
    // real letters and icons in the pictures
    setUpAll(() async {
      for (final (n, f) in [('Roboto', Platform.environment['CARD_FONT'] ?? ''), ('MaterialIcons', Platform.environment['CARD_ICONS'] ?? '')]) {
        if (f.isNotEmpty) await (FontLoader(n)..addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())))).load();
      }
    });
  }
  Future<void> shot(WidgetTester t, GlobalKey key, String name) async {
    if (dir == null) return;
    await t.runAsync(() async {
      final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final b = await im.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(b!.buffer.asUint8List());
    });
  }

  // the whole user card with everything on it: a person without VIP keeps the app's own card
  for (final (name, sv, vip) in const [('svip7', 7, 0), ('vip2', 0, 2), ('plain', 0, 0)]) {
    testWidgets('user card: $name', (t) async {
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(784, 1600);
      addTearDown(t.view.reset);
      Me.uid = '555123';
      Me.name = 'Noor Jahan';
      Me.svip = sv;
      Me.svipUntil = Me.vipUntil = nowSec() + 99999;
      Me.vip = vip;
      Me.cps = {'Ali': 'Brother', 'Sana': 'Couple', 'Hina': 'Sister', 'Omar': 'Best Friend', 'Zara': 'Cousin', 'Bilal': 'Relative', 'Adil': 'Best Friend', 'Umar': 'Brother'};
      final key = GlobalKey();
      late BuildContext cx;
      await t.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData.dark(),
              home: Scaffold(
                  backgroundColor: const Color(0xFF3A2160),
                  body: Builder(builder: (c) {
                    cx = c;
                    return const SizedBox.expand();
                  })))));
      showUserCard(cx, {'sid': Me.shownId, 'name': Me.name});
      for (var i = 0; i < 22; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 100));
        if (i == 7) await shot(t, key, 'card_${name}_opening');
      }
      expect(find.byType(ProCard), name == 'plain' ? findsNothing : findsOneWidget);
      expect(find.byType(CardCpRow), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Gift'), findsOneWidget);
      expect(find.text('Put my video or GIF on this card'), sv > 0 ? findsOneWidget : findsNothing);
      expect(t.takeException(), null);
      await shot(t, key, 'card_$name');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });
  }

  for (final k in const ['x1', 'x5', 's3', 's8', 's1 video']) {
    testWidgets('card $k opens, moves and can be tapped', (t) async {
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(784, 1100);
      addTearDown(t.view.reset);
      var taps = 0, photo = 0;
      final key = GlobalKey();
      final d = {'sid': '5', 'name': 'Noor', k[0] == 's' ? 'sv' : 'vip': int.parse(k[1])};
      await t.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: RepaintBoundary(
              key: key,
              child: Scaffold(
                  backgroundColor: const Color(0xFF15101F),
                  body: Align(
                      alignment: Alignment.bottomCenter,
                      child: ProCard(
                        level: k.substring(0, 2),
                        ownVideo: k.contains('video') ? File('assets/ga_lionrun.webp').readAsBytesSync() : null,
                        d: d,
                        onPhoto: () => photo++,
                        photo: (s) => Container(width: s, height: s, color: Colors.teal),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('Noor', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 160),
                          TextButton(onPressed: () => taps++, child: const Text('Profile')),
                        ]),
                      ))))));
      for (var i = 0; i < 16; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(tester(t, 'vcard_wing_${k.substring(0, 2)}'), true);
      expect(tester(t, 'vcard_body_'), !k.contains('video')); // the own video stands in its place
      await t.tap(find.text('Profile'));
      await t.tapAt(t.getCenter(find.byType(ProCard)).translate(0, 0) - Offset(0, t.getSize(find.byType(ProCard)).height / 2 - 400 * 392 / 1080));
      expect((taps, photo), (1, 1));
      expect(t.takeException(), null);
      await shot(t, key, k);
      await t.pumpWidget(const SizedBox());
    });
  }
}

bool tester(WidgetTester t, String name) => t.widgetList<Image>(find.byType(Image)).any((i) => i.image is AssetImage && (i.image as AssetImage).assetName.contains(name));
