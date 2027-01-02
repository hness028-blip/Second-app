// Special powers the owner lends (owner 2 Jan): each one ticked by itself, no tag brings them, a smaller power can do nothing
// to the same or a bigger one, and everybody finds only the own things on Settings > Powers.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/banpower.dart';
import 'package:second/ownertools.dart' show kStopItems;
import 'package:second/owner.dart' show kStaffRoles;
import 'package:second/ownerplus.dart';
import 'package:second/powerspanel.dart';
import 'package:second/powers.dart' show mayGive;
import 'package:second/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _H implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Res extends Stream<List<int>> implements HttpClientResponse {
  final String txt;
  _Res(this.txt);
  @override
  int get statusCode => 200;
  @override
  HttpHeaders get headers => _H();
  @override
  StreamSubscription<List<int>> listen(void Function(List<int>)? d, {Function? onError, void Function()? onDone, bool? cancelOnError}) =>
      Stream.value(utf8.encode(txt)).listen(d, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Req implements HttpClientRequest {
  final String path;
  String body = '';
  _Req(this.path);
  @override
  HttpHeaders get headers => _H();
  @override
  void write(Object? o) => body += '$o';
  @override
  Future<HttpClientResponse> close() async => _Res(jsonEncode(_answer(path, jsonDecode(body) as Map)));
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _Client implements HttpClient {
  @override
  Future<HttpClientRequest> postUrl(Uri u) async => _Req(u.path);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

class _O extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? c) => _Client();
}

final cfg = <String, dynamic>{};
final sent = <Map>[];
Map _answer(String path, Map b) {
  if (path == '/ban/setconfig') {
    sent.add(b);
    cfg.addAll(Map<String, dynamic>.from(b['config'] as Map));
  }
  return {'ok': true, 'config': cfg};
}

String may(List<String> my, List<String> theirs, {bool owner = false, String sid = '200', bool lent = false}) =>
    BanPower.may(owner: owner, my: my, me: '100', sid: sid, theirs: theirs, theyHaveIt: lent);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppCfg.c = {};
    await Me.reset();
    Me.authUid = 'u1';
    Me.prettyId = '100';
  });

  test('only what is ticked, only for that account; no tag brings a special power', () {
    for (final r in kStaffRoles) {
      Me.roles = [r];
      expect((BanPower.mine, BanPower.approves, BanPower.mySet.length), (false, false, 0), reason: r);
    }
    AppCfg.c = {'lent': {'u1': {'s': '100', 'p': ['stop:voice']}, 'u2': {'s': '300', 'p': ['ban', 'leave']}}};
    expect((BanPower.has('stop:voice'), BanPower.has('ban'), BanPower.approves, BanPower.mine), (true, false, false, true));
    expect([for (final it in kStopItems) if (BanPower.has(BanPower.need('${it[0]}'))) it[0]], ['voice']);
    Me.authUid = 'u2';
    expect((BanPower.has('stop:voice'), BanPower.has('ban'), BanPower.approves), (false, true, true));
    Me.authUid = '';
    expect(BanPower.mySet, isEmpty);
    AppCfg.c = {'lent': 'x'};
    expect(BanPower.now, isEmpty);
  });

  test('each thing has its own tick; who got the one tick for all of them in build 782 keeps them all', () {
    expect({for (final it in kStopItems) it[0]}, kStopNames.keys.toSet());
    for (final it in kStopItems) {
      expect(kLent.where((k) => k.$1 == BanPower.need('${it[0]}')).length, 1, reason: '${it[0]}');
    }
    AppCfg.c = {'lent': {'u1': {'s': '100', 'p': ['stop']}}};
    expect([for (final it in kStopItems) if (BanPower.has(BanPower.need('${it[0]}'))) it[0]], [for (final it in kStopItems) if (it[0] != 'ban') it[0]]);
  });

  test('approving posts is for whom it was ticked', () {
    AppCfg.c = {'lent': {'u1': {'s': '100', 'p': ['ok:BD']}}};
    expect((BanPower.approves, BanPower.has('ok:BD'), BanPower.has('ok:Host'), BanPower.mine), (true, true, false, false));
  });

  test('a smaller power can do nothing to the same or a bigger one, and is told so', () {
    for (final a in kStaffRoles) {
      for (final b in kStaffRoles) {
        final no = may([a], [b]);
        if (b == 'Host') {
          expect(no, '', reason: '$a on a host');
        } else {
          expect(no.isEmpty, kRolePower[a]! > kRolePower[b]!, reason: '$a on $b');
          if (no.isNotEmpty) expect(no, allOf(contains(b), contains(kSmallPower)));
        }
      }
      expect(may([a], []), '');
      expect(may([a], [], sid: '143'), contains('app owner'));
      expect(may([a], [], sid: '100'), contains('your own'));
      expect(may([a], [], lent: true), isNotEmpty);
    }
    expect(may([], ['CEO'], owner: true, lent: true), '');
    expect(mayGive(['Manager'], 'Host', ['Admin']), contains(kSmallPower));
  });

  test('what the owner closed stays closed for everybody else, also stops from before this version', () {
    const on = -1;
    String ch(Map<String, dynamic> r, {bool owner = false, List<String> my = const ['CS']}) => BanPower.mayChange(r, 'ban', owner: owner, me: '100', my: my, at: 1000);
    expect(ch({}), '');
    expect(ch({'ban': 500}), '', reason: 'over already');
    expect(ch({'ban': on}), contains('owner'));
    expect(ch({'ban': on, 'by': {'ban': '143'}, 'lv': {'ban': 100}}, my: ['CEO']), contains('owner'));
    expect(ch({'ban': on}, owner: true), '');
    expect(ch({'ban': on, 'by': {'ban': '300'}, 'lv': {'ban': 90}}), contains(kSmallPower));
    expect(ch({'ban': on, 'by': {'ban': '300'}, 'lv': {'ban': 50}}), '');
    expect(ch({'ban': on, 'by': {'ban': '100'}, 'lv': {'ban': 90}}), '', reason: 'my own');
  });

  test('a ban carries who, how big and why; opening takes all of it away', () {
    expect(BanPower.entry('ban', -1, me: '100', lv: 50, why: 'Spam', name: 'A'), {
      'ban': -1, 'by': {'ban': '100'}, 'lv': {'ban': 50}, 'why': {'ban': 'Spam'}, 'name': 'A',
    });
    final off = BanPower.entry('ban', 0, me: '100', lv: 50);
    for (final v in [off['ban'], (off['by'] as Map)['ban'], (off['lv'] as Map)['ban'], (off['why'] as Map)['ban']]) {
      expect(v, isA<FieldValue>());
    }
  });

  test('the Powers page shows only what the tags allow', () {
    expect(powersOf(['CS']), {Pw.complaints, Pw.centers});
    expect(powersOf(['Official']), {Pw.complaints, Pw.centers});
    expect(powersOf(['Official'], ban: true), {Pw.ban, Pw.complaints, Pw.centers});
    expect(powersOf(['Reseller']), {Pw.centers, Pw.seller, Pw.salaries, Pw.team});
    expect(powersOf(['Host']), {Pw.centers, Pw.host});
    expect(powersOf(['Manager']), {Pw.complaints, Pw.centers, Pw.team});
    expect(powersOf([], approve: true), {Pw.approve});
  });

  testWidgets('the owner ticks, Save sends exactly the ticked ones, the others keep theirs', (w) async {
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    HttpOverrides.global = _O();
    cfg.addAll({'lent': {'u2': {'s': '300', 'p': ['ban']}}});
    AppCfg.c = {...cfg};
    await w.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: LentPowers(sid: '200', uid: 'u9', name: 'Sara', pass: () async => 'pw')))));
    for (final r in kStaffRoles) {
      expect(find.text('Approve $r'), findsOneWidget, reason: 'every post has its tick, always');
    }
    await w.tap(find.text('Ban / unban IDs'));
    await w.pump();
    await w.tap(find.text('Mic'));
    await w.pump();
    expect(sent, isEmpty);
    expect(find.text('Not saved yet'), findsOneWidget);
    await w.ensureVisible(find.text('Save'));
    await w.pump();
    await w.tap(find.text('Save'));
    for (var i = 0; i < 8; i++) {
      await w.runAsync(() => Future.delayed(const Duration(milliseconds: 5)));
      await w.pump(const Duration(milliseconds: 50));
    }
    expect(sent.single['pass'], 'pw');
    expect(cfg['lent'], {'u2': {'s': '300', 'p': ['ban']}, 'u9': {'s': '200', 'p': ['ban', 'stop:voice']}});
    expect(find.text('Saved'), findsOneWidget);
    // all of them together also carry the old word, for a phone still on build 782
    final all = {for (final k in kLent) if (k.$1.startsWith('stop:')) k.$1};
    await w.runAsync(() => BanPower.give('pw', 'u9', '200', 'Sara', all));
    expect((cfg['lent'] as Map)['u9']['p'], [...all, 'stop']);
    await w.runAsync(() => BanPower.give('pw', 'u9', '200', 'Sara', all.skip(1).toSet()));
    expect((cfg['lent'] as Map)['u9']['p'], isNot(contains('stop')));
  });
}
