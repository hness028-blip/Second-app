// Owner 1 Jan 2027: after setting a reseller's PIN the page must say clearly if it was saved or not.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/pinbox.dart';
import 'package:second/state.dart' show Me;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('what counts as saved', () {
    expect(pinProblem('4321'), '');
    for (final x in ['', '123', 'abcd', '1234567890123']) {
      expect(pinProblem(x), isNotEmpty, reason: x);
    }
    expect(pinAnswer({'ok': true, 'reseller': {'pin': '4321'}}, '4321'), '');
    expect(pinAnswer({'ok': true, 'reseller': {'pin': '9999'}}, '4321'), isNotEmpty);
    expect(pinAnswer({'ok': true}, '4321'), isNotEmpty);
    expect(pinAnswer({'ok': false, 'error': 'Wrong owner password'}, '4321'), 'Wrong owner password');
    expect(pinAnswer({'error': 'HTTP 500'}, '4321'), 'HTTP 500');
  });

  testWidgets('saved only after the answer, a reason when not, the PIN only behind the eye', (t) async {
    SharedPreferences.setMockInitialValues({});
    Me.authUid = 'owner';
    final rid = TextEditingController();
    var calls = 0;
    late Completer<Map> wait;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      ResellerPinBox(
          rid: rid,
          hasPin: (id) => id == '555555' ? false : null,
          fetch: (id) async => {'error': 'HTTP 404'}, // an older server: the PIN saved from this phone
          save: (id, pin) {
            calls++;
            return (wait = Completer<Map>()).future;
          }),
    ]))));
    Future<void> press() async {
      await t.tap(find.byWidgetPredicate((w) => w is FilledButton));
      await t.pump();
    }

    await press();
    expect(find.textContaining('type the reseller ID first'), findsWidgets);
    rid.text = '555555';
    await t.pump();
    expect(find.text('ID 555555: no PIN yet'), findsOneWidget);
    await press();
    expect(find.textContaining('PIN must be'), findsOneWidget);
    expect(calls, 0);

    await t.enterText(find.byType(TextField), '4321');
    await press();
    expect(find.text('Saving...'), findsOneWidget);
    expect(find.textContaining('PIN saved'), findsNothing);
    await press(); // a second tap sends nothing
    expect(calls, 1);
    wait.complete({'ok': false, 'error': 'Wrong owner password'});
    await t.pump();
    await t.pump();
    expect(find.textContaining('PIN not saved for reseller 555555: Wrong owner password'), findsOneWidget);
    expect(find.text('ID 555555: no PIN yet'), findsOneWidget);

    await press();
    wait.completeError('offline');
    await t.pump();
    await t.pump();
    expect(find.textContaining('no answer from the server'), findsOneWidget);

    await press();
    wait.complete({'ok': true, 'reseller': {'pin': '4321'}});
    await t.pump();
    await t.pump();
    expect(find.textContaining('PIN saved for reseller 555555'), findsOneWidget);
    expect(find.text('ID 555555: PIN is set'), findsOneWidget);
    expect(find.text('Change PIN'), findsOneWidget);
    expect(find.textContaining('4321'), findsNothing);
    await t.tap(find.byTooltip('Show PIN'));
    await t.pumpAndSettle();
    expect(find.text('PIN  4321'), findsOneWidget);
    Me.authUid = 'somebody else'; // another login on this phone sees nothing
    expect(await PinKeep.of('555555'), '');
    Me.authUid = 'owner';
    expect(await PinKeep.of('555555'), '4321');

    rid.text = '666666'; // the message belongs to the other ID
    await t.pump();
    expect(find.textContaining('PIN saved'), findsNothing);
    expect(find.textContaining('4321'), findsNothing);
    expect(find.byTooltip('Show PIN'), findsNothing);
    rid.text = '555555'; // back again: still there, closed
    await t.pump();
    await t.pump();
    expect(find.byTooltip('Show PIN'), findsOneWidget);
    expect(find.textContaining('4321'), findsNothing);
  });
}
