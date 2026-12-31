// A coin game whose answer from the server gets lost on the way: the round must still come to its end.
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
var _lost = 0;
const _r = 1000;
int get _now => ((_r * 45 + 28.5) * 1000).toInt() + DateTime.now().difference(_start).inMilliseconds; // 28.5 s into round 1000

Future<HttpClientResponse> _answer(Map b) {
  final done = _now >= _r * 45000 + 30500;
  if (done && _lost++ == 0) return Completer<HttpClientResponse>().future; // the first answer after the play time never comes
  return Future.value(_Res(jsonEncode({'ok': true, 'now': _now, 'res': {if (done) '$_r': 1}, 'hist': List.filled(12, 0), 'luck': 1, 'wins': 100})));
}

void main() {
  for (final g in [kWheelGames[0], kWheelGames[6], kWheelGames[7]]) {
    testWidgets('${wheelName(g)}: a lost answer does not hold the round', (w) async {
      setupFirebaseCoreMocks();
      SharedPreferences.setMockInitialValues({});
      HttpOverrides.global = _O();
      w.view.physicalSize = const Size(400, 850);
      w.view.devicePixelRatio = 1;
      addTearDown(w.view.reset);
      var shown = false, seen = 0.0;
      await w.runAsync(() async {
        await Firebase.initializeApp();
        _start = DateTime.now();
        _lost = 0;
      });
      await w.pumpWidget(MaterialApp(home: Scaffold(body: WheelSheet(g))));
      // the game's timers run in test time, its clock in real time
      for (var i = 0; i < 280 && !shown; i++) {
        await w.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
        await w.pump(const Duration(milliseconds: 50));
        final e = w.takeException();
        if (e != null && !'$e'.contains('channel')) debugPrint('$e'.split('\n').first);
        shown = find.text('Top winners of this round').evaluate().isNotEmpty;
        seen = (_now - _r * 45000) / 1000;
      }
      await w.pumpWidget(const SizedBox());
      await w.pump(const Duration(seconds: 25)); // the lost call gives up
      while (w.takeException() != null) {}
      debugPrint('${wheelName(g)}: shown $shown at ${seen.toStringAsFixed(1)} s');
      expect(shown, true);
    }, timeout: const Timeout(Duration(seconds: 90)));
  }
}
