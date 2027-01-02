// CP levels (owner 2 Jan): gifts to each other, 30,000 coins = level 1, each next one harder, a new colour every 10 levels,
// nobody sees a CP below level 1, and only the owner's settings can give a level. CP_SHOTS=<folder> saves pictures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cpfx.dart';
import 'package:second/cplevel.dart';
import 'package:second/cplevelui.dart';
import 'package:second/cplist.dart';
import 'package:second/ownerplus.dart' show AppCfg;
import 'package:second/procard.dart' show CardCpRow;

Map<String, dynamic> who(String n, List<Cp> l) => {'uid': 'u$n', 'name': n, 'sid': '9$n', ...cpTags(l, const [])};

void main() {
  test('the steps', () {
    expect([cpLevel(0), cpLevel(29999), cpLevel(30000), cpLevel(kCpLevelAt[1] - 1), cpLevel(kCpLevelAt[1])], [0, 0, 1, 1, 2]);
    expect(kCpLevelAt.length, 100);
    var last = 0, before = 0;
    for (final x in kCpLevelAt) {
      expect(x - before, greaterThan(last)); // each one harder than the one before
      last = x - before;
      before = x;
    }
    expect(cpLevel(kCpLevelAt.last), 100);
    expect(cpLevel(1 << 50), 100);
    expect([cpMissing(0), cpMissing(30000), cpMissing(kCpLevelAt.last)], [30000, kCpLevelAt[1] - 30000, 0]);
    expect([for (final l in [0, 1, 10, 11, 20, 21, 91, 100]) cpTier(l)], [0, 0, 0, 1, 1, 2, 9, 9]);
    for (var l = 2; l <= 100; l++) {
      final (a, b, c, d, e) = cpExtras(l);
      final (v, w, x, y, z) = cpExtras(l - 1);
      expect(a >= v && b >= w && c >= x && d >= y && e >= z, true); // nothing that came goes again
      expect(b + c + d + e, w + x + y + z + (l % 5 == 0 ? 1 : 0), reason: '$l'); // one thing more every 5 levels
    }
  });

  test('colours: the same at the start, another one every 10 levels', () {
    for (final t in kCpOrder) {
      final c = cpLook(t)[0] as Color;
      expect(cpTint(c, t, 1), c);
      expect({for (var i = 0; i < 10; i++) cpTint(c, t, cpTierFrom(i)).toARGB32()}.length, 10, reason: t);
    }
    final blue = cpTint(cpLook('Best Friend')[0] as Color, 'Best Friend', 11);
    expect(blue.b > blue.r && blue.b > blue.g, true); // green becomes light blue
  });

  test('only from level 1 on, and a level of the owner counts more', () {
    final a = who('A', [Cp(uid: 'uB', name: 'B', type: 'Couple'), Cp(uid: 'uC', name: 'C', type: 'Brother')]);
    String l() => [for (final (x, lv) in cpShown(a)) '${x.name}$lv'].join(' ');
    CpPts.take({'u': {'uA_uB': {'v': 29999, 'name': 'A & B'}, 'uA_uC': {'v': 63000, 'name': 'A & C'}}});
    expect(l(), 'C2'); // the Love CP below level 1 does not hide the other one
    AppCfg.c = {CpPts.cfg: CpPts.next(null, 'uA_uB', 'Couple', 41)};
    expect(l(), 'B41 C2');
    AppCfg.c = {CpPts.cfg: CpPts.next(AppCfg.c[CpPts.cfg], 'uA_uB', 'Couple', null)};
    expect(l(), 'C2');
    AppCfg.c = {};
    // a CP from an older app has no uid: found by the name
    CpPts.take({'u': {'uA_uB': {'v': 30000, 'name': 'A & B'}}});
    expect(CpPts.level('uA', '', 'Couple', 'B'), 1);
    expect(CpPts.level('uB', '', 'Couple', 'A'), 1);
    expect(CpPts.level('uA', '', 'Couple', 'X'), 0);
    var m = <String, dynamic>{};
    for (var i = 0; i < 200; i++) {
      m = CpPts.next(m, 'u${i}_x', 'Couple', 5);
    }
    expect(m.length, CpPts.keep);
    expect(m.keys.last.startsWith('u199_x') && !m.keys.any((k) => k.startsWith('u0_x')), true);
  });

  test('every CP has its own level, and made again it begins at zero', () {
    Map<String, dynamic> board(int v, [Map b = const {}]) => {'u': {'uA_uB': {'v': v, 'name': 'A & B'}}, 'b': b};
    int lv(String t) => CpPts.level('uB', 'uA', t, 'A');
    AppCfg.c = {CpPts.cfg: {'uA_uB': 30}}; // given by build 777 to 779, to the two people
    CpPts.take(board(400000));
    expect((lv('Couple'), lv('Cousin')), (30, 30)); // CPs from before this rule keep what they have
    AppCfg.c = {};
    final was = cpLevel(400000);
    expect(lv('Couple'), was);
    // the Love CP ended, Cousin was made at 400,000: zero, and only what comes after counts, also from an older app (only 'v')
    CpPts.take(board(400000, {'uA_uB|Cousin': [5, 400000]}));
    expect((lv('Couple'), lv('Cousin')), (was, 0));
    CpPts.take(board(430000, {'uA_uB|Cousin': [5, 400000]}));
    expect(lv('Cousin'), 1);
    expect(CpPts.of('uA', 'uB', 'Cousin'), 30000);
    // a level that the owner gives belongs to this one CP
    AppCfg.c = {CpPts.cfg: CpPts.next({'uA_uB': 30}, 'uA_uB', 'Cousin', 50)};
    expect((lv('Couple'), lv('Cousin')), (30, 50));
    CpPts.take(board(430000, {'uA_uB|Cousin': [9, 430000]})); // the same kind made again
    expect(lv('Cousin'), 0);
    AppCfg.c = {};
    // the show of a level going up: only for the CP that goes up
    final b = {'uA_uB|Cousin': [9, 430000]};
    final seats = [who('A', [Cp(uid: 'uB', name: 'B', type: 'Cousin')]), who('B', [Cp(uid: 'uA', name: 'A', type: 'Cousin')])];
    expect(CpPts.ups(board(459999, b), seats), isEmpty);
    expect(CpPts.ups(board(460000, b), seats), [('A & B', 1)]);
    expect(CpPts.ups(board(460000, b), const []), isEmpty);
  });

  final dir = Platform.environment['CP_SHOTS'];
  final key = GlobalKey();
  Future<void> show(WidgetTester t, Widget w, {Size size = const Size(392, 800)}) async {
    final fonts = Platform.environment['CP_FONTS'];
    if (fonts != null) {
      await t.runAsync(() async {
        for (final f in [('Roboto', 'Roboto-Regular.ttf'), ('Roboto', 'Roboto-Black.ttf'), ('serif', 'Roboto-Black.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
          await (FontLoader(f.$1)..addFont(Future.value(ByteData.sublistView(File('$fonts/${f.$2}').readAsBytesSync())))).load();
        }
      });
    }
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = size * 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark().copyWith(textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Roboto')), home: Scaffold(backgroundColor: const Color(0xFF2A1346), body: w))));
    for (var k = 0; k < 12; k++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> shot(WidgetTester t, String n) async {
    if (dir == null) return;
    await t.runAsync(() async {
      final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      File('$dir/$n.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  testWidgets('every design in all its colours', (t) async {
    await show(
        t,
        SingleChildScrollView(
          child: Column(children: [
            for (final (ty, c) in const [('Couple', false), ('Couple', true), ('Brother', false), ('Best Friend', false), ('Cousin', false), ('Sister', false)])
              Row(children: [for (final l in [1, 11, 21, 31, 41, 51, 61, 71, 81, 91, 100]) Padding(padding: const EdgeInsets.all(4), child: CpDemo(type: ty, name: 'A', seat: 72, level: l, couple: c))]),
          ]),
        ),
        size: const Size(1980, 640));
    expect(t.takeException(), null);
    await shot(t, 'levels');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    expect(t.binding.transientCallbackCount, 0); // nothing goes on working
  });

  testWidgets('locks: closed for people, open for the owner', (t) async {
    await show(t, ListView(children: [for (final ty in ['Couple', 'Best Friend']) Padding(padding: const EdgeInsets.all(10), child: CpSteps(type: ty, lv: 12))]));
    expect(find.byIcon(Icons.lock_rounded), findsNWidgets(16)); // 21 to 91, twice
    expect(t.takeException(), null);
    await shot(t, 'locks');
  });

  testWidgets('my CP below level 1: I see how far it is, the profile card shows nothing', (t) async {
    CpPts.take({'u': {'_uB': {'v': 12000, 'name': 'A & B'}}});
    await show(t, ListView(padding: const EdgeInsets.all(12), children: [CpLevelLine(Cp(uid: 'uB', name: 'B', type: 'Couple')), CardCpRow(d: who('A', [Cp(uid: 'uB', name: 'B', type: 'Couple')]))]));
    expect(find.text('Level 0'), findsOneWidget);
    expect(find.textContaining('Others see this CP from level 1'), findsOneWidget);
    expect(find.text('Lv.1'), findsOneWidget); // only the steps
    CpPts.take({'u': {'uA_uB': {'v': kCpLevelAt[7], 'name': 'A & B'}}});
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Lv.8'), findsOneWidget); // now the card has it
    expect(t.takeException(), null);
    await shot(t, 'line');
  });
}
