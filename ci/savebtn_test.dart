// Every owner setting has its own Save: moving a line sends nothing and stays where it was put, Save sends it, "Saved" comes
// only when the server answered with that value, and a refused save keeps the choice on the screen.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/gamescontrol.dart';
import 'package:second/ownerplus.dart';
import 'package:second/savebtn.dart';
import 'package:second/wheelgames.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _H implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Res extends Stream<List<int>> implements HttpClientResponse {
  final String txt;
  _Res(this.txt);
  @override
  int get statusCode => 200;
  @override
  HttpHeaders get headers => _H();
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? d, {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream.value(utf8.encode(txt)).listen(d, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Req implements HttpClientRequest {
  final String path;
  String body = '';
  _Req(this.path);
  @override
  HttpHeaders get headers => _H();
  @override
  void write(Object? o) => body += '$o';
  @override
  Future<HttpClientResponse> close() async => _Res(jsonEncode(_answer(path, jsonDecode(body) as Map)));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> postUrl(Uri u) async => _Req(u.path);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _O extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? c) => _Client();
}

// the server of this test
final wins = <String, num>{'bf': 96}, luck = <String, num>{};
final cfg = <String, dynamic>{'luckyPct': 82, 'gamesOff': <String>['Quiz Battle']};
final asked = <String>[]; // changes only
bool deaf = false; // the server says no

Map _answer(String path, Map b) {
  if (path == '/ban/config') return {'ok': true, 'config': cfg};
  final change = path == '/ban/setconfig' || b['g'] != null;
  if (change) asked.add(path);
  if (change && deaf) return {'ok': false, 'error': 'Wrong password'};
  if (path == '/ban/setconfig') {
    cfg.addAll(Map<String, dynamic>.from(b['config'] as Map));
    return {'ok': true, 'config': cfg};
  }
  for (final g in kWheelGames) {
    if (b['g'] != g.key && b['g'] != 'all') continue;
    if (b['w'] != null) wins[g.key] = b['w'] as num;
    if (b['a'] != null) luck[g.key] = b['a'] as num;
  }
  return {'ok': true, 'wins': wins, 'luck': luck};
}

Future<void> _settle(WidgetTester w, [int ms = 300]) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await w.runAsync(() => Future.delayed(const Duration(milliseconds: 5)));
    await w.pump(const Duration(milliseconds: 50));
  }
  for (Object? e = w.takeException(); e != null; e = w.takeException()) {
    if ('$e'.contains('overflowed')) fail('$e');
  }
}

Finder _in(String key, Finder f) => find.descendant(of: find.byKey(ValueKey(key)), matching: f);

Future<void> _open(WidgetTester w) async {
  w.view.physicalSize = const Size(1080, 42000);
  w.view.devicePixelRatio = 3;
  addTearDown(w.view.reset);
  await w.pumpWidget(MaterialApp(theme: ThemeData.dark(), home: const GamesControlPage(pass: 'x')));
  await _settle(w);
}

void _move(WidgetTester w, String key, double v) => w.widget<Slider>(_in(key, find.byType(Slider))).onChanged!(v);

