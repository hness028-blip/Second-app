// A round without a winning sign: shown as X0 in every coin game, and a round I lost is still known as played
// when the game is closed and opened again before the next one.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
const _r = 1000;
var _from = 38.0;
int get _now => ((_r * 45 + _from) * 1000).toInt() + DateTime.now().difference(_start).inMilliseconds;

Future<HttpClientResponse> _answer(Map b) =>
    Future.value(_Res(jsonEncode({'ok': true, 'now': _now, 'res': {'$_r': -1}, 'hist': [for (var i = 0; i < 12; i++) i.isEven ? -1 : 0], 'luck': 1, 'wins': 55})));

Future<void> _show(WidgetTester w, WheelGame g) async {
  await w.pumpWidget(MaterialApp(home: Scaffold(body: WheelSheet(g))));
  for (var i = 0; i < 80 && find.text('Top winners of this round').evaluate().isEmpty; i++) {
    await w.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await w.pump(const Duration(milliseconds: 50));
    final e = w.takeException();
    if (e != null && !'$e'.contains('channel')) debugPrint('$e'.split('\n').first);
  }
}

void main() {
  for (final g in kWheelGames) {
    testWidgets('${wheelName(g)}: a round without a winning sign', (w) async {
      setupFirebaseCoreMocks();
      SharedPreferences.setMockInitialValues({});
      HttpOverrides.global = _O();
      w.view.physicalSize = const Size(400, 850);
      w.view.devicePixelRatio = 1;
      addTearDown(w.view.reset);
      await w.runAsync(() async {
        await Firebase.initializeApp();
        _start = DateTime.now();
      });
      wheelPendForTest([
        {'g': g.key, 'r': _r, 'b': {'0': 40000}, 'c': {'0': 40000}}
      ]);
      for (var k = 0; k < 2; k++) {
        // k = 1: closed and opened again, the round is settled by now
        await _show(w, g);
        expect(find.text('Top winners of this round'), findsOneWidget);
        expect(find.textContaining('You played'), findsOneWidget, reason: 'opened ${k + 1}x');
        expect(find.text('You did not play this round'), findsNothing);
        expect(find.byIcon(Icons.block_rounded), findsNothing);
        expect(find.byType(NoWinSign).evaluate().length, greaterThan(1));
        await w.pumpWidget(const SizedBox());
      }
      await w.pump(const Duration(seconds: 25));
      while (w.takeException() != null) {}
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}
