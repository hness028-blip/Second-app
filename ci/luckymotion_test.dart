// The lucky gift's way (owner 1 Jan, his video 6099): up on its place, about a second there, then row after row to the mics.
// LUCKY_SHOT=<folder> also saves the pictures of a sample video (LUCKY_SCENE: 0-3, LUCKY_FONTS: folder with Roboto).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/luckystream.dart';
import 'package:second/roombar.dart';
import 'package:second/ui.dart';

const _names = ['Affi', 'Zoya', 'Ali', '', 'Sana', 'Bilal', '', 'Rameen', 'Hamza', ''];

void main() {
  final shot = Platform.environment['LUCKY_SHOT'];
  const w = 412.0, h = 893.0, top = 150.0, rowH = 104.0, seat = 66.0;
  Offset mic(int i) => Offset(w / 5 * (i % 5 + .5), top + rowH * (i ~/ 5) + seat / 2);
  const tabsY = top + rowH * 2 + 20;
  Gift lk(String pic) => kGifts.firstWhere((g) => g.pic == pic);
  List<LuckyTo> to(List<int> l) => [for (final i in l) (name: _names[i], pic: '', at: mic(i))];

  Widget seatW(int i) => Positioned(
        left: w / 5 * (i % 5), width: w / 5, top: mic(i).dy - seat / 2,
        child: Column(children: [
          SizedBox.square(
            dimension: seat,
            child: _names[i].isEmpty
                ? Image.asset('assets/seat_empty.png')
                : Center(child: Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFFD98A), width: 1.5), gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [HSVColor.fromAHSV(1, i * 47.0 % 360, .45, 1).toColor(), HSVColor.fromAHSV(1, (i * 47.0 + 40) % 360, .6, .6).toColor()])),
                    child: const ClipOval(child: Icon(Icons.person, size: 52, color: Colors.white)))),
          ),
          const SizedBox(height: 4),
          Text(_names[i].isEmpty ? 'NO.${i + 1}' : _names[i], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
        ]),
      );
  Widget msg(String n, String s) => Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 90, 8), padding: const EdgeInsets.fromLTRB(10, 7, 10, 8), width: w,
        decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: const TextStyle(color: Color(0xFFFFD98A), fontWeight: FontWeight.w800, fontSize: 13)), Text(s, style: const TextStyle(color: Colors.white, fontSize: 13))]),
      );
  Widget room(GlobalKey<LuckyStreamLayerState> k) => Stack(children: [
        Positioned.fill(child: Image.asset('assets/bg_palace.jpg', fit: BoxFit.cover)),
        const Positioned.fill(child: ColoredBox(color: Color(0x59000000))),
        const Positioned(left: 16, top: 56, child: Text('AFFI Voice Chat', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900))),
        const Positioned(left: 16, top: 80, child: Text('Official room', style: TextStyle(color: Colors.white70, fontSize: 12))),
        for (var i = 0; i < 10; i++) seatW(i),
        const Positioned(left: 14, top: tabsY - 9, child: Text('All     Chat     Gifts', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800))),
        Positioned(left: 0, right: 0, top: tabsY + 26, child: Column(children: [
          msg('Zoya', 'Salam sab ko'), msg('Ali', 'Wa alaikum salam, kaise ho'), msg('Rameen', 'Aaj room bohat acha lag raha hai'), msg('Hamza', 'Lucky gift bhejo'), msg('Sana', 'Haan chalo'),
        ])),
        Align(alignment: Alignment.bottomCenter, child: RoomBar(onChat: () {}, pm: roomBtn(RoomIcon.pm, () {}), onEmoji: () {}, onGift: () {}, onMenu: () {}, onMic: () {}, micOn: true)),
        Positioned.fill(child: LuckyStreamLayer(key: k)),
      ]);

  testWidgets('up, a second there, then the rows; quick taps never pile up', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(w, h);
    addTearDown(t.view.reset);
    final k = GlobalKey<LuckyStreamLayerState>();
    await t.pumpWidget(MaterialApp(home: Material(child: LuckyStreamLayer(key: k))));
    Future<void> wait(int ms) async {
      for (var i = 0; i < ms ~/ 10; i++) {
        await t.pump(const Duration(milliseconds: 10));
      }
    }

    final s = k.currentState!, g = lk('lk_feather');
    void play(int n, List<int> who) => s.play(gift: g, from: 'Affi', fromPic: '', to: to(who), count: n, under: tabsY + 16, line: const Offset(190, tabsY));
    play(7, [1, 2, 4, 5]);
    expect(s.bits.length, 7);
    expect(s.bits.first.to.length, 4);
    await wait(900);
    expect(s.bits.where((b) => b.leave <= s.now.value), isEmpty, reason: 'it stands there first');
    await wait(150);
    expect(s.bits.where((b) => b.leave <= s.now.value).length, 1);
    await wait(1250);
    expect(s.bits, isEmpty, reason: 'all rows are at the mics');
    // forty quick taps with x10, for somebody without a seat too
    for (var i = 0; i < 40; i++) {
      play(10, [i % 2]);
      await wait(50);
      expect(s.bits.where((b) => b.leave > s.now.value).length, lessThanOrEqualTo(LuckyStreamLayerState.maxRows));
    }
    await wait(3600);
    expect(s.bits, isEmpty);
    play(99, []);
    await t.pump(const Duration(milliseconds: 500));
    expect(s.bits.length, 1);
    await wait(6000);
    expect(s.tick.isActive, false, reason: 'nothing runs when nothing is played');
    expect(t.takeException(), null);
  });

  testWidgets('sample video', (t) async {
    t.view.devicePixelRatio = 720 / w;
    t.view.physicalSize = const Size(720, 1560);
    addTearDown(t.view.reset);
    final k = GlobalKey<LuckyStreamLayerState>(), key = GlobalKey();
    final scene = int.parse(Platform.environment['LUCKY_SCENE'] ?? '0');
    final (gift, n, who, taps, len) = [
      ('lk_feather', 7, [1, 2, 4, 5], [.25], 2.9),
      ('lk_butterfly', 1, [7], [.1], 1.8),
      ('lk_heart', 7, [0, 1, 2, 4, 5, 7, 8], [.1], 2.7),
      ('lk_diamond', 1, [1, 4, 8], [for (var i = 0; i < 10; i++) .1 + i * .17], 3.4),
    ][scene];
    await t.runAsync(() async {
      final f = Platform.environment['LUCKY_FONTS']!;
      Future<ByteData> b(String n) async => ByteData.sublistView(File('$f/$n').readAsBytesSync());
      await (FontLoader('Roboto')..addFont(b('Roboto-Regular.ttf'))..addFont(b('Roboto-Bold.ttf'))..addFont(b('Roboto-Black.ttf'))..addFont(b('Roboto-BlackItalic.ttf'))).load();
      await (FontLoader('MaterialIcons')..addFont(b('MaterialIcons-Regular.otf'))).load();
    });
    await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: RepaintBoundary(key: key, child: Material(child: room(k)))));
    for (final a in ['assets/still_$gift.webp', 'assets/bg_palace.jpg', 'assets/seat_empty.png']) {
      await t.runAsync(() => precacheImage(AssetImage(a), key.currentContext!));
    }
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 100));
    }
    var next = 0;
    for (var f = 0; f < (len * 60).round(); f++) {
      while (next < taps.length && f / 60 >= taps[next]) {
        next++;
        k.currentState!.play(gift: lk(gift), from: 'Affi', fromPic: '', to: to(who), count: n, under: tabsY + 16, line: const Offset(190, tabsY));
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      }
      await t.pump(Duration(microseconds: 1000000 ~/ 60));
      await t.runAsync(() async {
        final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 720 / w);
        File('$shot/s${scene}_${f.toString().padLeft(4, '0')}.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        im.dispose();
      });
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }, skip: shot == null);
}
