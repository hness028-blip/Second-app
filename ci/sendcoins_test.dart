// Send coins on somebody's card is the app owner's alone; a reseller has the Coin Seller page (owner 2 Jan).
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/ownerplus.dart' show ResellerPage, can, kRolePower, rolesCan;
import 'package:second/social.dart' show showUserCard;
import 'package:second/state.dart';
import 'package:second/usersettings.dart' show menuOf;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp); // the card reads the follow button from the server; nothing answers here
  for (final (uid, role, shown) in const [
    ('143', 'User', true),
    ('555123', 'User', false),
    ('555123', 'Reseller', false),
    ('555123', 'Super Reseller', false),
    ('555123', 'VIP Reseller', false),
    ('555123', 'CS', false),
    ('555123', 'Official', false),
    ('555123', 'Manager', false),
    ('555123', 'CEO', false),
  ]) {
    testWidgets('card opened by $uid $role: Send coins ${shown ? 'there' : 'not there'}', (t) async {
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(784, 2400);
      addTearDown(t.view.reset);
      Me.uid = uid;
      Me.role = role;
      Me.roles = [role];
      late BuildContext cx;
      await t.pumpWidget(MaterialApp(
          home: Scaffold(body: Builder(builder: (c) {
        cx = c;
        return const SizedBox.expand();
      }))));
      showUserCard(cx, {'sid': '777888', 'name': 'Sana'});
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future.delayed(const Duration(milliseconds: 30)));
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Gift', skipOffstage: false), findsOneWidget); // the card is really open
      expect(find.textContaining('Send coins', skipOffstage: false), shown ? findsOneWidget : findsNothing);
      expect(can('resell'), uid == '143' || role.contains('Reseller')); // Coin Seller in the Me menu
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    });
  }

  test('only reseller posts have Coin Seller, the other powers stay as they were', () {
    for (final r in kRolePower.keys.where((r) => r != 'OWNER')) {
      expect(menuOf([r]).contains('Coin Seller'), r.contains('Reseller'), reason: r);
    }
    expect(menuOf(['Manager', 'Reseller']).contains('Coin Seller'), true);
    String who(String f) => kRolePower.keys.where((r) => rolesCan([r], f)).join(',');
    expect(who('kick'), 'OWNER,CEO,Co-Owner,Super Admin,Super Manager,Manager,Admin,Supervisor,Moderator,Official,CS');
    expect(who('devices'), 'OWNER,CEO,Co-Owner,Super Admin');
    expect(rolesCan(['Host', 'CS'], 'mute'), true);
    expect(rolesCan(['User'], 'host'), false);
  });

  testWidgets('the Coin Seller page opens for a reseller and asks for the PIN', (t) async {
    Me.uid = '555123';
    Me.role = 'Reseller';
    Me.roles = ['Reseller'];
    await t.pumpWidget(const MaterialApp(home: ResellerPage()));
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Send gold'), findsNothing); // only after the PIN
    expect(t.takeException(), null);
  });
}
