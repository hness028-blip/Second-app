// The small win / gift banners of a room (owner 1 Jan). WIN_SHOT=<folder> also saves pictures (WIN_FONT, WIN_ICONS: font files).
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/ui.dart';
import 'package:second/winstrip.dart';

void main() {
  final gift = kGifts.firstWhere((g) => g.name == 'Love Swans', orElse: () => kGifts.first);
  WinItem g(String n, {int c = 1}) => WinItem(name: n, pic: '', gift: gift, count: c, to: 'Ali');
  WinItem w(String n) => WinItem(name: n, pic: '', gift: kGifts.first, count: 1, won: 62000, game: 'bf');

  test('every game has its logo', () {
    for (final k in const ['ludo', 'carrom', 'chess', 'domino', 'cards', 'bf', 'lc', 'sr', 'gk', 'lk', 'dt', 's7', 'gs', 'o7', 'wc', 'ol', 'ft', 'lg', 'mj', 'fr']) {
      expect(File(gameLogo(k)).existsSync(), true, reason: k);
    }
  });

  test('wins: nothing old, nothing twice', () {
    final n = WinNews();
    Map<String, dynamic> d(String id, [Object? at]) => WinNews.line(uid: 'u', name: 'A', game: 'bf', coins: 5, beans: 0, id: id, at: at);
    bool now(Object? at) => at is! Timestamp;
    expect(n.fresh(d('1'), first: true, now: now), isEmpty);
    expect(n.fresh(d('1'), first: false, now: now), isEmpty);
    expect(n.fresh(d('2'), first: false, now: now).single['x'], 5);
    expect(n.fresh(d('2', Timestamp.now()), first: false, now: now), isEmpty); // the server's time arrives: the same win
    expect(n.fresh(d('3', Timestamp(0, 0)), first: false, now: now), isEmpty);
    expect(n.fresh(null, first: false, now: now), isEmpty);
  });

  testWidgets('quick taps count up, the queue stays short, a win is kept', (t) async {
    final k = GlobalKey<WinStripState>();
    await t.pumpWidget(MaterialApp(home: Center(child: SizedBox(width: 260, child: WinStrip(key: k)))));
    final s = k.currentState!;
    s.add(g('A'));
    await t.pump(const Duration(milliseconds: 50));
    s.add(g('A', c: 2));
    expect(s.cur!.count, 3);
    s.add(w('W'));
    for (final n in ['B', 'C', 'D', 'E']) {
      s.add(g(n));
    }
    await t.pump(const Duration(milliseconds: 400));
    expect(t.takeException(), null);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  for (final (name, width) in const [('mobile', 448.0), ('small', 360.0)]) {
    testWidgets('inside its row on a $name phone', (t) async {
      t.view.devicePixelRatio = 1080 / width;
      t.view.physicalSize = const Size(1080, 800);
      addTearDown(t.view.reset);
      final shot = Platform.environment['WIN_SHOT'];
      var dp = ['', ''];
      if (shot != null) {
        await t.runAsync(() async {
          for (final (f, e) in const [('Roboto', 'WIN_FONT'), ('MaterialIcons', 'WIN_ICONS')]) {
            final b = File(Platform.environment[e]!).readAsBytesSync();
            await (FontLoader(f)..addFont(Future.value(ByteData.sublistView(b)))).load();
          }
        });
        dp = [for (final n in ['a', 'b']) base64Encode(File('$shot/$n.png').readAsBytesSync())];
      }
      final items = {
        'win': WinItem(name: 'Affi', pic: dp[0], gift: kGifts.first, count: 1, won: 62000, game: 'bf'),
        'win2': WinItem(name: 'Berlin Reseller', pic: dp[1], gift: kGifts.first, count: 1, won: 1250000, game: 'lk'),
        'ludo': WinItem(name: 'Ali', pic: dp[1], gift: kGifts.first, count: 1, won: 5000, beans: true, game: 'ludo'),
        'gift': WinItem(name: 'Affi', pic: dp[0], gift: gift, count: 5, to: 'Ali', toPic: dp[1]),
        'long': WinItem(name: 'Maza', pic: dp[0], gift: kGifts.firstWhere((g) => g.name == 'Crescent Star'), count: 17, to: 'All mic', toPic: dp[1]),
        'world': WinItem(name: 'Affi Official', pic: dp[0], gift: gift, count: 1, note: 'sent Love Swans x1 to Ali'),
      };
      for (final e in items.entries) {
        final key = GlobalKey(), k = GlobalKey<WinStripState>(), left = GlobalKey(), right = GlobalKey();
        await t.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Align(
            alignment: Alignment.topCenter,
            child: RepaintBoundary(
              key: key,
              child: Material(
                type: MaterialType.transparency,
                child: Row(children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 12, top: 2),
                    child: Container(
                      key: left,
                      padding: const EdgeInsets.fromLTRB(8, 3, 12, 3),
                      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(16)),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.emoji_events_rounded, color: Color(0xFFFFC93C), size: 18),
                        SizedBox(width: 5),
                        Text('74.51M', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white)),
                        SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 16),
                      ]),
                    ),
                  ),
                  Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: WinStrip(key: k))),
                  Container(
                    key: right,
                    margin: const EdgeInsets.only(right: 10, top: 2),
                    padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                    decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white24)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(width: 22, height: 24, child: Avatar('A', pic: dp[0], size: 22)),
                      const SizedBox(width: 6),
                      const Text('1', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white)),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ));
        final before = t.getSize(find.byKey(key));
        k.currentState!.add(e.value);
        for (var i = 0; i < 8; i++) {
          await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
          await t.pump(const Duration(milliseconds: 60));
        }
        expect(t.takeException(), null);
        expect(t.getSize(find.byKey(key)), before); // nothing jumps
        if (e.key == 'long') {
          // the whole name of the gift can be read: it does not run and is not cut
          final n = find.text('Crescent Star');
          expect(find.ancestor(of: n, matching: find.byType(SingleChildScrollView)), findsNothing);
          expect(t.renderObject<RenderParagraph>(n).didExceedMaxLines, false);
        }
        final b = t.getRect(find.byType(WinBanner));
        expect(b.left >= t.getRect(find.byKey(left)).right, true);
        expect(b.right <= t.getRect(find.byKey(right)).left, true);
        if (shot != null) {
          await t.runAsync(() async {
            final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2160 / width);
            File('$shot/${name}_${e.key}.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      }
    });
  }
}
