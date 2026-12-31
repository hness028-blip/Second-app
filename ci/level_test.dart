import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:second/lvkeep.dart';
import 'package:second/state.dart';
import 'package:second/vibe.dart' show VStore, myFamLevel;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Me.reset();
    LvSeen.clear();
  });

  Map<String, dynamic> wallet(int sent, int recv, {int bought = 0, int gold = 0}) => {'sent': sent, 'received': recv, 'bought': bought, 'gold': gold};

  test('an older copy of the account does not pull my levels down, coins are not touched', () async {
    Me.authUid = 'a';
    Me.sent = 5000000;
    Me.received = 4000000;
    Me.bought = 700000;
    await Me.save();
    final wl = levelOf(Me.wealth), cl = levelOf(Me.charm), vip = Me.vipNow, sv = Me.svipNow;
    expect((vip, sv), (5, 1));
    await Me.restore(wallet(1000, 2000, gold: 77));
    expect((Me.sent, Me.received, Me.gold, Me.diamonds), (1000, 2000, 77, 2000));
    expect((levelOf(Me.wealth), levelOf(Me.charm), Me.vipNow, Me.svipNow), (wl, cl, vip, sv));
    expect(Me.spend(50, what: ''), true);
    expect((Me.wealth, Me.sent), (5000050, 1050)); // goes on from the top
  });

  test('logout and login with an old account copy: same level; another login: its own', () async {
    Me.authUid = 'a';
    Me.sent = 5000000;
    await Me.save();
    await Me.reset();
    expect(Me.wealth, 0);
    await Me.restore(wallet(300, 0));
    Me.authUid = 'b';
    await Me.save();
    expect(Me.wealth, 300);
    await Me.reset();
    await Me.restore(wallet(10, 0));
    Me.authUid = 'a';
    await Me.save();
    expect(Me.wealth, 5000000);
    // the app is opened again
    LvKeep.clear();
    await Me.load();
    expect(Me.wealth, 5000000);
    // a deleted account begins again
    await Me.reset();
    await LvKeep.forget('a');
    Me.authUid = 'a';
    await Me.save();
    expect(Me.wealth, 0);
  });

  test('the family level is there from the start and stays', () async {
    SharedPreferences.setMockInitialValues({'vibe': jsonEncode({'famExp': 4200})});
    Me.authUid = 'a';
    Me.family = 'Lions';
    await Me.save();
    await VStore.load();
    expect(myFamLevel(), 5);
    await Me.reset();
    expect(myFamLevel(), 1);
    Me.authUid = 'a';
    Me.family = 'Lions';
    await Me.save();
    expect(myFamLevel(), 5);
    LvKeep.family('Tigers', 0, fresh: true);
    Me.family = 'Tigers';
    expect(myFamLevel(), 1);
  });

  test('others: an old line never shows a lower level, a hidden one stays hidden', () {
    expect(LvSeen.of({'sid': '7', 'wl': 20}, 'wl'), 20);
    expect(LvSeen.of({'sid': '7', 'wl': 12}, 'wl'), 20);
    expect(LvSeen.of({'sid': '7', 'wl': 21}, 'wl'), 21);
    expect(LvSeen.of({'sid': '7', 'wl': -1}, 'wl'), -1);
    expect(LvSeen.of({'sid': '7'}, 'cl'), 1);
    expect(LvSeen.of({'wl': 3}, 'wl'), 3);
  });

  test('rooms: an older copy or the new week shows no lower total; a room made anew begins again', () {
    final t = Timestamp(100, 0);
    expect(LvSeen.room('r', {'giftsAll': 100, 'weekGifts': 900, 'createdAt': t})['giftsAll'], 100);
    expect(LvSeen.room('r', {'giftsAll': 150, 'weekGifts': 50, 'createdAt': t})['giftsAll'], 900);
    expect(LvSeen.room('r', {'giftsAll': 1000, 'createdAt': t})['giftsAll'], 1000);
    expect(LvSeen.room('r', {'giftsAll': 0, 'createdAt': Timestamp(200, 0)})['giftsAll'], 0);
  });
}
