// The room's bottom bar and the right side above it (owner 31 Dec): Rocket, game remote, music disc, one under the other.
// BAR_SHOT=<file.png> also saves a see-through picture of them.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/gamesbox.dart';
import 'package:second/rocketbox.dart';
import 'package:second/roombar.dart';

void main() {
  for (final w in const [320.0, 448.0]) {
    testWidgets('bar and side buttons on a $w wide phone', (t) async {
      t.view.devicePixelRatio = 1080 / w;
      t.view.physicalSize = const Size(1080, 2342);
      addTearDown(t.view.reset);
      final taps = <String>[];
      final key = GlobalKey();
      final shot = Platform.environment['BAR_SHOT'];
      if (shot != null) {
        await t.runAsync(() async {
          final b = File(Platform.environment['BAR_FONT']!).readAsBytesSync();
          await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(b)))).load();
          final m = File(Platform.environment['BAR_ICONS']!).readAsBytesSync();
          await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(m)))).load();
        });
      }
      await t.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: RepaintBoundary(
          key: key,
          child: Material(
            type: MaterialType.transparency,
            child: Stack(children: [
              Align(
                alignment: Alignment.bottomCenter,
                child: RoomBar(
                  onChat: () => taps.add('chat'),
                  pm: roomBtn(RoomIcon.pm, () => taps.add('pm')),
                  onEmoji: () => taps.add('emoji'),
                  onGift: () => taps.add('gift'),
                  onMenu: () => taps.add('menu'),
                  onMic: () => taps.add('mic'),
                  micOn: true,
                ),
              ),
              Positioned(right: 8, bottom: kSideGames, child: RoomGamesButton(onTap: () => taps.add('games'))),
              if (Platform.environment['BAR_SEATS'] != null)
                for (var i = 0; i < 15; i++)
                  if (i != 7)
                    Positioned(
                      left: w * (i % 5 + .5) / 5 - 28,
                      top: 430.0 / 899 * w / w * w + (i ~/ 5) * 110.5 - 245,
                      child: SoftSeat(size: 56, locked: i == 13),
                    ),
              DragFloat(startRight: 11, startBottom: kSideMusic, child: MusicTile(onTap: () => taps.add('music'))),
              Positioned(right: 8, bottom: kSideRocket, child: RoomRocketTile(onTap: () => taps.add('rocket'), child: rocketLaunch(3, 70))),
            ]),
          ),
        ),
      ));
      Finder pic(RoomIcon n) => find.byWidgetPredicate((x) => x is SoftRound && x.icon == n);
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 80)));
        await t.pump(const Duration(milliseconds: 100));
      }
      if (shot != null && w > 400) {
        await t.runAsync(() async {
          final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 1080 / w);
          File(shot).writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
      // one under the other, nothing on top of something else, same middle line
      final rocket = t.getRect(find.byType(RoomRocketTile)), games = t.getRect(find.byType(RoomGamesButton));
      final music = t.getRect(find.byType(MusicTile)), bar = t.getRect(find.byType(RoomBar));
      expect(rocket.bottom, lessThan(games.top));
      expect(games.bottom, lessThan(music.top));
      expect(music.bottom, lessThan(bar.top));
      expect((music.center.dx - games.center.dx).abs(), lessThan(1));
      expect(find.descendant(of: find.byType(RoomBar), matching: pic(RoomIcon.games)), findsNothing);
      // the same space between all six
      final six = [pic(RoomIcon.chat), pic(RoomIcon.pm), pic(RoomIcon.emoji), find.byType(RoomGiftButton), pic(RoomIcon.menu), pic(RoomIcon.mic)];
      final gaps = [for (var i = 0; i < 5; i++) t.getRect(six[i + 1]).left - t.getRect(six[i]).right];
      expect(gaps.first, greaterThan(4));
      for (final g in gaps) {
        expect(g, closeTo(gaps.first, .1));
      }
      for (final f in [...six, pic(RoomIcon.games)]) {
        await t.tap(f);
      }
      await t.tap(find.byType(MusicTile));
      await t.tap(find.byType(RoomRocketTile));
      expect(taps, ['chat', 'pm', 'emoji', 'gift', 'menu', 'mic', 'games', 'music', 'rocket']);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