void main() {
  setUpAll(() async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    HttpOverrides.global = _O();
    asked.clear();
    deaf = false;
  });

  testWidgets('winning rounds: stays, Save sends, Saved after the answer', (w) async {
    await _open(w);
    expect(_in('wins bf', find.text('96%')), findsOneWidget);
    _move(w, 'wins bf', 95);
    await _settle(w);
    expect(_in('wins bf', find.text('95%')), findsOneWidget);
    expect(_in('wins bf', find.text('Not saved yet')), findsOneWidget);
    expect(asked, isEmpty);
    expect(wins['bf'], 96);
    await w.tap(_in('wins bf', find.text('Save')));
    await _settle(w);
    expect(wins['bf'], 95);
    expect(_in('wins bf', find.text('Saved')), findsOneWidget);
    expect(_in('wins bf', find.text('95%')), findsOneWidget);
  });

  testWidgets('a refused save says why and keeps the choice', (w) async {
    await _open(w);
    deaf = true;
    _move(w, 'wins bf', 70);
    await _settle(w);
    await w.tap(_in('wins bf', find.text('Save')));
    await _settle(w);
    expect(_in('wins bf', find.textContaining('Wrong password')), findsOneWidget);
    expect(_in('wins bf', find.text('Saved')), findsNothing);
    expect(_in('wins bf', find.text('70%')), findsOneWidget);
    deaf = false;
    await w.tap(_in('wins bf', find.text('Save')));
    await _settle(w);
    expect(_in('wins bf', find.text('Saved')), findsOneWidget);
    expect(wins['bf'], 70);
  });

  testWidgets('coins that come back: the number that was picked stays, the top is what is possible', (w) async {
    await _open(w);
    final s = w.widget<Slider>(_in('back', find.byType(Slider)));
    expect(s.max, 95);
    for (final pct in [90.0, 80.0, 95.0]) {
      _move(w, 'back', pct);
      await _settle(w);
      await w.tap(_in('back', find.text('Save')));
      await _settle(w, 20000); // one change a second
      expect(_in('back', find.text('Saved')), findsOneWidget, reason: '$pct');
      expect(_in('back', find.text('${pct.round()}%')), findsOneWidget, reason: '$pct $wins');
    }
    expect({for (final g in kWheelGames) wins[g.key]}, {100});
  });

  testWidgets('each other setting of the page: nothing without Save', (w) async {
    await _open(w);
    _move(w, 'lucky', 77);
    w.widget<Switch>(_in('on bf', find.byType(Switch))).onChanged!(false);
    await w.tap(_in('size bf', find.text('Big wins')));
    await w.tap(_in('chips', find.text('500 - 100K')));
    await w.tap(_in('most', find.text('No limit')));
    await _settle(w);
    expect(asked, isEmpty);
    for (final k in ['lucky', 'on bf', 'size bf', 'chips', 'most']) {
      await w.tap(_in(k, find.text('Save')));
      await _settle(w);
      expect(_in(k, find.text('Saved')), findsOneWidget, reason: k);
    }
    expect(cfg['luckyPct'], 77);
    expect(cfg['wheelBig'], true);
    expect(cfg['wheelMax'], 0);
    expect(luck['bf'], 0.96);
    expect(cfg['gamesOff'], ['Quiz Battle', 'Bounty Football']); // what was closed before stays closed
  });

  testWidgets('App control: switches, a game and the numbers each with Save', (w) async {
    w.view.physicalSize = const Size(1080, 42000);
    w.view.devicePixelRatio = 3;
    addTearDown(w.view.reset);
    await w.pumpWidget(const MaterialApp(home: Scaffold(body: AppControlTab(pass: 'x'))));
    await _settle(w);
    await w.tap(_in('walletOff', find.byType(Switch)));
    await w.tap(_in('idsPerPhone', find.byIcon(Icons.add_circle_outline)));
    await w.tap(_in('game Lucky 77', find.byType(Switch)));
    await w.enterText(_in('notice', find.byType(TextField)), 'Hello');
    await _settle(w);
    expect(asked, isEmpty);
    for (final k in ['walletOff', 'idsPerPhone', 'game Lucky 77', 'notice']) {
      await w.tap(_in(k, find.text('Save')));
      await _settle(w);
      expect(_in(k, find.text('Saved')), findsOneWidget, reason: k);
    }
    expect([cfg['walletOff'], cfg['idsPerPhone'], cfg['notice']], [true, 1, 'Hello']);
    expect(cfg['gamesOff'], containsAll(['Quiz Battle', 'Lucky 77']));
  });

  testWidgets('a choice that is not saved yet survives scrolling', (w) async {
    var v = 1;
    await w.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      Setting<int>(key: const ValueKey('a'), value: v, save: (x) async => null, builder: (_, x, set) => TextButton(onPressed: () => set(x + 1), child: Text('n$x'))),
      for (var i = 0; i < 60; i++) const SizedBox(height: 100),
    ]))));
    await w.tap(find.text('n1'));
    await w.pump();
    await w.drag(find.byType(ListView), const Offset(0, -4000));
    await w.pumpAndSettle();
    await w.drag(find.byType(ListView), const Offset(0, 5000));
    await w.pumpAndSettle();
    expect(find.text('n2'), findsOneWidget);
  });
}
