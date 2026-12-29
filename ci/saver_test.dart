import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/dm.dart' show NotSentYet;
import 'package:second/roomhub.dart' show joinTops;
import 'package:second/saver.dart';
import 'package:second/search.dart' show cardOfAccount;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('combo of 10 taps: first at once, nothing lost, few writes', (t) async {
    final out = <(String, int)>[];
    final b = Burst<int>((k, v) => out.add((k, v)), (a, b) => a + b);
    b.add('x', 5);
    b.add('y', 1);
    await t.pump();
    expect(out, [('x', 5), ('y', 1)]);
    for (var i = 0; i < 9; i++) {
      b.add('x', 5);
      await t.pump(const Duration(milliseconds: 300));
    }
    await t.pump(const Duration(seconds: 4));
    expect(out.where((e) => e.$1 == 'x').fold<int>(0, (a, e) => a + e.$2), 50);
    expect(out.length, 3);
    await t.pump(const Duration(seconds: 4));
    b.add('x', 7); // later again: at once
    await t.pump();
    expect(out.last, ('x', 7));
    b.add('x', 2);
    Burst.flushAll(); // app goes away
    expect(out.last, ('x', 2));
    b.add('x', 3);
    b.close();
    expect(out.last, ('x', 3));
  });

  test('one board write holds all receivers and adds the same one up', () {
    final m = joinTops({'a': ('A', '1', 5, 'pic', '')}, {'a': ('A2', '1', 6, '', ''), 'b': ('B', '2', 1, '', '')});
    expect(m['a'], ('A2', '1', 11, 'pic', ''));
    expect(m['b']!.$3, 1);
  });

  test('a mark is not queued on top of a waiting one', () async {
    var n = 0;
    final c = Completer<void>();
    Future<void> w() {
      n++;
      return c.future;
    }

    Beat.send('k', w);
    Beat.send('k', w);
    expect(n, 1);
    c.completeError('no net');
    await Future.delayed(Duration.zero);
    Beat.send('k', () async => n++);
    expect(n, 2);
  });

  test('mic minutes: 5 at a time, rest on leaving, kept over a restart, each login its own', () async {
    SharedPreferences.setMockInitialValues({});
    final out = <(String, Map<String, int>)>[];
    MicWait make() => MicWait((u, d) => out.add((u, Map.of(d))));
    var m = make();
    for (var i = 0; i < 6; i++) {
      await m.add('u1', '20261228', 60);
    }
    expect(out.length, 1);
    expect(out.first.$2, {'20261228': 300});
    m = make(); // app was closed with one minute waiting
    await m.add('u1', '20261229', 60);
    await m.flush();
    expect(out.last.$2, {'20261228': 60, '20261229': 60});
    await m.flush();
    expect(out.length, 2);
    await m.add('u1', 'd', 60);
    await m.add('u2', 'd', 60);
    expect(out.last.$1, 'u1');
    await m.flush();
    expect(out.last.$1, 'u2');
  });

  test('card from the account', () {
    final c = cardOfAccount('166522', 'u', {'name': 'Ali', 'wallet': {'thumb': 'abc', 'prettyId': ''}});
    expect([c['sid'], c['name'], c['pic'], c['uid']], ['166522', 'Ali', 'abc', 'u']);
    expect(cardOfAccount('166522', 'u', {'name': 'Ali', 'wallet': {'prettyId': '777'}})['sid'], '777');
    expect(cardOfAccount('166522', 'u', {})['sid'], '166522');
  });

  testWidgets('a message that does not leave says so', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: NotSentYet())));
    expect(find.text('Sending...'), findsOneWidget);
    await t.pump(const Duration(seconds: 11));
    expect(find.textContaining('Not sent yet'), findsOneWidget);
  });
}
