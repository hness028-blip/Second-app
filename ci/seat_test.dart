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

  test('the reason is told', () {
    expect(seatWhy(FirebaseException(plugin: 'f', code: 'resource-exhausted')), contains('limit for today'));
  });
}
