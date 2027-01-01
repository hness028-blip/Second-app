// Messages > Official (owner 1 Jan): lines of the app go to their section, the words of people stay in their chat.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/notes.dart';

Timestamp at(int m) => Timestamp.fromMillisecondsSinceEpoch(m * 60000);
Map<String, dynamic> line(String from, String text, int m, {bool typed = false}) => {'from': from, 'type': 'text', 'text': text, if (typed) 'tier': 0, 'at': at(m)};
Map<String, dynamic> chat(String other, String last, int m, {int unread = 0}) =>
    {'ids': ['143', other], 'names': {other: 'N$other'}, 'last': last, 'at': at(m), 'unread': {'143': unread}};

void main() {
  const coins = '🪙 10M coins were added to your account.\nBy: Owner (ID 143)', yes = '✅ Your request is approved: you are Host now.';

  test('every text of the app finds its section', () {
    const all = {
      Sec.coins: [coins, '➖ 5K coins were taken back from your reseller stock.'],
      Sec.salary: [
        '💵 I sent you my salary: \$20\nID 1', 'I took back my salary of week 2026-12-21 (\$20). Do not pay it.', '✅ I paid your salary: \$20, week 2026-12-21',
        '✅ Settled: 5000 coins are in your selling stock for 2 salaries you paid (\$4).', '✅ Settled: \$4 for 2 salaries you paid.',
        '✅ \$3 of your salary was given back (week).', '⚠️ \$3 was taken off your salary.\nx', '✅ Your part as BD was paid: \$9 by USDT', '✅ SALARY PAID: \$20 (5,600) by Bank\nTo: a (ID 5)',
      ],
      Sec.posts: [
        yes, 'affi (ID 396418) wants to be Host\nUnder: x (ID 5, BD)', 'a (ID 5) wants to leave the team of ID 6', '✅ You left the team of ID 6. You can', 'Your request to leave the team of ID 6 was not approved.',
        'Your request to be Super Manager was not approved.',
      ],
      Sec.complaints: ['✅ Your complaint (Room) is solved. If not', '🚩 REPORT from a (ID 5)\nAgainst', 'a (ID 5) reported a private message of b (ID 6)', '📩 COMPLAINT: Room\nFrom'],
    };
    all.forEach((s, l) {
      for (final t in l) {
        expect(secOfText(t), s, reason: t);
      }
    });
    for (final t in ['ki a', 'han g', 'your salary was paid?', 'coins were added to your account', '']) {
      expect(secOfText(t), null, reason: t);
    }
    expect(secOf(line('5', coins, 1, typed: true)), null, reason: 'a person typed it himself');
    expect(secOf({'type': 'image', 'text': coins}), null);
  });

  test('people keep their own words; a chat with nothing else goes away, no unread is lost', () {
    final chats = {
      'a': chat('1', yes, 9, unread: 3), // ki a + 2 lines of the app
      'b': chat('2', coins, 8, unread: 1), // only the app
      'c': chat('3', 'han g', 7, unread: 4),
      'd': chat('ALERTS', 'affi (ID 396418) wants to be Host', 6, unread: 2),
      'e': chat('COINS', '📥 ARRIVED: 5K coins', 5, unread: 7),
    };
    final list = [for (final e in chats.entries) (e.key, e.value)];
    final raw = Inbox(list, {}, '143');
    expect(raw.need, ['a', 'b', 'd']);
    expect([for (final p in raw.people) p.id], ['1', '2', '3'], reason: 'nothing is hidden before it was looked into');
    expect(raw.unread + raw.people.fold<int>(0, (a, p) => a + p.unread), 17);

    final scans = {
      'a': Scan.read([('m3', line('1', yes, 9)), ('m2', line('1', 'ki a', 4, typed: true)), ('m1', line('1', coins, 2)), ('m0', line('143', 'hi', 1, typed: true))],
          me: '143', other: '1', at: 9 * 60000, unread: 3),
      'b': Scan.read([('m1', line('2', coins, 8))], me: '143', other: '2', at: 8 * 60000, unread: 1),
      'd': Scan.read([('m2', line('ALERTS', 'affi (ID 396418) wants to be Host', 6)), ('m1', line('ALERTS', 'x (ID 7) wrote the word "official"\nroom', 3))],
          me: '143', other: 'ALERTS', at: 6 * 60000, unread: 2),
    }.map((k, v) => MapEntry(k, Scan.from(v.toJson()))); // as it comes back from the phone
    final box = Inbox(list, scans, '143');
    expect(box.need, isEmpty);
    expect([for (final p in box.people) (p.id, p.last, p.unread)], [('3', 'han g', 4), ('1', 'ki a', 1)]);
    expect({for (final s in Sec.values) s: box.secs[s]!.unread}, {Sec.complaints: 0, Sec.coins: 1 + 1 + 7, Sec.salary: 0, Sec.posts: 1 + 1, Sec.family: 0, Sec.cp: 0, Sec.alerts: 1});
    expect(box.secs[Sec.alerts]!.last, 'x (ID 7) wrote the word "official"');
    expect(box.secs[Sec.posts]!.left, {'a': 2, 'd': 1}, reason: 'reading one section leaves the others unread');
  });

  test('not read to its end: the chat stays', () {
    final s = Scan.read([('m', line('2', coins, 8))], me: '143', other: '2', at: 8 * 60000, full: true);
    expect(Inbox([('b', chat('2', coins, 8))], {'b': s}, '143').people.length, 1);
  });

  test('who a receipt is about', () {
    final n = Note.line('x', Sec.coins, line('COINS', '✅ GIVEN: 5K coins\nTo: affi (ID 396418)\nBy: Owner (ID 143)', 1));
    expect((n.who, n.name), ('396418', 'affi'));
    expect(Note.line('x', Sec.complaints, line('ALERTS', '🚩 REPORT from Aftab (ID 166522)\nAgainst: b (ID 6)', 1)).name, 'Aftab');
  });
}
