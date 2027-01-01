// A gift is on the screen the moment it is played (owner 1 Jan), also when its film is not on the phone yet.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/giftfilms.dart';
import 'package:second/pack.dart';
import 'package:second/swirlshow.dart';
import 'package:second/ui.dart';

const _film = 'assets/ga_redkiss.webp';
const _gift = Gift('Red Kiss', 'ga_redkiss', 5000, 'Couple');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  // a small moving picture in place of the film
  final film = File('assets/lk_coin.webp').existsSync() ? File('assets/lk_coin.webp').readAsBytesSync() : File('assets/still_g_ga_redkiss.webp').readAsBytesSync();
  late HttpServer srv;
  final asked = <String>[];
  var hold = Completer<void>(); // the server answers the film only after this
  var cut = false; // the line breaks in the middle, once
  final other = Uint8List(4000);

  setUp(() async {
    asked.clear();
    cut = false;
    hold = Completer<void>();
    for (final n in const [98, 99]) {
      final d = Directory('${Pack.dir}$n');
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
    Pack.index = {
      _film: (0, film.length, 99),
      for (var i = 0; i < 30; i++) 'assets/x$i.webp': (i * 4000, 4000, 98),
    };
  });
  setUpAll(() async {
    srv = await HttpServer.bind('127.0.0.1', 0);
    packHome = 'http://127.0.0.1:${srv.port}';
    srv.listen((q) async {
      final r = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(q.headers.value('range')!)!;
      final a = int.parse(r[1]!), b = int.parse(r[2]!), big = q.uri.path.contains('pack-99');
      asked.add('${big ? 'film' : 'x'} $a');
      q.response.statusCode = 206;
      if (!big) {
        await Future.delayed(const Duration(milliseconds: 300));
        q.response.add(other);
        return q.response.close();
      }
      await hold.future;
      if (cut) {
        cut = false;
        q.response.contentLength = b - a + 1;
        final s = await q.response.detachSocket();
        s.add(film.sublist(a, a + film.length ~/ 2));
        await s.flush();
        await Future.delayed(const Duration(milliseconds: 100));
        return s.destroy();
      }
      q.response.add(film.sublist(a, b + 1));
      return q.response.close();
    });
  });
  tearDownAll(() => srv.close(force: true));

  test('a played gift does not stand behind 30 other pictures', () async {
    hold.complete();
    final rest = [for (var i = 0; i < 30; i++) Pack.get('assets/x$i.webp')];
    final late = Pack.get(_film); // somebody only looked at it: it waits
    await Future.delayed(const Duration(milliseconds: 100));
    expect(asked.any((x) => x.startsWith('film')), false);
    final c = Stopwatch()..start();
    expect(await Pack.rush(_film), true);
    expect(c.elapsedMilliseconds, lessThan(400));
    expect(asked.where((x) => x.startsWith('film')).length, 1); // not twice
    expect(await late, film);
    await Future.wait(rest);
    expect(await Pack.here(_film), true);
  });

  test('a broken line goes on from where it was', () async {
    hold.complete();
    cut = true;
    expect(await Pack.get(_film), film);
    expect(asked.first, 'film 0');
    expect(int.parse(asked[1].split(' ')[1]), greaterThan(0));
  });

  Future<void> show(WidgetTester t, VoidCallback done) async {
    await t.pumpWidget(PackScope(child: MaterialApp(home: VideoGiftShow(key: UniqueKey(), gift: _gift, onDone: done))));
    await real(t, 200);
  }

  testWidgets('its picture is there at once, then the film takes over', (t) async {
    var done = false;
    await show(t, () => done = true);
    expect(find.byType(SwirlBurstShow), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    hold.complete();
    await real(t, 1500);
    expect(find.byType(SwirlBurstShow), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    expect(done, false);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 8));
    await t.pump();
    expect(done, true);
    await t.pumpWidget(const SizedBox());
    // the second time: the film straight away, no picture before it
    await show(t, () {});
    await real(t, 500);
    expect(find.byType(SwirlBurstShow), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('a film that does not come: the picture to the end, nothing minutes later', (t) async {
    var done = 0;
    await show(t, () => done++);
    expect(find.byType(SwirlBurstShow), findsOneWidget);
    await t.pump(const Duration(milliseconds: 8100));
    expect(done, 1);
    hold.complete();
    await real(t, 500);
    expect(find.byType(SwirlBurstShow), findsOneWidget); // the film does not start any more
    expect(done, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  test('the list of films to bring ahead', () {
    final l = GiftFilms.all;
    for (final p in kWorldGifts) {
      expect(l.indexOf('assets/$p.webp'), inInclusiveRange(0, kWorldGifts.length - 1), reason: p);
    }
    expect(l, contains(_film));
    final pack = File('assets/pack.txt').existsSync() ? File('assets/pack.txt').readAsStringSync() : ''; // after ci/pack.py they are there
    for (final f in l) {
      expect(File(f).existsSync() || pack.contains('$f '), true, reason: f);
    }
  });
}

/// real time (internet, pictures) inside a widget test
Future<void> real(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 50; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
    await t.pump(const Duration(milliseconds: 1));
  }
}
