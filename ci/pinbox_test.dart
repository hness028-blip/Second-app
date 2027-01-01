// Owner 1 Jan 2027: after setting a reseller's PIN the page must say clearly if it was saved or not.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/pinbox.dart';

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

  testWidgets('saved only after the answer, a reason when not, the PIN never stays on the screen', (t) async {
    final rid = TextEditingController();
    var calls = 0;
    late Completer<Map> wait;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      ResellerPinBox(
          rid: rid,
          hasPin: (id) => id == '555555' ? false : null,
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

    rid.text = '666666'; // the message belongs to the other ID
    await t.pump();
    expect(find.textContaining('PIN saved'), findsNothing);
  });
}
