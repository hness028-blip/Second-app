import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/gamesafe.dart';
import 'package:second/snake.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 31, 12);
  Map<String, dynamic> game(int n, {String state = 'play', int turn = 0, int ago = 0}) => {
        'players': [for (var i = 0; i < n; i++) {'uid': 'u$i', 'name': 'N$i'}],
        'state': state, 'turn': turn, 'host': 'u0', 'at': Timestamp.fromDate(now.subtract(Duration(seconds: ago))),
      };

  test('a table left behind is free again, a live one is not', () {
    expect(gameDead(game(2, ago: 300), 2, now), false);
    expect(gameDead(game(2, ago: 700), 2, now), true);
    expect(gameDead(game(2, state: 'wait', ago: 200), 2, now), true); // full, nobody started
    expect(gameDead(game(1, state: 'wait', ago: 200), 2, now), false); // somebody waits for a partner
    expect(gameDead(game(1, state: 'wait', ago: 2000), 2, now), true);
    expect(gameDead({}, 2, now), false);
  });

  test('who is gone twice in a row is out, the others play on', () {
    final d = game(3, turn: 1);
    var passed = 0;
    void idle() => gameIdle(d, 2, (s) {
          passed++;
          d['turn'] = (s + 1) % gamePlayers(d).length;
        }, null);
    idle(); // u1
    expect([passed, d['turn'], gamePlayers(d).length], [1, 2, 3]);
    d['turn'] = 1; // the others have played, u1 again
    idle();
    expect(gamePlayers(d).map((p) => p['uid']), ['u0', 'u2']);
    expect([d['state'], d['turn']], ['play', 1]); // now u2
  });

  test('chess: the one who stays wins', () {
    final d = game(2, turn: 0);
    gameIdle(d, 1, (_) {}, null);
    expect([d['state'], d['winner'], d['host']], ['done', 'N1', 'u1']);
  });

  test('the lights never jump and end on the result', () {
    for (final n in [8, 9, 16]) {
      for (final at in [31.0, 31.4, 33.0, 36.5, 37.9]) {
        final from = spinWait(at, 31, n);
        var last = from;
        for (var t = at; t <= 38; t += 0.01) {
          final p = spinTo(t, at, 38, from, 3, n);
          expect(p >= last - 1e-9, true);
          last = p;
        }
        expect(spinTo(38, at, 38, from, 3, n) % n, closeTo(3, 1e-6));
      }
    }
    expect(spinTo(38, 31, 38, 0, 3, 9), 48); // answer in time: five turns, as before
    expect(roundOf(449.8, 45, 10), 10); // the clock goes back a little: the round stays
    expect(roundOf(450.1, 45, 9), 10);
  });

  testWidgets('snake: swiping down turns the snake and leaves the sheet where it is', (w) async {
    SharedPreferences.setMockInitialValues({});
    w.view.physicalSize = const Size(400, 900);
    w.view.devicePixelRatio = 1;
    addTearDown(w.view.reset);
    await w.pumpWidget(MaterialApp(home: Builder(builder: (c) => TextButton(onPressed: () => openSnake(c), child: const Text('go')))));
    await w.tap(find.text('go'));
    await w.pumpAndSettle();
    final top = w.getTopLeft(find.byType(SnakeGame)).dy;
    await w.tap(find.textContaining('Tap to start'));
    await w.pump();
    final head = find.byType(Positioned).last;
    final y = w.getTopLeft(head).dy;
    final g = await w.startGesture(const Offset(200, 300));
    for (var i = 0; i < 60; i++) {
      await g.moveBy(const Offset(0, 1.2)); // tiny steps, like a 120 Hz screen
    }
    await w.pump(const Duration(milliseconds: 200));
    await w.pump(const Duration(milliseconds: 200));
    expect(w.getTopLeft(find.byType(SnakeGame)).dy, top);
    expect(w.getTopLeft(find.byType(Positioned).last).dy, greaterThan(y));
    await g.up();
    await w.pumpWidget(const SizedBox());
  });
}
