// Owner 1 Jan 2027: one card per reseller with position and PIN behind the eye; a tap on the ID opens only its own details.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/resellers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('list, eye, details, change the PIN, gold to other IDs is still there', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(900, 3600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final asked = <String>[];
    var pin = '7788', stock = 9995000;
    Future<Map<String, dynamic>> ask(String path, Map<String, dynamic> b) async {
      asked.add(path);
      expect(b['pass'], 'pw');
      switch (path) {
        case '/ban/rall':
          return {
            'ok': true,
            'resellers': [
              {'rid': '396418', 'stock': stock, 'sent': 5000, 'given': 10000000, 'super': true, 'hasPin': true, 'parent': ''},
              {'rid': '985392', 'stock': 0, 'sent': 0, 'given': 0, 'hasPin': false, 'parent': ''},
              {'rid': '463800', 'stock': 7, 'sent': 0, 'given': 0, 'hasPin': true, 'parent': '396418'},
            ],
            'log': [
              {'rid': '396418', 'to': '848887', 'n': 5000, 'at': 1, 'note': 'from card'},
              {'rid': '463800', 'to': '111111', 'n': 3, 'at': 1},
            ],
            'goldlog': [
              {'id': '934944', 'n': 100000, 'at': 1},
              {'id': '396418', 'n': 250, 'at': 1},
            ],
            'olog': [
              {'rid': '396418', 'add': 10000000, 'at': 1},
            ],
          };
        case '/ban/staff':
          return {
            'ok': true,
            'staff': {'396418': 'Super Reseller, Manager'}
          };
        case '/ban/rpin':
          return {'ok': true, 'pin': pin};
        case '/ban/rstock':
          if (b['pin'] != null) pin = b['pin'];
          stock += (b['add'] as int?) ?? 0;
          return {
            'ok': true,
            'reseller': {'stock': stock, 'sent': 5000, 'given': 10000000, 'super': true, 'frozen': false, 'pin': pin}
          };
      }
      return {'ok': false, 'error': path};
    }

    await t.pumpWidget(MaterialApp(home: Scaffold(body: ResellerTab(pass: 'pw', ask: ask))));
    await t.pumpAndSettle();
    expect(find.text('★ Super Reseller'), findsOneWidget);
    expect(find.text('Reseller'), findsOneWidget);
    expect(find.text('Reseller under 396418'), findsOneWidget);
    expect(find.text('Also: Manager'), findsOneWidget);
    expect(find.text('No PIN yet'), findsOneWidget);
    expect(find.textContaining('934944'), findsNothing); // no mixed lists on this page
    expect(asked, isNot(contains('/ban/rpin'))); // the PIN does not come before the eye is pressed
    await t.tap(find.byTooltip('Show PIN').first);
    await t.pumpAndSettle();
    expect(find.text('PIN  7788'), findsOneWidget);
    await t.tap(find.byTooltip('Hide PIN'));
    await t.pumpAndSettle();
    expect(find.textContaining('7788'), findsNothing);

    await t.tap(find.text('ID 396418'));
    await t.pumpAndSettle();
    expect(find.text('9,995,000'), findsOneWidget);
    expect(find.textContaining('848887'), findsOneWidget);
    expect(find.textContaining('111111'), findsNothing); // another reseller's send
    expect(find.text('10,000,000 gold stock from you'), findsOneWidget);
    expect(find.text('250 gold'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '4321');
    await t.tap(find.text('Change PIN'));
    await t.pumpAndSettle();
    expect(find.textContaining('PIN saved for reseller 396418'), findsOneWidget);
    await t.tap(find.byTooltip('Show PIN'));
    await t.pumpAndSettle();
    expect(find.text('PIN  4321'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '5000');
    await t.tap(find.text('Give stock'));
    await t.pumpAndSettle();
    expect(find.text('10,000,000'), findsNWidgets(2)); // stock left and given

    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.textContaining('All records'));
    await t.pumpAndSettle();
    expect(find.text('To 934944 : 100,000 gold'), findsOneWidget);
  });
}
