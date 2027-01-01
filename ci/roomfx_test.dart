// The sound and animation switches of a room (owner 1 Jan 2027, lib/roomfx.dart).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/roomfx.dart';
import 'package:second/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Me.opts.removeWhere((k, _) => k.startsWith('fx_'));
    RoomFx.setRoom(null);
  });

  test('everything is on at the start', () {
    for (final s in [...kFxSound, ...kFxFloat, ...kFxAnim]) {
      expect(RoomFx.on(s.id), true, reason: s.id);
    }
    expect(RoomFx.gift(1, byMe: true) && RoomFx.gift(1, byMe: false), true);
  });

  test('main switch, my switch and the room switch', () {
    Me.opts['fx_float'] = false;
    expect(RoomFx.on('fGame'), false);
    expect(RoomFx.on('aCar'), true);
    Me.opts['fx_float'] = true;
    expect(RoomFx.on('fGame'), true);
    Me.opts['fx_aOthers'] = false;
    expect(RoomFx.gift(500, byMe: true), true);
    expect(RoomFx.gift(500, byMe: false), false);
    RoomFx.setRoom({'aGift': false});
    expect(RoomFx.gift(500, byMe: true), false);
    RoomFx.setRoom({'anim': false});
    expect(RoomFx.on('aRocket'), false);
    expect(RoomFx.on('fGift'), true);
    RoomFx.setRoom({'giftSound': false});
    expect(RoomFx.on('giftSound'), false);
  });

  test('gifts under a price', () {
    RoomFx.setRoom({'min': 20000});
    expect(RoomFx.gift(19999, byMe: true), false);
    expect(RoomFx.gift(20000, byMe: false), true);
  });

  Widget page(Map<String, Object>? sent, {bool ok = true}) {
    var hear = true;
    return MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: RoomFxPanel(
            hear: () => hear,
            setHear: () => hear = !hear,
            changed: () {},
            save: sent == null
                ? null
                : (id, v) async {
                    if (ok) {
                      sent[id] = v;
                      RoomFx.setRoom({...RoomFx.room.value, id: v});
                    }
                    return ok;
                  },
          ),
        ),
      ),
    );
  }

  bool shows(WidgetTester t, String id) => t.widget<FxToggle>(find.descendant(of: find.byKey(ValueKey(id)), matching: find.byType(FxToggle))).on;
  Future<void> tap(WidgetTester t, String id) async {
    await t.scrollUntilVisible(find.byKey(ValueKey(id)), 120, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.byKey(ValueKey(id)));
    await t.pumpAndSettle();
  }

  for (final w in [320.0, 448.0]) {
    testWidgets('panel on a $w wide phone', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 960);
      addTearDown(t.view.reset);
      await t.pumpWidget(page(null));
      expect(find.text('Whole room'), findsNothing); // does not run the room
      await tap(t, 'hear');
      expect(shows(t, 'hear'), false);
      expect(shows(t, 'giftSound'), false);
      await tap(t, 'anim');
      expect(Me.opts['fx_anim'], false);
      expect(shows(t, 'aCar'), false);
      await tap(t, 'aCar'); // under a main switch that is off: nothing happens
      expect(Me.opts['fx_aCar'], null);

      final sent = <String, Object>{};
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(page(sent));
      await t.tap(find.text('Whole room'));
      await t.pumpAndSettle();
      await tap(t, 'fGame');
      await tap(t, 'min100000');
      expect(sent, {'fGame': false, 'min': 100000});
      await tap(t, 'min20000');
      expect((shows(t, 'min20000'), shows(t, 'min100000')), (true, false));
      await tap(t, 'min20000');
      expect(sent['min'], 0);
      await t.tap(find.text('Only for me'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Off for the whole room'), 120, scrollable: find.byType(Scrollable).first);
      expect(shows(t, 'fGame'), false);
      expect(t.takeException(), null);
    });
  }

  testWidgets('not saved: the switch goes back', (t) async {
    await t.pumpWidget(page({}, ok: false));
    await t.tap(find.text('Whole room'));
    await t.pumpAndSettle();
    await tap(t, 'giftSound');
    expect(shows(t, 'giftSound'), true);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
  });
}
