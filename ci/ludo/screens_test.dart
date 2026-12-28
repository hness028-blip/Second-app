// Draws the screens of AFFI Ludo and writes them into the build log (jpg, base64) to look at them before the APK goes out.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:affiludo/ludo/dicepage.dart';
import 'package:affiludo/ludo/events.dart';
import 'package:affiludo/ludo/club.dart';
import 'package:affiludo/ludo/art.dart';
import 'package:affiludo/ludo/crown.dart';
import 'package:affiludo/ludo/dice.dart';
import 'package:affiludo/ludo/home.dart';
import 'package:affiludo/ludo/login.dart';
import 'package:affiludo/ludo/play.dart';
import 'package:affiludo/ludo/profile.dart';
import 'package:affiludo/ludo/roombar.dart';
import 'package:affiludo/ludo/shop.dart';
import 'package:affiludo/ludo/skins.dart';
import 'package:affiludo/ludo/table.dart';
import 'package:affiludo/ludo/topflags.dart';
import 'package:affiludo/ludo/wallet.dart';
import 'package:affiludo/luckystream.dart';
import 'package:affiludo/state.dart';
import 'package:affiludo/ui.dart' show Gift;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as im;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final l = FontLoader(family)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  await l.load();
}

/// the lower part of the lobby
class Down extends StatelessWidget {
  const Down({super.key});
  @override
  Widget build(BuildContext context) => const OverflowBox(alignment: Alignment.bottomCenter, minHeight: 1180, maxHeight: 1180, child: Lobby());
}

