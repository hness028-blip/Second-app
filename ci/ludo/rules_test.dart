// Computers play every game to the end, many times: no game may hang, break or pay out more coins than were put in.
import 'dart:convert';
import 'dart:math';

import 'package:affiludo/ludo/rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void run(String g, int n, String mode, int times, {int limit = 6000}) {
    test('$g $n $mode', () {
      var steps = 0;
      final wins = List.filled(n, 0);
      for (var k = 0; k < times; k++) {
        final r = Random(k * 7 + n);
        final rules = Rules.all[g]!;
        var s = rules.start(n, mode: mode, bet: 100, r: r);
        var i = 0;
        while (s['over'] != true) {
          expect(i++ < limit, true, reason: 'game $k never ends');
          final t = s['turn'] as int;
          final a = rules.bot(s, t, r);
          expect(a, isNotNull, reason: 'no idea in game $k');
          expect(rules.act(s, t, a!, r), true, reason: 'move refused: $a in game $k');
          s = Map<String, dynamic>.from(jsonDecode(jsonEncode(s)) as Map); // the way it travels to the other phones
        }
        steps += i;
        final p = rules.pays(s, 100);
        if (g != 'patti') expect(p.fold<int>(0, (a, b) => a + b) <= 100 * n, true, reason: 'pays $p');
        for (final w in rules.winners(s)) {
          wins[w]++;
        }
        expect(rules.winners(s), isNotEmpty);
      }
      // ignore: avoid_print
      print('$g $n $mode: ${steps ~/ times} moves, wins $wins');
    });
  }

  for (final m in ['classic', 'quick', 'arrow']) {
    run('ludo', 2, m, 30);
    run('ludo', 4, m, 30);
  }
  run('ludo', 4, 'team', 30);
  run('snakes', 4, '', 30);
  run('domino', 2, '', 40);
  run('domino', 4, '', 40);
  run('patti', 3, '', 40);
  run('patti', 5, '', 40);
  run('carrom', 2, '', 3, limit: 600);
  run('pool', 2, '', 3, limit: 600);
}
