// Messages > Official (owner 1 Jan): lines of the app go to their section, the words of people stay in their chat.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/notes.dart';
import 'package:second/official.dart' show complaintTo, seesComplaint;
import 'package:second/state.dart';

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

  test('once everything is read, no old line stays on show in Messages (owner 2 Jan)', () {
    Inbox box(int n) => Inbox([('a', {...chat('ALERTS', '⚠️ The app owner changed your name', 9), 'at': at(9), 'unread': {'143': n}})], {}, '143');
    expect((box(2).unread, box(2).fresh), (2, '⚠️ The app owner changed your name'));
    expect((box(0).unread, box(0).fresh), (0, ''));
    expect(box(2).secs[Sec.alerts]!.left, {'a': 0}, reason: 'opening Notices reads them');
  });

  test('a complaint goes to everybody with the tag Official', () {
    final cards = [
      ('5', {'name': 'A', 'roles': ['Official']}), ('6', {'name': 'B', 'roles': ['CEO', 'Official']}), ('7', {'name': 'C', 'roles': ['Manager']}),
      ('8', {'name': 'D', 'roles': ['Official']}), ('9', {'name': 'E', 'roles': ['Official']}), ('10', {'name': 'F'}), ('143', {'name': 'O', 'roles': ['Official']}),
    ];
    expect(complaintTo(cards, from: '8', about: '9'), {'143': '', '5': 'A', '6': 'B'});
    const c = {'about': '9', 'line': ['7']};
    expect(seesComplaint(c, '5', ['Official']), true);
    expect(seesComplaint(c, '6', ['CEO', 'Official']), true, reason: 'the tag opens all of them, also outside his line');
    expect(seesComplaint(c, '7', ['Manager']), true);
    expect(seesComplaint(c, '70', ['Manager']), false);
    expect(seesComplaint(c, '9', ['Official']), false, reason: 'about himself');
  });

  test('ALERTS are called Notices for a normal person', () {
    expect((Me.isOwner, Sec.alerts.head, Sec.coins.head), (false, 'Notices', 'Coin receipts'));
    Me.prettyId = '143';
    addTearDown(() => Me.prettyId = '');
    expect(Sec.alerts.head, 'Alerts');
  });
}