void main() {
  final key = GlobalKey();
  TestGesture? held;
  var ups = 0;
  Future<void> shot(WidgetTester t, String name, Widget w, {int ms = 900, Future<void> Function()? then}) async {
    t.view.physicalSize = const Size(412, 892);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(useMaterial3: true), home: Material(child: w))));
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 350)));
      await t.pump(Duration(milliseconds: ms ~/ 4));
    }
    if (then != null) await then();
    Object? e;
    while ((e = t.takeException()) != null) {
      // ignore: avoid_print
      print('SCREEN $name: ${'$e'.split('\n').take(4).join(' | ')}');
    }
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final i = await b.toImage();
      final d = (await i.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final jpg = im.encodeJpg(im.Image.fromBytes(width: i.width, height: i.height, bytes: d.buffer, numChannels: 4), quality: 72);
      final s = base64Encode(jpg);
      for (var k = 0; k < s.length; k += 900) {
        // ignore: avoid_print
        print('SHOT:$name:${s.substring(k, k + 900 > s.length ? s.length : k + 900)}');
      }
    });
    if (held != null) {
      await held!.up();
      held = null;
      await t.pump(const Duration(milliseconds: 400));
      ups++;
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
    while (t.takeException() != null) {}
  }

  testWidgets('screens', (t) async {
    SharedPreferences.setMockInitialValues({});
    final root = Platform.environment['FLUTTER_ROOT'] ?? '';
    await t.runAsync(() async {
      await _font('Lilita', 'fonts/LilitaOne-Regular.ttf');
      await _font('Roboto', '$root/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf');
      await _font('MaterialIcons', '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    });
    Me.name = 'Affi';
    Me.uid = '1234567';
    Me.gold = 125000;
    Me.lg = {'v': 1, 'c': 58200, 'xp': 1900, 'st': 1200, 'g': 40, 'w': 22, 'kc': 9, 'w_crown': '', 'day': ''};
    final a = AnimationController(vsync: const TestVSync(), value: 1);
    await shot(t, 'login', LudoLogin(busy: false, google: () {}, guest: () {}, owner: () {}));
    LM.takeDaily();
    await shot(t, 'home', const LudoHome());
    await shot(t, 'home2', const Down());
    await shot(t, 'roombar', ColoredBox(color: const Color(0xFF2A1C8C), child: Align(alignment: Alignment.bottomCenter, child: SizedBox(height: 90, child: Material(color: Colors.transparent, child: Stack(children: [Positioned.fill(child: Image.asset('assets/room_bg_royal.jpg', fit: BoxFit.cover)), Align(child: LudoRoomBar(micOn: true, onSeat: true, mic: () {}, chat: () {}, emoji: () {}, games: () {}, menu: () {}, gift: () {}))]))))));
    await shot(t, 'shop', const ShopPage());
    Me.lg['fc'] = {'pencil': 4};
    await shot(t, 'dice', const DicePage());
    await shot(t, 'craft', const DicePage(part: 'craft'));
    await shot(t, 'tables', const StylePage(shelf: 'carrom'));
    await shot(t, 'boards', const StylePage(shelf: 'board'));
    await shot(t, 'crowns', const StylePage(shelf: 'crown'));
    await shot(t, 'events', const EventsPage());
    await shot(t, 'profile', const LudoProfile());
    Me.lg['own'] = ['n8', 'n10'];
    Me.lg['w_crown'] = 'n10';
    await shot(t, 'crownme', const LudoProfile());
    await shot(t, 'crownopen', Builder(builder: (c) => Center(child: TextButton(onPressed: () => showCrownOpened(c, skinOf('crown', 'n8'), 'Affi', ''), child: const Text('open')))), then: () async {
      await t.tap(find.text('open'));
      for (var i = 0; i < 10; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
        await t.pump(const Duration(milliseconds: 150));
      }
    });
    await shot(t, 'faces2', Wrap(spacing: 50, runSpacing: 70, children: [const SizedBox(width: 400, height: 40), for (final k in kCrowns) Column(mainAxisSize: MainAxisSize.min, children: [Face('A', '', size: 56, crown: k.id), const SizedBox(height: 14), CrownBadge(k.id)])]));
    Me.lg['w_crown'] = '';
    final lk = GlobalKey<LuckyStreamLayerState>();
    await shot(t, 'lucky', Stack(children: [
      Positioned.fill(child: Image.asset('assets/room_bg_royal.jpg', fit: BoxFit.cover)),
      for (final (x, y) in const [(60.0, 190.0), (160.0, 190.0), (255.0, 190.0), (350.0, 190.0), (60.0, 300.0), (160.0, 300.0), (255.0, 300.0), (350.0, 300.0)]) Positioned(left: x - 28, top: y - 28, child: const CircleAvatar(radius: 28, backgroundColor: Colors.white24)),
      Positioned.fill(child: LuckyStreamLayer(key: lk)),
    ]), then: () async {
      const g = Gift('Lucky Clover', 'lk_clover', 50, 'Lucky');
      const to = [(name: 'Sana', pic: '', at: Offset(255, 190))];
      for (var k = 0; k < 3; k++) {
        lk.currentState!.play(gift: g, from: 'Affi', fromPic: '', to: to, count: 77, combo: k + 1, won: k == 2 ? 13597 : 0, times: 5);
        if (k == 1) lk.currentState!.play(gift: g, from: 'Ali', fromPic: '', to: const [(name: 'Hina', pic: '', at: Offset(60, 300))], count: 1);
        for (var i = 0; i < 9; i++) {
          await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
          await t.pump(const Duration(milliseconds: 90));
        }
      }
      expect(lk.currentState!.lines.length, 2);
      expect(lk.currentState!.bits.isNotEmpty, true);
    });
    await shot(t, 'flags', const ColoredBox(color: Color(0xFFD9C8FF), child: Align(child: TopFlags())));
    await shot(t, 'clubs', const ClubsPage());
    for (final sh in const ['snake', 'cloth', 'patti', 'domino']) {
      await shot(t, 'shelf_$sh', StylePage(shelf: sh));
    }
    for (final (g, n, m) in const [('ludo', 4, 'classic'), ('ludo', 2, 'arrow'), ('snakes', 3, ''), ('domino', 3, ''), ('patti', 4, ''), ('carrom', 2, ''), ('pool', 2, '')]) {
      await shot(t, '$g$m', PlayPage(LTable.local(Want(game: g, n: n, mode: m))));
    }
    // the stick: hold it below the white ball, pull back, let go = the ball runs
    final pt = LTable.local(const Want(game: 'pool', n: 2), people: 2);
    await shot(t, 'stick', PlayPage(pt), then: () async {
      expect((pt.s['shots'] as int?) ?? 0, 0);
      final g = await t.startGesture(const Offset(250, 600));
      for (var i = 0; i < 8; i++) {
        await g.moveBy(Offset(i < 3 ? 6 : 0, 14));
        await t.pump(const Duration(milliseconds: 30));
      }
      final b = key.currentContext!;
      expect(b.mounted, true);
      expect(find.textContaining('Power'), findsOneWidget);
      held = g;
    });
    expect(ups, 1);
    expect(pt.s['shots'], 1);
    LTable.allTables = true;
    Me.lg['own'] = ['b1', 'b2', 's5', 'm3', 'm5', 'p4', 'a5', 'g3', 'dragon', 'royalruby', 'toxic', 'emperor'];
    Me.lg.addAll({'w_board': 'b1', 'w_dice': 'dragon', 'w_snake': 's5', 'w_carrom': 'm5', 'w_cloth': 'p4', 'w_patti': 'a5', 'w_domino': 'g3'});
    await shot(t, 'shahi', PlayPage(LTable.local(const Want(game: 'ludo', n: 4, mode: 'quick'))), ms: 16000);
    for (final g in const ['snakes', 'carrom', 'pool', 'patti', 'domino']) {
      await shot(t, '${g}5', PlayPage(LTable.local(Want(game: g, n: 2))));
    }
    await shot(t, 'faces', Wrap(children: [
      for (final d in kDice) SizedBox(width: 58, height: 58, child: DieFace(1 + d.id.length % 6, d, size: 54)),
      for (final d in const ['dragon', 'royalruby', 'pencil', 'emperor']) SizedBox(width: 100, height: 100, child: CustomPaint(painter: DiceP(diceOf(d), 3, .7, .6))),
    ]));
    LTable.allTables = false;
    await shot(t, 'offline', const OfflinePage());
    a.dispose();
  }, timeout: const Timeout(Duration(minutes: 7)));
}
