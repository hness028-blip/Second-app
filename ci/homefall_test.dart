// Balloons, stars and poppers over Home: fall once, slowly (5.5 s), leave nothing behind, never catch a finger, stop on another tab
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/homefall.dart';

void main() {
  Future<void> open(WidgetTester t, bool on, VoidCallback tap) => t.pumpWidget(MaterialApp(
      home: Stack(fit: StackFit.expand, children: [Scaffold(body: GestureDetector(onTap: tap, child: const ColoredBox(color: Colors.white, child: SizedBox.expand()))), HomeFall(on: on)])));
  // real decoding of the pictures needs runAsync
  Future<void> load(WidgetTester t) async {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
  }

  void life(WidgetTester t, List<AppLifecycleState> l) => l.forEach(t.binding.handleAppLifecycleStateChanged);

  testWidgets('falls once, taps go through, then gone', (t) async {
    var taps = 0;
    await open(t, true, () => taps++);
    await load(t);
    expect(find.byType(Image), findsNWidgets(18));
    await t.pump(const Duration(milliseconds: 2600));
    for (final e in find.byType(Image).evaluate().toList()) {
      await t.tapAt(t.getCenter(find.byWidget(e.widget)).translate(0, 0));
    }
    expect(taps, greaterThan(5));
    await t.pump(const Duration(milliseconds: 3000));
    await t.pump();
    expect(find.byType(Image), findsNothing);
    // a short look at another app: no new rain
    life(t, [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await load(t);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('another tab takes it away', (t) async {
    await open(t, true, () {});
    await load(t);
    expect(find.byType(Image), findsNWidgets(18));
    await open(t, false, () {});
    expect(find.byType(Image), findsNothing);
  });
}
