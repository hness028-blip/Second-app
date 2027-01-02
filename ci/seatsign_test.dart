// The mics as the room draws them (owner 2 Jan): the mic-off sign lies inside the round picture, bottom right, with every
// CP design and every frame; the Couple Heart covers no picture, only its heartbeat lines run over them. SIGN_SHOTS=<folder> also saves pictures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cpfx.dart';
import 'package:second/liveroom.dart';
import 'package:second/me.dart' show kFrameHole;

const w = 392.0;
final sz = w / 5 * .84, col = (w / 5).floorToDouble();
const rows = [('Couple', true), ('Couple', false), ('Brother', false), ('Best Friend', false), ('Sister', false), ('Cousin', false), ('Relative', false)];

Widget page(Key key, {int lv = 1, bool art = true, bool mute = true, List<ui.Image>? dp}) {
  Widget mic(int row, int i) {
    final two = i == 1 || i == 2;
    final d = two ? {'uid': 'u$i', 'name': 'U$i', 'muted': mute} : (i == 4 ? {'micOff': true} : null);
    return SizedBox(
      width: col,
      child: Column(children: [
        SeatPile(
          key: ValueKey('m$row-$i'),
          size: sz,
          col: col,
          d: d,
          left: i == 2 ? {'uid': 'u1', 'name': 'U1', 'muted': mute} : null,
          cp: i == 2 && art
              ? Transform.translate(offset: Offset(-col / 2, 0), child: CpSeatArt(type: rows[row].$1, couple: rows[row].$2, level: lv, seat: sz, col: col))
              : null,
          under: [
            SizedBox(
                width: sz,
                height: sz,
                child: Center(
                    child: !two
                        ? Image.asset('assets/seatskin_t_lavender_bow.png', width: sz, height: sz)
                        : dp != null
                            ? ClipOval(child: RawImage(image: dp[i - 1], width: sz * .84, height: sz * .84, fit: BoxFit.cover))
                            : CircleAvatar(radius: sz * .42, backgroundColor: const Color(0xFF00FF00)))),
          ],
        ),
        SizedBox(height: 26, child: Text(two ? '' : 'NO.${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 15))),
      ]),
    );
  }

  return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
          key: key,
          child: Material(
              color: const Color(0xFF8E7E9C),
              child: SingleChildScrollView(
                child: Column(children: [
                for (var r = 0; r < rows.length; r++)
                  Padding(padding: const EdgeInsets.only(top: 10), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (var i = 0; i < 5; i++) mic(r, i)])),
                ]),
              ))));
}

Future<ByteData> shot(WidgetTester t, GlobalKey key, [String? file]) async => (await t.runAsync(() async {
      final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2.75);
      if (file != null) File(file).writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      return (await im.toByteData())!;
    }))!;

void main() {
  void phone(WidgetTester t) {
    t.view.devicePixelRatio = 2.75;
    t.view.physicalSize = const Size(w * 2.75, 750 * 2.75);
    addTearDown(t.view.reset);
  }

  Future<void> load(WidgetTester t) async {
    for (var k = 0; k < 10; k++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('the sign lies inside the picture of its own person, with every CP', (t) async {
    phone(t);
    for (final lv in [1, 10]) {
      await t.pumpWidget(page(GlobalKey(), lv: lv));
      await load(t);
      for (var r = 0; r < rows.length; r++) {
        for (final i in [1, 2, 4]) {
          final face = t.getCenter(find.byKey(ValueKey('m$r-$i')));
          // on mic 3 the left person's sign is drawn first, then his own
          final signs = find.descendant(of: find.byKey(ValueKey('m$r-$i')), matching: find.byType(CircleAvatar)).evaluate()
              .where((e) => (e.widget as CircleAvatar).child != null).map((e) => t.getRect(find.byWidget(e.widget))).toList();
          expect(signs.length, i == 2 ? 2 : 1, reason: '${rows[r]} mic $i');
          final at = signs.last;
          expect((at.center - face).distance + at.width / 2, lessThanOrEqualTo(sz * .42 + .01), reason: '${rows[r]} mic $i');
          expect(at.center.dx > face.dx && at.center.dy > face.dy, true);
          if (i == 2) expect((signs.first.center - (at.center - Offset(col, 0))).distance, lessThan(.01)); // exactly on the left one's
        }
      }
    }
  });

  testWidgets('inside the picture with every frame too', (t) async {
    for (final fr in ['', 'none', 'flow_x', ...kFrameHole.keys]) {
      final f = seatFace(fr, sz);
      expect(f, inInclusiveRange(sz * .3, sz * .95), reason: fr);
    }
  });

  testWidgets('the Couple Heart covers no picture, its lines run over both; the other CPs lie behind the pictures', (t) async {
    phone(t);
    final a = GlobalKey(), b = GlobalKey();
    await t.pumpWidget(page(a, lv: 10, mute: false));
    await load(t);
    final on = await shot(t, a);
    await t.pumpWidget(page(b, art: false, mute: false));
    await load(t);
    final off = await shot(t, b);
    /// [faces]: on the pictures, [low]: where the lines run
    int diff(int r, bool faces, [bool low = false]) {
      var n = 0;
      final c1 = t.getCenter(find.byKey(ValueKey('m$r-1'))), c2 = t.getCenter(find.byKey(ValueKey('m$r-2')));
      for (var y = c1.dy - sz * .5; y < c1.dy + sz * .5; y += 1 / 2.75) {
        for (var x = c1.dx - sz * .5; x < c2.dx + sz * .5; x += 1 / 2.75) {
          final p = Offset(x, y);
          final inFace = (p - c1).distance < sz * .42 - 1 || (p - c2).distance < sz * .42 - 1;
          if (inFace != faces || (faces && (y > c1.dy - sz * .12) != low)) continue;
          final k = ((y * 2.75).round() * (w * 2.75).round() + (x * 2.75).round()) * 4;
          if ([for (var c = 0; c < 3; c++) (on.getUint8(k + c) - off.getUint8(k + c)).abs()].any((v) => v > 30)) n++;
        }
      }
      return n;
    }

    expect(diff(0, true), 0); // the heart
    expect(diff(0, true, true), greaterThan(300)); // the lines
    expect(diff(0, false), greaterThan(300)); // it is there
    // owner 2 Jan: every CP but Love lies behind both pictures, and is still well seen between them
    for (var r = 2; r < rows.length; r++) {
      expect(diff(r, true) + diff(r, true, true), 0, reason: '${rows[r]}');
      expect(diff(r, false), greaterThan(3000), reason: '${rows[r]}');
    }
  });

  final dir = Platform.environment['SIGN_SHOTS'];
  if (dir != null) {
    testWidgets('pictures', (t) async {
      phone(t);
      final dp = <ui.Image>[];
      await t.runAsync(() async {
        for (final n in ['dp1.png', 'dp2.png']) {
          dp.add((await (await ui.instantiateImageCodec(File('$dir/$n').readAsBytesSync())).getNextFrame()).image);
        }
        final f = Platform.environment['FLUTTER_ROOT']!;
        await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$f/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf').readAsBytesSync())))).load();
        await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(File('$f/bin/cache/artifacts/material_fonts/Roboto-Medium.ttf').readAsBytesSync())))).load();
      });
      final key = GlobalKey();
      await t.pumpWidget(page(key, dp: dp));
      await load(t);
      for (var k = 0; k < 40; k++) {
        await t.pump(const Duration(milliseconds: 80));
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 15)));
        await shot(t, key, '$dir/f${k.toString().padLeft(2, '0')}.png');
      }
    });
  }
}
