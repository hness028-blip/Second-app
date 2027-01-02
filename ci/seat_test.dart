import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/seatsafe.dart';

void main() {
  String? no(Map<String, dynamic>? v, {bool boss = false, bool owner = false, bool dead = false}) =>
      seatNo(v, 'me', boss: boss, owner: owner, dead: (_) => dead);

  test('who may sit down', () {
    expect(no(null), null);
    expect(no({'locked': false}), null);
    expect(no({'micOff': true}), null);
    expect(no({'uid': 'me'}), null);
    expect(no({'uid': 'x'}), isNotNull);
    expect(no({'uid': 'x'}, boss: true, owner: true), isNotNull);
    expect(no({'uid': 'x'}, dead: true), null); // an ID left over from before
    expect(no({'locked': true}), isNotNull);
    expect(no({'locked': true}, boss: true), null);
    expect(no({'locked': true, 'lockUntil': 5}), null); // ran out
    expect(no({'locked': true, 'ownerLock': true}, boss: true), isNotNull);
    expect(no({'locked': true, 'ownerLock': true}, boss: true, owner: true), null);
  });

  test('the phone\'s old copy is never shown as the room', () {
    final n = SeatNews();
    expect(n.take(fromCache: true), false);
    expect(n.take(fromCache: false), true);
    expect(n.live, true);
    expect(n.take(fromCache: true), true); // net gone in between: what is shown stays, nobody is taken off
    expect(n.live, false);
    n.again();
    expect(n.take(fromCache: true), false);
  });

  test('a mic that is permanently off stays off, the rest is emptied', () {
    expect(seatRest({'uid': 'x', 'micOff': true, 'micOffBy': 3}), {'micOff': true, 'micOffBy': 3});
    expect(seatRest({'uid': 'x'}), null);
  });

  group('one person, one mic (owner 2 Jan)', () {
    Map<String, dynamic> p(String u, {int hb = 100, int mv = 0}) => {'uid': u, 'name': u, 'hb': Timestamp(hb, 0), if (mv > 0) 'mv': mv};
    List<Map<String, dynamic>?> room(Map<int, Map<String, dynamic>> m) => List.generate(30, (i) => m[i]);
    List<int> of(List<Map<String, dynamic>?> s, String u) => [for (var i = 0; i < s.length; i++) if (s[i]?['uid'] == u) i];
    final t0 = DateTime(2027);

    /// sits on [at]; the room has answered before
    SeatKeeper on(int at, {int mv = 0}) {
      final k = SeatKeeper()..mine = at;
      expect(k.settle(room({at: p('me', mv: mv)}), 'me', now: t0), isEmpty);
      expect(k.mine, at);
      return k;
    }

    /// taps mic [to]
    void tap(SeatKeeper k, int to) => k
      ..moving = true
      ..mine = to
      ..sat = (to, p('me', hb: 200), t0);

    test('somebody else on two mics at the server: told, so that the old copy can be taken off', () {
      final k = on(1);
      final s = room({1: p('me'), 4: p('x', hb: 100), 7: p('x', hb: 300), 9: p('y')});
      k.settle(s, 'me', now: t0);
      expect(of(s, 'x'), [7]);
      expect([for (final (i, n, u) in k.doubles) '$i $n $u'], ['4 7 x']);
      k.settle(room({1: p('me'), 7: p('x')}), 'me', now: t0);
      expect(k.doubles, isEmpty);
    });

    test('I change my mic and old news comes in between: never on two mics', () {
      final k = on(3);
      tap(k, 13);
      final s = room({3: p('me'), 8: p('x', hb: 150)}); // somebody else's mark, the server has not moved me yet
      expect(k.settle(s, 'me', now: t0), isEmpty);
      expect(of(s, 'me'), [13]);
      expect(of(s, 'x'), [8]);
      k.moving = false; // the answer is there, the news is still late
      final late = room({3: p('me')});
      expect(k.settle(late, 'me', now: t0.add(const Duration(seconds: 2))), isEmpty);
      expect(of(late, 'me'), [13]);
      expect(k.mine, 13);
      final s2 = room({13: p('me', hb: 200)});
      expect(k.settle(s2, 'me', now: t0), isEmpty);
      expect([of(s2, 'me'), k.sat], [[13], null]);
    });

    test('a boss moves me, whatever his clock says', () {
      for (final mv in [5, 1 << 50]) {
        final k = on(6);
        final s = room({8: p('me', hb: 101, mv: mv)});
        expect(k.settle(s, 'me', now: t0), isEmpty); // nothing to empty: it is my only mic
        expect([of(s, 'me'), k.mine], [[8], 8]);
        final back = room({6: p('me', hb: 102, mv: mv + 1)});
        expect(k.settle(back, 'me', now: t0), isEmpty);
        expect([of(back, 'me'), k.mine], [[6], 6]);
      }
    });

    test('a boss moves me while I am still sitting down', () {
      final k = on(3);
      tap(k, 6);
      expect(k.settle(room({6: p('me', hb: 200)}), 'me', now: t0), isEmpty);
      final s = room({8: p('me', hb: 201, mv: 7)}); // my own step has not been answered yet
      expect(k.settle(s, 'me', now: t0), isEmpty);
      expect([of(s, 'me'), k.mine], [[8], 8]);
    });

    test('a boss swaps two people', () {
      final k = on(1);
      final s = room({1: p('x', hb: 300, mv: 9), 2: p('me', hb: 300, mv: 9)});
      expect(k.settle(s, 'me', now: t0), isEmpty);
      expect([of(s, 'me'), of(s, 'x'), k.mine], [[2], [1], 2]);
    });

    test('an old mark is no new move', () {
      final k = on(8, mv: 7);
      tap(k, 4);
      final s = room({8: p('me', mv: 7)});
      k.settle(s, 'me', now: t0);
      expect([of(s, 'me'), k.mine], [[4], 4]);
    });

    test('a copy left behind is emptied, never my own mic; others show on the newest', () {
      final k = on(4);
      final s = room({2: {...p('me', hb: 50), 'micOff': true}, 4: p('me'), 5: p('x', hb: 10), 9: p('x', hb: 90)});
      expect(k.settle(s, 'me', now: t0), [2]);
      expect([of(s, 'me'), of(s, 'x')], [[4], [9]]);
      expect(s[2], {'micOff': true, 'micOffBy': 1});
    });

    test('the change did not work: back on the old mic', () {
      final k = on(3);
      tap(k, 13);
      k.moving = false;
      final s = room({3: p('me')});
      k.settle(s, 'me', now: t0.add(const Duration(seconds: 20)));
      expect([of(s, 'me'), k.mine], [[3], 3]);
    });
  });

  test('the reason is told', () {
    expect(seatWhy(FirebaseException(plugin: 'f', code: 'resource-exhausted')), contains('limit for today'));
  });
}
