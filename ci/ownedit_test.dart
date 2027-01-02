// The owner changes another user's settings (owner 2 Jan): only what his server stands behind is taken, once, and
// "Saved" is said only when the server has it.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/ownedit.dart';
import 'package:second/me.dart' show kCars;
import 'package:second/ownerplus.dart';
import 'package:second/state.dart';
import 'package:second/usersettings.dart';
import 'package:shared_preferences/shared_preferences.dart';

const u = 'userABCDEFGHIJ';
(Map<String, dynamic>, String) change(int at, Map<String, Object?> f, {String uid = u, String was = ''}) {
  final j = jsonEncode({'uid': uid, 'at': at, 'f': {for (final e in f.entries) e.key: [at, e.value]}});
  return ({'j': j, 'was': was}, OwnEdit.mark(at, j));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppCfg.c = {};
    await Me.reset();
  });

  test('only the change with the mark of the server is real', () {
    final (doc, m) = change(1700000000000, {'name': 'Clean'});
    expect((OwnEdit.real(doc, m, u)!['f'] as Map)['name'], [1700000000000, 'Clean']);
    expect(OwnEdit.real(doc, null, u), null); // no mark in the settings
    expect(OwnEdit.real({...doc, 'j': '${doc['j']}'.replaceAll('Clean', 'Dirty')}, m, u), null); // altered by somebody
    expect(OwnEdit.real(doc, m, 'somebodyelse'), null);
    expect(OwnEdit.real(change(1700000000009, {'name': 'X'}).$1, m, u), null); // a made-up one
    // the next change lies there, but the server did not take it: the one before still counts
    expect((OwnEdit.real(change(1700000000009, {'name': 'X'}, was: doc['j'] as String).$1, m, u)!['f'] as Map)['name'][1], 'Clean');
  });

  test('taken once, a thing is worn together with the bag, later own changes stay', () {
    Me.name = 'Dirty';
    Me.thumb = 'old';
    final (doc, m) = change(1700000000000, {
      'wear.car': kCarKey, 'bag.$kCarKey': nowSec() + 9 * kDay, 'name': 'Clean', 'pic': '', 'bio': 'hi', 'opt.showLevels': false});
    OwnEdit.take(OwnEdit.real(doc, m, u)!);
    expect((Me.name, Me.thumb, Me.bio, Me.opts['showLevels'], Me.car, Me.owned(kCarKey)), ('Clean', '', 'hi', false, kCarKey, true));
    Me.bio = 'mine';
    OwnEdit.take(OwnEdit.real(doc, m, u)!);
    expect((Me.bio, Me.ownSeen), ('mine', 1700000000000));
    OwnEdit.take(OwnEdit.real(change(1700000000005, {'bag.$kCarKey': 0}).$1, change(1700000000005, {'bag.$kCarKey': 0}).$2, u)!);
    expect(Me.owned(kCarKey), false);
  });

  test('the settings stay small, and everybody in them keeps the newest mark', () {
    var all = <String, dynamic>{};
    for (var i = 0; i < 230; i++) {
      all = OwnEdit.marks(all, 'u$i', OwnEdit.mark(1700000000000 + i, 'x'));
    }
    expect((all.length, all.containsKey('u229'), all.containsKey('u0')), (OwnEdit.keep, true, false));
    expect(OwnEdit.atOf(all['u229']), 1700000000229);
  });

  test('nobody but the owner can save', () async {
    final t = Their(uid: u, sid: '200300')..acc = {'name': 'A', 'wallet': {}};
    t.fill();
    expect(await OwnEdit.save(t, {'name': 'B'}, 'x'), 'Only the app owner can do this');
    expect(await OwnEdit.rename(t, 'Bb'), 'Only the app owner can do this');
    expect(t.name, 'A');
  });

  test('the owner sees what waits for their phone, and the public card of it', () {
    final (doc, m) = change(1700000000000, {'name': 'Clean', 'pic': '', 'opt.hideSvip': true});
    final t = Their(uid: u, sid: '200300', pub: {'name': 'Dirty', 'pic': 'p'})
      ..acc = {'name': 'Dirty', 'wallet': {'thumb': 'p', 'ownSeen': 0}}
      ..doc = doc
      ..mark = m;
    t.fill();
    expect((t.name, t.pic, t.opts['hideSvip'], t.wait.length), ('Clean', '', true, 3));
    expect(t.pubOf(t.wait), {'name': 'Clean', 'pic': '', 'sv': 0});
    t.acc['wallet'] = {'thumb': 'p2', 'ownSeen': 1700000000000};
    t.fill();
    expect((t.name, t.pic, t.wait.isEmpty), ('Dirty', 'p2', true));
  });

  test('gifts got and sent come out of the receipts', () {
    Map<String, dynamic> g(String by, List<String> to, String text) => {'kind': 'Gift', 'sid': by, 'who': [by, ...to], 'text': text};
    final l = [
      g('1', ['2', '3'], 'Gift Rose x5, 10 each\nTo: A (ID 2), B (ID 3)\nRoom: r'),
      g('2', ['1'], 'Gift Red Car x2, 999 each\nTo: C (ID 1)\nRoom: r'),
      {'kind': 'Gift bought', 'sid': '1', 'who': ['1'], 'text': 'Gift Rose x5, 10 each'},
    ];
    expect(giftSum(l, '1', got: false), {'Rose': (10, 10)});
    expect(giftSum(l, '1', got: true), {'Red Car': (2, 999)});
    expect(giftSum(l, '2', got: true), {'Rose': (5, 10)});
  });

  testWidgets('Save button: Saved only when the server has it, else the reason', (w) async {
    var had = 'a', now = 'a', answer = 'no internet';
    late StateSetter set;
    await w.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(builder: (c, s) {
          set = s;
          return SaveBox(
            title: 'Name',
            changed: now != had,
            save: () async {
              await Future.delayed(const Duration(seconds: 1));
              if (answer.isEmpty) s(() => had = now);
              return answer;
            },
            child: const SizedBox(),
          );
        }),
      ),
    ));
    await w.tap(find.text('Save')); // nothing changed: nothing happens
    await w.pump();
    expect(find.text('Saving...'), findsNothing);
    set(() => now = 'b');
    await w.pump();
    await w.tap(find.text('Save'));
    await w.pump();
    expect((find.text('Saving...').evaluate().length, find.text('Saved').evaluate().length), (1, 0));
    await w.pump(const Duration(seconds: 2));
    expect((find.text('Saved').evaluate().length, find.textContaining('no internet').evaluate().length), (0, 1));
    answer = '';
    await w.tap(find.text('Save'));
    await w.pump();
    await w.pump(const Duration(seconds: 2));
    expect((find.text('Saved').evaluate().length, find.textContaining('Not saved').evaluate().length), (1, 0));
    set(() => now = 'c');
    await w.pump();
    expect((find.text('Saved').evaluate().length, find.text('Save').evaluate().length), (0, 1));
  });
}

final kCarKey = kCars.first.key;
