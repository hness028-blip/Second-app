// The owner removes a family, its name or its picture (owner 1 Jan): it goes everywhere, and nothing else is lost.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:second/famcontrol.dart';
import 'package:second/homelook.dart' show topThree;
import 'package:second/lvkeep.dart';
import 'package:second/ownerplus.dart';
import 'package:second/state.dart';
import 'package:second/svga.dart' show familyBadge;
import 'package:second/vibe.dart';
import 'package:shared_preferences/shared_preferences.dart';

void cut(String name, String act, {String to = '', String pic = ''}) =>
    AppCfg.c = {'famCut': jsonDecode(jsonEncode(FamCut.next(FamCut.all, name, act, to: to, pic: pic, id: '100200')))}; // the way the server gives it back

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppCfg.c = {};
    await VStore.load();
    VStore.d = {};
    await Me.reset();
    LvKeep.use(await SharedPreferences.getInstance(), 'a');
    Me.authUid = 'a';
  });

  void wear(String name) {
    Me.family = name;
    Me.gold = 777;
    Me.sent = 5000000;
    Me.received = 4000000;
    VStore.d.addAll({'famExp': 4200, 'famNote': 'hi', 'famMembers': ['x'], 'famRenamed': 9, 'other': 1});
    LvKeep.family(name, 4200);
  }

  test('removed family: gone from the phone that wears it, coins and levels stay, the name is closed', () async {
    wear('Dirty  Name');
    final wl = levelOf(Me.wealth), cl = levelOf(Me.charm);
    cut('dirty name', 'gone');
    await FamCut.applyMine();
    expect((Me.family, VStore.d.keys.join(',')), ('', 'other'));
    expect((Me.gold, Me.sent, Me.received, levelOf(Me.wealth), levelOf(Me.charm)), (777, 5000000, 4000000, wl, cl));
    expect([for (final n in ['DIRTY NAME', ' dirty   name ', 'Clean', '']) FamCut.hidden(n)], [true, true, false, false]);
    cut('Dirty Name', 'free');
    expect(FamCut.hidden('dirty name'), false);
  });

  test('changed name: level, notice and members stay, a second change follows the first', () async {
    wear('Bad');
    cut('Bad', 'name', to: 'Family 100200');
    await FamCut.applyMine();
    expect((Me.family, myFamLevel(), VStore.d['famNote'], VStore.d.containsKey('famRenamed')), ('Family 100200', 5, 'hi', false));
    cut('Family 100200', 'name', to: 'Roses');
    expect((FamCut.shown('bad'), FamCut.shown('Roses')), ('Roses', 'Roses'));
    await FamCut.applyMine();
    expect((Me.family, myFamLevel()), ('Roses', 5));
    cut('Roses', 'gone');
    expect(FamCut.shown('bad'), '');
    // two names that point at each other never hang, and a name the owner gives is free again
    cut('Roses', 'name', to: 'Bad');
    expect((FamCut.shown('Bad'), FamCut.shown('Roses')), ('Bad', 'Bad'));
  });

  test('other families are left alone', () async {
    wear('Lions');
    cut('Tigers', 'gone');
    await FamCut.applyMine();
    expect((Me.family, VStore.d['famExp']), ('Lions', 4200));
  });

  test('removed picture: leaves the phone of the maker and the board, another picture is allowed', () async {
    String photo(int r) {
      final i = img.Image(width: 200, height: 200);
      img.fill(i, color: img.ColorRgb8(r, 40, 90));
      return base64Encode(img.encodeJpg(i));
    }

    wear('Lions');
    VStore.d['famPic'] = photo(200);
    final small = await famThumb();
    expect(small, isNotEmpty);
    cut('lions', 'pic', pic: small);
    expect(FamCut.hidden('Lions'), false);
    final row = {'name': 'Lions', 'pic': small, 'v': 5};
    expect(FamCut.rows([row]).single, {'name': 'Lions', 'pic': '', 'v': 5});
    await FamCut.applyMine();
    expect((VStore.d.containsKey('famPic'), await famThumb(), Me.family, myFamLevel()), (false, '', 'Lions', 5));
    VStore.d['famPic'] = photo(20);
    final other = await famThumb();
    expect(other, isNotEmpty);
    expect(FamCut.noPic('Lions', other), false);
    // the removed picture stays removed when the name is changed afterwards
    cut('Lions', 'name', to: 'Roses');
    expect(FamCut.noPic('Roses', small), true);
  });

  test('the board closes the gap', () {
    final u = {for (final (i, n) in ['A', 'Bad', 'C', 'D'].indexed) n: {'name': n, 'v': 100 - i}};
    cut('bad', 'gone');
    expect([for (final r in topThree({'u': u}, family: true)) r['name']], ['A', 'C', 'D']);
    expect([for (final r in topThree({'u': u})) r['name']], ['A', 'Bad', 'C']); // people on the other boards
  });

  test('the list of the owner: one family however it is written, maker and members', () {
    final l = Fam.list([
      {'name': 'Lions', 'v': 10, 'sid': '5', 'pic': ''},
      {'name': 'lions ', 'v': 5, 'sid': '', 'pic': 'p'},
    ], [
      ('5', {'fam': 'Lions', 'name': 'Ali'}),
      ('6', {'fam': 'Lions', 'name': 'Sara', 'famUp': '5'}),
      ('7', {'fam': 'Birds', 'name': 'Zed'}),
      ('8', {'fam': '', 'name': 'None'}),
    ]);
    expect([for (final f in l) (f.name, f.points, f.maker, f.pic, f.people.length)], [('Lions', 15, '5', 'p', 2), ('Birds', 0, '7', '', 1)]);
  });

  test('many removed pictures do not fill the settings, removed names are never forgotten', () {
    Map<String, dynamic> m = FamCut.next({}, 'Bad', 'gone', at: 1);
    for (var i = 0; i < 230; i++) {
      m = FamCut.next(m, 'F$i', 'pic', pic: 'x$i', at: 10 + i);
    }
    expect((m.length, m.containsKey('bad'), m.containsKey('f0'), m.containsKey('f229')), (201, true, false, true));
  });

  testWidgets('badge: nothing for a removed family, the new name for a changed one; only the owner gets the buttons', (t) async {
    cut('Bad', 'gone');
    cut('Ugly', 'name', to: 'Roses');
    await t.pumpWidget(MaterialApp(home: Column(children: [familyBadge('Bad'), familyBadge('ugly'), familyBadge('Lions')])));
    expect([find.text('Bad'), find.text('ugly')].every((f) => f.evaluate().isEmpty), true);
    expect(find.text('Roses'), findsOneWidget);
    expect(find.text('Lions'), findsOneWidget);
    Me.prettyId = '';
    expect(Me.isOwner, false);
    expect(await FamCut.doIt(Fam('Lions'), 'gone'), 'Only the app owner can do this');
  });
}
