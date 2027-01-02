// Owner 1 Jan: Control > Salary & coin rates - $ <-> coins for every buyer, coins given from there, lists saved as pictures,
// the same parts the app counts with, and a half typed rupee rate never sticks.
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/control_main.dart' as control;
import 'package:second/ownerhub.dart' show pkrRate;
import 'package:second/rates.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final asked = <(String, Map<String, dynamic>)>[];
  final saved = <String, Uint8List>{};
  Future<Map<String, dynamic>> Function(String, Map<String, dynamic>)? answer;

  Future<void> open(WidgetTester t, {double w = 400, Map<String, Object> prefs = const {}}) async {
    asked.clear();
    saved.clear();
    answer = null;
    SharedPreferences.setMockInitialValues(prefs);
    t.view.physicalSize = Size(w, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: const Color(0xFF0E111C)),
        home: Scaffold(
            body: RatesPage(
                pass: 'pw',
                save: (png, name) async => saved[name] = png,
                ask: (p, b) async {
                  asked.add((p, b));
                  if (answer != null && p != '/ban/rall' && p != '/ban/staff') return answer!(p, b);
                  if (p == '/ban/rall') return {'ok': true, 'resellers': [{'rid': '555', 'super': true}, {'rid': '556'}]};
                  return {'ok': true, 'staff': {}};
                }))));
    await t.pumpAndSettle();
  }

  Finder inAnswer(String b, String s) => find.descendant(of: find.byKey(Key('answer $b')), matching: find.text(s));

  test('money', () {
    expect(coinsFor(300, 1610), 483000);
    expect(coinsFor(0.1, 1400), 140);
    expect(usdText(usdFor(50000, 1400)), '\$35.71');
    expect(usdText(1149.999), '\$1,150');
    expect(usdText(2.996), '\$3');
    expect(nice(-112643), '-112,643');
    expect(control.ControlHome, isNotNull);
  });

  testWidgets('dollars to coins, coins to dollars, a missing rate is asked for', (t) async {
    await open(t);
    await t.enterText(find.byKey(const Key('usd')), '\$300');
    await t.pump();
    expect(inAnswer('Super Reseller', '525,000 coins'), findsOneWidget);
    expect(inAnswer('Reseller', '483,000 coins'), findsOneWidget);
    expect(inAnswer('User', '420,000 coins'), findsOneWidget);
    expect(inAnswer('Sub Reseller', 'Rate daalo'), findsOneWidget);
    await t.enterText(find.byKey(const Key('coins')), '50,000');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(const Key('usd'))).controller!.text, '');
    expect(inAnswer('User', '\$35.71'), findsOneWidget);
    expect(inAnswer('Reseller', '\$31.06'), findsOneWidget);
    await t.tap(inAnswer('Sub Reseller', 'Rate daalo'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('rate')), '1500');
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Save')));
    await t.pumpAndSettle();
    expect(inAnswer('Sub Reseller', '\$33.33'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getInt('coinRate_Sub Reseller'), 1500);
  });

  Future<void> give(WidgetTester t, String b, String id) async {
    await t.enterText(find.byKey(const Key('usd')), '300');
    await t.pump();
    await t.tap(find.byKey(Key('give $b')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('give id')), id);
    await t.tap(find.text('Aage'));
    await t.pumpAndSettle();
  }

  Iterable<(String, Map<String, dynamic>)> sends() => asked.where((a) => a.$1 == '/ban/gold' || a.$1 == '/ban/rstock');

  testWidgets('coins go only after the yes, once, to the right place', (t) async {
    await open(t);
    await give(t, 'Reseller', '555');
    expect(find.textContaining('ye ID Super Reseller hai'), findsOneWidget);
    expect(sends(), isEmpty);
    await t.tap(find.text('Haan, bhejo'));
    await t.pumpAndSettle();
    expect(sends().single.$1, '/ban/rstock');
    expect(sends().single.$2, {'pass': 'pw', 'rid': '555', 'add': 483000});
    expect(find.text('Haan, bhejo'), findsNothing);
    await t.tap(find.text('Theek hai'));
    await t.pumpAndSettle();
    asked.clear();
    await give(t, 'User', '777');
    await t.tap(find.text('Haan, bhejo'));
    await t.pumpAndSettle();
    expect(sends().single.$1, '/ban/gold');
    expect(sends().single.$2, {'pass': 'pw', 'id': '777', 'gold': 420000});
  });

  testWidgets('no answer: no second press; a clear no: may try again', (t) async {
    await open(t);
    answer = (p, b) async => throw 'timeout';
    await give(t, 'User', '777');
    await t.tap(find.text('Haan, bhejo'));
    await t.pumpAndSettle();
    expect(find.text('Haan, bhejo'), findsNothing);
    expect(find.textContaining('Hisaab mein dekh lein'), findsOneWidget);
    await t.tap(find.text('Theek hai'));
    await t.pumpAndSettle();
    answer = (p, b) async => {'ok': false, 'error': 'no such ID'};
    await give(t, 'User', '778');
    await t.tap(find.text('Haan, bhejo'));
    await t.pumpAndSettle();
    expect(find.text('Nahi lage: no such ID'), findsOneWidget);
    expect(find.text('Haan, bhejo'), findsOneWidget);
  });

  testWidgets('parts as the app counts them; a saved 1 is not a rate', (t) async {
    await open(t, prefs: {'pkrRate': 1.0});
    expect(t.widget<TextField>(find.byKey(const Key('rupee'))).controller!.text, '285');
    for (final p in ['Agency / Agent', 'BD', 'Super BD', 'Manager', 'Super Manager', 'CEO']) {
      expect(find.text(p), findsOneWidget, reason: p);
    }
    expect(find.text('3%'), findsNWidgets(2));
    expect(find.text('2%'), findsNWidgets(4));
    expect(find.text('Rs 2,351'), findsOneWidget); // 4,071 - 1,150 - 14%
    expect(find.text('Rs 123'), findsNWidgets(2));
    Future<void> save() async {
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
    }

    await t.enterText(find.byKey(const Key('rupee')), '2');
    await t.pump();
    await save();
    expect(find.textContaining('Not saved: poora rate'), findsOneWidget);
    expect(await pkrRate(), 285);
    await t.enterText(find.byKey(const Key('rupee')), '290');
    await t.pump();
    expect(await pkrRate(), 285); // typing alone keeps nothing
    await save();
    expect(find.text('Saved'), findsOneWidget);
    expect(await pkrRate(), 290);
  });

  testWidgets('pictures, and nothing too wide on a small phone', (t) async {
    await open(t, w: 340, prefs: {'coinRate_Sub Reseller': 1500});
    await t.enterText(find.byKey(const Key('usd')), '300');
    await t.pump();
    final out = Platform.environment['RATES_OUT'];
    for (final n in ['Super Reseller rate', 'Reseller rate', 'Sub Reseller rate', 'User rate', 'Second host salary', 'Har post ka hissa', 'Mehfil host salary']) {
      await t.runAsync(() async {
        await t.tap(find.byKey(Key('pic $n')));
        for (var i = 0; i < 50 && !saved.keys.any((k) => k.startsWith('${n.replaceAll(' ', '-')}-')); i++) {
          await Future.delayed(const Duration(milliseconds: 40));
        }
      });
      await t.pump();
    }
    expect(saved.length, 7);
    expect(saved.values.every((p) => p.length > 2000 && p[1] == 0x50), true);
    expect(find.byKey(const Key('pic Second bachat')), findsNothing); // the owner's own profit has no picture
    if (out != null) saved.forEach((k, v) => File('$out/$k.png').writeAsBytesSync(v));
  });
}
