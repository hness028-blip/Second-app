// A win of a coin game is saved at once, but the wallet on the screen grows only when the wheel has stopped (owner 31 Dec).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/me.dart' show fmt;
import 'package:second/state.dart';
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
  String body = '';
  @override
  HttpHeaders get headers => _H();
  @override
  void write(Object? o) => body += '$o';
  @override
  Future<HttpClientResponse> close() => _answer(jsonDecode(body) as Map);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> postUrl(Uri u) async => _Req();
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _O extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? c) => _Client();
}

late DateTime _start;
var _from = 30.2; // second of round 1000 at which the test begins
const _r = 1000;
int get _now => ((_r * 45 + _from) * 1000).toInt() + DateTime.now().difference(_start).inMilliseconds;
double get _sec => (_now - _r * 45000) / 1000;

Future<HttpClientResponse> _answer(Map b) =>
    Future.value(_Res(jsonEncode({'ok': true, 'now': _now, 'res': {if (_sec >= 30.5) '$_r': 1}, 'hist': List.filled(12, 0), 'luck': 1, 'wins': 100})));

const _had = 7000, _bet = 500;

Future<void> _setUp(WidgetTester w, double from, {bool beans = false}) async {
  setupFirebaseCoreMocks();
  SharedPreferences.setMockInitialValues({
    'wheelPend_': jsonEncode([for (final g in kWheelGames) {'g': g.key, 'r': _r, 'b': {'1': _bet}, if (!beans) 'c': {'1': _bet}}])
  });
  HttpOverrides.global = _O();
  // there is no database in a test: looking at a round finds nothing, without an error
  w.binding.defaultBinaryMessenger.setMockMessageHandler('dev.flutter.pigeon.cloud_firestore_platform_interface.FirebaseFirestoreHostApi.documentReferenceSnapshot',
      (_) async => const StandardMessageCodec().encodeMessage(['none']));
  w.view.physicalSize = const Size(400, 850);
  w.view.devicePixelRatio = 1;
  addTearDown(w.view.reset);
  Me.gold = beans ? 0 : _had;
  Me.beans = beans ? _had : 0;
  _from = from;
  await w.runAsync(() async {
    await Firebase.initializeApp();
    _start = DateTime.now();
    _last = _now;
  });
}

/// real time and test time go on together until [stop]
var _last = 0;
Future<void> _run(WidgetTester w, bool Function() stop) async {
  for (var i = 0; i < 400 && !stop(); i++) {
    // a slow picture must not leave the test clock behind the real one: a timer started then would end too early
    for (var k = 0; k < 9; k++) {
      final a = _now;
      await w.pump(Duration(milliseconds: a - _last));
      _last = a;
      if (_now - a < 60) break;
    }
    await w.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
    while (w.takeException() != null) {}
  }
}

Future<void> _end(WidgetTester w) async {
  await w.pumpWidget(const SizedBox());
  await w.pump(const Duration(seconds: 25));
  while (w.takeException() != null) {}
}

void main() {
  // One file run = one game (the played rounds are read once for each start of the app): --dart-define=G=0 ...
  const n = int.fromEnvironment('G'), how = String.fromEnvironment('HOW', defaultValue: 'play');
  final g = kWheelGames[n], win = _bet * g.items[1].x;
  bool on(int v) => find.text(fmt(v)).evaluate().isNotEmpty;
  bool card() => find.text('Top winners of this round').evaluate().isNotEmpty;

  testWidgets('${wheelName(g)}, $how: the win is seen only when the wheel has stopped', (w) async {
    final beans = how == 'beans';
    await _setUp(w, how == 'late' ? 34.0 : 30.2, beans: beans);
    int real() => beans ? Me.beans : Me.gold;
    await w.pumpWidget(MaterialApp(home: Scaffold(body: WheelSheet(g))));
    await _run(w, () => real() != _had);
    final paid = _sec;
    expect(real(), _had + win); // safe at once
    expect(paid, lessThan(37));
    if (!beans) expect(Me.spend(_had + 1, game: true, what: ''), false); // not to be spent before it is seen

    if (how == 'close') {
      await w.pumpWidget(const SizedBox());
      await w.pump();
      while (w.takeException() != null) {}
      expect(Me.goldNow, _had);
      await _run(w, () => _sec > 36);
      expect(Me.goldNow, _had);
      await w.pumpWidget(MaterialApp(home: Scaffold(body: WheelSheet(g)))); // opened again in the same round
    }
    var early = false, ok = false;
    double? seen;
    await _run(w, () {
      ok |= on(_had);
      if (seen == null && on(_had + win)) {
        seen = _sec;
        early = _sec < 38.0; // the wheel stops at 38
      }
      return card() && seen != null;
    });
    debugPrint('${wheelName(g)} $how: saved at ${paid.toStringAsFixed(1)} s, seen at ${seen?.toStringAsFixed(1)} s');
    expect([ok, early, card()], [true, false, true]);
    expect(seen, lessThan(40.5));
    expect(find.textContaining('You won'), findsOneWidget);
    if (!beans) expect(Me.beansNow, win ~/ 100);
    expect(real(), _had + win); // paid once
    await _end(w);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
