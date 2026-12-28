// Draws the screens of AFFI Ludo and writes them into the build log (jpg, base64) to look at them before the APK goes out.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:affiludo/ludo/events.dart';
import 'package:affiludo/ludo/home.dart';
import 'package:affiludo/ludo/login.dart';
import 'package:affiludo/ludo/play.dart';
import 'package:affiludo/ludo/profile.dart';
import 'package:affiludo/ludo/roombar.dart';
import 'package:affiludo/ludo/shop.dart';
import 'package:affiludo/ludo/table.dart';
import 'package:affiludo/ludo/wallet.dart';
import 'package:affiludo/state.dart';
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
  Widget build(BuildContext context) => const OverflowBox(alignment: Alignment.bottomCenter, minHeight: 1500, maxHeight: 1500, child: Lobby());
}

void main() {
  final key = GlobalKey();
  Future<void> shot(WidgetTester t, String name, Widget w, {int ms = 900}) async {
    t.view.physicalSize = const Size(412, 892);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(useMaterial3: true), home: Material(child: w))));
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 350)));
      await t.pump(Duration(milliseconds: ms ~/ 4));
    }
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
    await shot(t, 'style', const StylePage());
    await shot(t, 'boards', const StylePage(shelf: 'board'));
    await shot(t, 'crowns', const StylePage(shelf: 'crown'));
    await shot(t, 'events', const EventsPage());
    await shot(t, 'profile', const LudoProfile());
    for (final (g, n, m) in const [('ludo', 4, 'classic'), ('ludo', 2, 'arrow'), ('snakes', 3, ''), ('domino', 3, ''), ('patti', 4, ''), ('carrom', 2, ''), ('pool', 2, '')]) {
      await shot(t, '$g$m', PlayPage(LTable.local(Want(game: g, n: n, mode: m))));
    }
    Me.lg['own'] = ['b1', 'c5', 'b2'];
    Me.lg['w_board'] = 'b1';
    await shot(t, 'shahi', PlayPage(LTable.local(const Want(game: 'ludo', n: 4, mode: 'quick'))), ms: 16000);
    Me.lg['w_board'] = 'b2';
    await shot(t, 'neon', PlayPage(LTable.local(const Want(game: 'ludo', n: 2, mode: 'quick'))), ms: 12000);
    await shot(t, 'domino2', PlayPage(LTable.local(const Want(game: 'domino', n: 4))), ms: 9000);
    await shot(t, 'offline', const OfflinePage());
    a.dispose();
  }, timeout: const Timeout(Duration(minutes: 7)));
}
