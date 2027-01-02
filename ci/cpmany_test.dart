// CP rules (owner 2 Jan): one Love CP, any number of the others, a new one never ends another, each ends with its own
// Separation card and then it is gone everywhere, also on a phone that the other person has not opened.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart' show FieldPath;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cloud.dart';
import 'package:second/cpflow.dart';
import 'package:second/cplist.dart';
import 'package:second/cpreq.dart';
import 'package:second/me.dart';
import 'package:second/procard.dart' show cpsOf;
import 'package:second/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Cp cp(String n, String t, {int at = 0, bool off = false}) => Cp(uid: 'u$n', name: n, type: t, at: at, off: off);
String say(Iterable<Cp> l) => [for (final x in l) '${x.name}|${x.type}'].join(' ');
Map<String, dynamic> seat(String n, List<Cp> l, [List<String> ended = const []]) => {'uid': 'u$n', 'name': n, ...cpTags(l, ended)};

Future<void> again() async => Me.restore(jsonDecode((await SharedPreferences.getInstance()).getString('state')!) as Map<String, dynamic>);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Me.reset();
    Me.name = 'Me';
  });

  test('a new CP ends no other one, also with the same person', () {
    final l = <Cp>[];
    for (final x in [cp('Ali', 'Brother'), cp('Sana', 'Couple'), cp('Omar', 'Brother'), cp('Sana', 'Best Friend'), cp('Sana', 'Couple')]) {
      cpAdd(l, x);
    }
    expect(say(cpSorted(l)), 'Sana|Couple Ali|Brother Omar|Brother Sana|Best Friend');
  });

  test('the CPs of older apps stay, and what an older app changes afterwards counts', () async {
    Me.opts['cpOff_Omar'] = true;
    SharedPreferences.setMockInitialValues({'state': jsonEncode({'cps': {'Ali': 'Brother', 'Sana': 'Couple', 'Omar': 'Cousin'}, 'opts': {'cpOff_Omar': true}})});
    await Me.load();
    expect(say(Me.cpl), 'Ali|Brother Sana|Couple Omar|Cousin');
    expect([for (final x in Me.cpl) x.off], [false, false, true]);
    cpAdd(Me.cpl, cp('Sana', 'Sister', at: 5));
    Me.cpx = ['uZ|Couple|9'];
    await Me.save();
    await again();
    expect(say(Me.cpl), 'Ali|Brother Sana|Couple Omar|Cousin Sana|Sister');
    expect((Me.cpl.last.uid, Me.cpl.last.at), ('uSana', 5));
    expect(Me.cpx, ['uZ|Couple|9']);
    expect(Me.cps, {'Sana': 'Couple', 'Ali': 'Brother', 'Omar': 'Cousin'}); // what an older app reads: nothing it does not know
    // an older app on the same account ended Ali and made Zara
    final st = jsonDecode((await SharedPreferences.getInstance()).getString('state')!) as Map<String, dynamic>;
    st['cps'] = {'Sana': 'Couple', 'Omar': 'Cousin', 'Zara': 'Brother'};
    await Me.restore(st);
    expect(say(Me.cpl), 'Sana|Couple Omar|Cousin Sana|Sister Zara|Brother');
  });

  test('a note ends only what it means', () {
    final l = [cp('Ali', 'Couple', at: 100), cp('Ali', 'Brother'), cp('Omar', 'Brother')];
    expect(say(cpEnded(l, {'fromUid': 'uAli', 'type': 'Couple'}, 200)), 'Ali|Couple');
    expect(say(cpEnded(l, {'fromUid': 'uAli', 'type': 'Couple'}, 50)), ''); // made again after that note
    expect(say(cpEnded(l, {'from': 'Ali'}, 200)), 'Ali|Couple Ali|Brother'); // an older app knows only the name
    expect(say(cpEnded(l, {'fromUid': 'uX', 'from': 'Ali', 'type': 'Brother'}, 200)), ''); // somebody else with that name
    l.first.rename('Ali 7');
    expect(say(cpEnded(l, {'from': 'Ali'}, 200)), 'Ali 7|Couple Ali|Brother'); // his old name
  });

  test('on the mics: gone at once when one of the two ended it, the others stay', () {
    final a = seat('A', [cp('B', 'Couple'), cp('B', 'Brother')]), b = seat('B', [cp('A', 'Couple'), cp('A', 'Brother')]);
    expect(cpOfTwo(a, b), 'Couple');
    expect(cpOfTwo(seat('A', [cp('B', 'Brother')], ['uB|Couple|1']), b), 'Brother'); // B's phone is off and still says Love
    expect(cpOfTwo(seat('A', [], ['uB|Couple|1', 'uB|Brother|1']), b), null);
    expect(cpOfTwo(b, seat('A', [cp('B', 'Brother')], ['uB|Couple|1'])), 'Brother'); // the other way round on the mics
    expect(cpOfTwo(seat('A', [cp('B', 'Couple', off: true), cp('B', 'Brother')]), b), 'Brother'); // Love switched off for the mics
    // one of them has an older app
    expect(cpOfTwo({'uid': 'uA', 'name': 'A', 'cp': 'B|Couple', 'cps': ['B|Couple']}, {'uid': 'uB', 'name': 'B'}), 'Couple');
    expect(cpOfTwo({'uid': 'uA', 'name': 'A', 'cps': ['B|Couple']}, seat('B', [], ['uA|Couple|1'])), null);
    // a new name does not end a CP, and somebody else with the old name does not get it
    expect(cpOfTwo({...a, 'name': 'New'}, {...b, 'cps': [], 'cpu': []}), 'Couple');
    expect(cpOfTwo(a, {'uid': 'uX', 'name': 'B', ...cpTags([], [])}), null);
  });

  test('chat lines and the public card lose it too', () {
    final line = seat('A', [cp('B', 'Couple'), cp('C', 'Brother')]);
    expect(cpOnLine(line, []), 'B|Couple');
    expect(cpOnLine(line, [seat('A', [cp('C', 'Brother')])]), 'C|Brother'); // A ended it, the line is older
    expect(cpOnLine(line, [seat('B', [], ['uA|Couple|1'])]), 'C|Brother'); // B ended it
    expect(cpCut(line, 'uB', 'B', 'Couple'), {'cp': 'C|Brother', 'cps': ['C|Brother'], 'cpOff': [], 'cpu': ['uC|Brother']});
    expect(cpCut({'cp': 'B|Couple', 'cps': ['B|Couple']}, 'uB', 'B', 'Couple')['cp'], ''); // the card of an older app
  });

  test('one Love CP: a second one is refused before a card is used', () {
    Me.cpl = [cp('Sana', 'Couple')];
    expect(CpReq.whyNot('Couple', {'uid': 'uZ', 'name': 'Z'}), contains('Love CP with Sana'));
    for (final t in kCpOrder.skip(1)) {
      expect(CpReq.whyNot(t, {'uid': 'uZ', 'name': 'Z'}), '');
      expect(CpReq.whyNot(t, seat('Sana', [cp('Me', 'Couple')])), '');
    }
    Me.cpl = [cp('Omar', 'Brother')];
    expect(CpReq.whyNot('Brother', {'uid': 'uOmar', 'name': 'Omar'}), contains('already have'));
    expect(CpReq.whyNot('Couple', seat('Z', [cp('Q', 'Couple')])), contains('Z already has a Love CP'));
  });

  test('the account takes every map as a whole, so an ended CP does not come back with the next login', () {
    final f = Cloud.walletFields({'cps': {'A': 'Couple'}, 'opts': {}}, false);
    expect(f, [FieldPath(const ['wallet', 'cps']), FieldPath(const ['wallet', 'opts']), 'walletAt']);
  });

  Future<void> shot(WidgetTester t, GlobalKey key, String name) async {
    final dir = Platform.environment['CP_SHOTS'];
    if (dir == null) return;
    await t.runAsync(() async {
      final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
      File('$dir/$name.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  }

  Future<GlobalKey> open(WidgetTester t, Widget w) async {
    final fonts = Platform.environment['CP_FONTS'];
    if (fonts != null) {
      await t.runAsync(() async {
        for (final f in [('Roboto', 'Roboto-Regular.ttf'), ('Roboto', 'Roboto-Bold.ttf'), ('Roboto', 'Roboto-Black.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
          await (FontLoader(f.$1)..addFont(Future.value(ByteData.sublistView(File('$fonts/${f.$2}').readAsBytesSync())))).load();
        }
      });
    }
    t.view.devicePixelRatio = 2.75;
    t.view.physicalSize = const Size(1080, 2100);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark().copyWith(textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'Roboto')), home: w)));
    for (var k = 0; k < 8; k++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 30));
    }
    return key;
  }

  testWidgets('the CP sheet of a private chat: each CP with End, the others to send, a second Love with its reason', (t) async {
    Me.cpl = [cp('Sana', 'Couple'), cp('Ali', 'Brother')];
    Me.bag = {'card_bsep': 2, 'card_bff': 1};
    Cp? ended;
    String? sent;
    final key = await open(t, Scaffold(body: CpWithPerson(who: seat('Ali', [cp('Me', 'Brother')]), end: (x) => ended = x, offer: (x) => sent = x)));
    final low = find.text('Buy and send', skipOffstage: false);
    final seen = <String>{};
    void look() => seen.addAll([for (final n in ['Sister', 'Cousin', 'Relative']) if (find.ancestor(of: low, matching: find.byType(ListTile)).evaluate().any((e) => find.descendant(of: find.byWidget(e.widget), matching: find.textContaining(n)).evaluate().isNotEmpty)) n]);
    look();
    expect(find.text('End'), findsOneWidget);
    expect(find.text('Relation Separation Card: x2 in Bag'), findsOneWidget);
    expect(find.textContaining('Love CP with Sana'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget); // the Best Friend card of the Bag
    await shot(t, key, 'pm');
    await t.drag(find.byType(ListView), const Offset(0, -400)); // the list slides: how much fits depends on the font
    await t.pump();
    look();
    expect(seen, {'Sister', 'Cousin', 'Relative'});
    await t.drag(find.byType(ListView), const Offset(0, 400));
    await t.pump();
    await t.tap(find.text('End'));
    await t.tap(find.text('Send'));
    expect((ended!.type, sent), ('Brother', 'Best Friend'));
    expect(t.takeException(), null);
  });

  testWidgets('Separation cards stand in the Bag, and one ends only the CP that was picked', (t) async {
    Me.cpl = [cp('Sana', 'Couple'), cp('Ali', 'Brother'), cp('Omar', 'Best Friend')];
    Me.bag = {'card_sep': 1, 'card_bsep': 2, 'card_love': 1};
    final key = await open(t, const BagPage());
    await t.dragFrom(t.getCenter(find.text('Seat Frame')), const Offset(-900, 0)); // the tabs slide
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Cards'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Love Separation Card  x1'), findsOneWidget);
    expect(find.text('Relation Separation Card  x2'), findsOneWidget);
    await shot(t, key, 'bag');
    await t.tap(find.text('Use').last);
    await t.pumpAndSettle(const Duration(milliseconds: 50), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2)).catchError((_) => 0);
    expect(find.text('Sana'), findsNothing); // Love is not for this card
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Omar'), findsOneWidget);
    await shot(t, key, 'pick');
  });

  test('prices: both ways to get a card cost the same', () {
    expect([for (final c in kCards) c[3]], [62999, 38999, 32999, 26999, 19999, 14999, 15999, 8999]);
  });
}
