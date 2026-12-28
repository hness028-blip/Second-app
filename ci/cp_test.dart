// CP designs on the mics (owner 28 Dec): only while the two sit right next to each other, nowhere else.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cpfx.dart';

Map<String, dynamic> p(String n, [List<String> cps = const [], Map<String, dynamic> more = const {}]) => {'uid': 'u$n', 'name': n, 'cps': cps, ...more};
List<Map<String, dynamic>?> room(Map<int, Map<String, dynamic>> m) => List.generate(30, (i) => m[i]);

void main() {
  test('only side by side', () {
    String? at(Map<int, Map<String, dynamic>> m, int i, {int n = 10, String me = 'x'}) => cpBetween(room(m), i, n, me)?.$1;
    final a = p('A', ['B|Couple', 'C|Brother']), b = p('B', ['A|Couple']), c = p('C');
    expect(at({0: a, 1: b}, 0), 'Couple');
    expect(at({0: b, 1: a}, 0), 'Couple');
    expect(at({0: c, 1: a, 2: b}, 0), 'Brother'); // both sides of A at once
    expect(at({0: c, 1: a, 2: b}, 1), 'Couple');
    expect(at({0: a, 2: b}, 0), null); // one mic between them
    expect(at({4: a, 5: b}, 4), null); // end of a row
    expect(at({5: a, 6: b}, 5, n: 30), null); // 6 in a row in the big rooms
    expect(at({4: a, 5: b}, 4, n: 30), 'Couple');
    expect(at({0: a, 5: b}, 0), null); // under each other
    expect(at({0: a}, 0), null);
    expect(at({9: a, 10: b}, 9), null); // the room has only 10 mics
    expect(at({0: p('A', ['B|Couple'], {'cpOff': ['B']}), 1: b}, 0), null);
    expect(at({0: a, 1: p('B', [], {'cpOff': ['A']})}, 0), null);
    final h = p('B', ['A|Couple'], {'ghost': true});
    expect(at({0: a, 1: h}, 0), null); // a hidden owner stays hidden
    expect(at({0: a, 1: h}, 0, me: 'uB'), 'Couple');
    expect(at({0: b, 1: c}, 0), null);
  });

  testWidgets('they move, and stop when they go', (t) async {
    const w = 392.0;
    t.view.devicePixelRatio = 2.75;
    t.view.physicalSize = const Size(w * 2.75, 290 * 2.75);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final col = (w / 5).floorToDouble();
    final sz = w / 5 * .84;
    const cols = [Color(0xFFD98C5F), Color(0xFF6C8EBF), Color(0xFF8E6BBF), Color(0xFF5FA37A), Color(0xFFBF6B7E)];
    final cps = {1: ('Couple', 1), 3: ('Brother', 1), 6: ('Best Friend', 1), 8: ('Sister', 5), 11: ('Cousin', 10)};
    Widget seat(int i, bool on) => SizedBox(
        width: col,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: sz, height: sz, child: OverflowBox(maxWidth: sz * 2.6, maxHeight: sz * 2.6, child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            SizedBox(width: sz, height: sz, child: Center(child: CircleAvatar(radius: sz * .42, backgroundColor: cols[(i * 3) % 5], child: Icon(Icons.person, size: sz * .6, color: Colors.white70)))),
            if (on && cps[i] != null)
              Transform.translate(offset: Offset(-col / 2, 0), child: CpSeatArt(type: cps[i]!.$1, level: cps[i]!.$2, seat: sz)),
          ]))),
          const SizedBox(height: 28),
        ]));
    Widget page(bool on) => MaterialApp(debugShowCheckedModeBanner: false, home: RepaintBoundary(key: key, child: Container(color: const Color(0xFF2A1346), padding: const EdgeInsets.only(top: 12), alignment: Alignment.topCenter,
        child: Wrap(alignment: WrapAlignment.center, children: [for (var i = 0; i < 15; i++) seat(i, on)]))));
    final dir = Platform.environment['CP_SHOTS'];
    final seen = <int>{};
    await t.pumpWidget(page(true));
    // an animated picture gives its first frame only with a pump, so waiting for precacheImage would hang
    for (var k = 0; k < 12; k++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
      await t.pump(const Duration(milliseconds: 20));
    }
    for (var k = 0; k < 24; k++) {
      await t.pump(const Duration(milliseconds: 90));
      await t.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 60));
        final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2.75);
        final raw = (await im.toByteData())!.buffer.asUint32List();
        seen.add(Object.hashAll([for (var i = 0; i < raw.length; i += 97) raw[i]]));
        if (dir != null) File('$dir/${k.toString().padLeft(2, '0')}.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      });
    }
    expect(seen.length, greaterThan(8));
    await t.pumpWidget(page(false));
    expect(find.byType(CpSeatArt), findsNothing);
    await t.pump(const Duration(seconds: 1));
    expect(t.binding.transientCallbackCount, 0); // nothing goes on working
  });
}
