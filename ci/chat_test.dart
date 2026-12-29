import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/chatrule.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 29, 12);
  Timestamp at(int min) => Timestamp.fromDate(t0.add(Duration(minutes: min)));
  // the lines a person sees, from the server's whole list (name -> minute)
  List<String> sees(String room, Map<String, int> all, {bool owner = false}) =>
      [for (final e in all.entries) if (ChatRule.shows(room, e.key, at(e.value), owner: owner)) e.key];

  test('come in, leave and come in again: nothing old', () {
    final all = {'a': 1, 'b': 5};
    ChatRule.enter('r1', t0.add(const Duration(minutes: 3)));
    expect(sees('r1', all), ['b']);
    ChatRule.enter('r1', t0.add(const Duration(minutes: 9)));
    all['c'] = 10;
    expect(sees('r1', all), ['c']);
  });

  test('minimize: the chat of my stay, also what was said meanwhile', () {
    ChatRule.enter('r2', t0);
    expect(sees('r2', {'a': 1, 'b': 5}), ['a', 'b']);
  });

  test('cleared (also while minimized) never comes back, new lines show', () {
    ChatRule.enter('r3', t0);
    expect(ChatRule.note('r3', at(4)), true);
    ChatRule.enter('r3', t0); // back from the bubble: same stay
    expect(ChatRule.note('r3', null), false); // the room list does not know of the clear
    expect(ChatRule.note('r3', at(2)), false); // or only of an older one
    expect(sees('r3', {'a': 1, 'b': 4, 'c': 5}), ['c']);
  });

  test('my own clear works at once and before the server time is there', () {
    ChatRule.enter('r4', t0);
    ChatRule.wipe('r4', ['a']);
    expect(ChatRule.shows('r4', 'a', null, owner: false), false);
    expect(ChatRule.shows('r4', 'new', null, owner: false), true);
    ChatRule.unwipe('r4', ['a']);
    expect(ChatRule.shows('r4', 'a', at(1), owner: false), true);
  });

  test('app owner', () {
    ChatRule.enter('r5', t0.add(const Duration(minutes: 3)));
    ChatRule.note('r5', at(4));
    expect(sees('r5', {'a': 1, 'c': 5}, owner: true), ChatRule.ownerKeepsCleared ? ['a', 'c'] : ['c']);
  });
}
