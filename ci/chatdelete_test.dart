// Delete a chat in Messages (owner 2 Jan): gone from the own list only, and back with the new lines only.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/notes.dart';

Timestamp at(int ms) => Timestamp.fromMillisecondsSinceEpoch(ms);
Map<String, dynamic> card(int ms, {String last = 'salam', String from = '6', int unread = 0, int gone = 0}) => {
      'ids': ['5', '6'], 'names': {'5': 'A', '6': 'B'}, 'last': last, 'lastFrom': from, 'at': at(ms), //
      'unread': {'5': unread, '6': 2}, if (gone > 0) 'gone': {'5': at(gone)},
    };
List<String> list(Map<String, dynamic> c, String me, [Map<String, Scan> scans = const {}]) =>
    [for (final p in Inbox([('5_6', c)], scans, me).people) '${p.last} ${p.unread}'];

void main() {
  test('gone on my side only, a new message brings it back', () {
    final g = goneCard(card(5000, unread: 3), '5', upTo: 5000, seen: 3);
    expect((g.gone, g.unread), (5001, 0));
    expect(list(card(5000, gone: g.gone), '5'), isEmpty);
    expect(list(card(5000, gone: g.gone), '6'), ['salam 2'], reason: 'the other person keeps it');
    expect(list(card(5001, last: 'new', unread: 1, gone: g.gone), '5'), ['new 1']);
  });

  test('a message that arrives while I delete is not lost', () {
    final g = goneCard(card(7000, last: 'wait', unread: 4), '5', upTo: 5000, seen: 3);
    expect((g.gone, g.unread), (5001, 1));
    expect(list(card(7000, last: 'wait', unread: 1, gone: g.gone), '5'), ['wait 1']);
  });

  test('my own last line goes too, also when the phone clock is behind', () {
    expect(goneCard(card(7000, from: '5'), '5', upTo: 6500).gone, 7001);
    expect(goneCard(card(7000), '5').gone, 7001, reason: 'an empty chat: all there is');
  });

  test('receipts an older app wrote into a deleted chat stay in Official', () {
    const coins = '🪙 10M coins were added to your account.\nBy: x';
    final scan = Scan.read([
      ('m2', {'from': '6', 'type': 'text', 'text': coins, 'at': at(9000)}),
      ('m1', {'from': '6', 'type': 'text', 'text': 'salam', 'tier': 0, 'at': at(5000)}),
    ], me: '5', other: '6', at: 9000, unread: 1);
    final box = Inbox([('5_6', card(9000, last: coins, unread: 1, gone: 5001))], {'5_6': scan}, '5');
    expect(box.people, isEmpty);
    expect((box.secs[Sec.coins]!.unread, box.secs[Sec.coins]!.last), (1, coins.split('\n').first));
  });
}
