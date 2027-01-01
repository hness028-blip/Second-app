// Charm / CP / Family (owner 1 Jan): everybody stays on the own place, only the CP card turns; a place never changes by itself.
// ignore_for_file: subtype_of_sealed_class
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/homelook.dart';
import 'package:second/toplist.dart';

class _Meta implements SnapshotMetadata {
  @override
  final bool isFromCache, hasPendingWrites;
  _Meta(this.isFromCache, this.hasPendingWrites);
}

class _Snap implements DocumentSnapshot<Map<String, dynamic>> {
  final String name;
  @override
  final SnapshotMetadata metadata;
  _Snap(this.name, {bool cache = false, bool mine = false}) : metadata = _Meta(cache, mine);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Map<String, dynamic> row(String n, int v) => {'name': n, 'v': v};

void main() {
  test('same points: same order, whatever order the server sends', () {
    List<String> keys(Map<String, dynamic> u) => [for (final r in ranked({'u': u})) r['key'] as String];
    final a = row('A', 50), b = row('B', 50), c = row('C', 90);
    expect(keys({'a': a, 'b': b, 'c': c}), ['c', 'a', 'b']);
    expect(keys({'b': b, 'c': c, 'a': a}), ['c', 'a', 'b']);
    expect(keys({'b': row('B', 51), 'c': c, 'a': a}), ['c', 'b', 'a']); // really passed
  });

  test('the old copy of the phone is never shown before the server answers', () => _run((from, seen) async {
        from.add(_Snap('old', cache: true));
        from.add(_Snap('only mine', cache: true, mine: true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(seen, isEmpty);
        from.add(_Snap('server'));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        from.add(_Snap('old', cache: true)); // the net went away
        from.add(_Snap('server 2', mine: true));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(seen, ['server', 'server 2']);
      }));

  test('no net: the old copy after a while, but not one with only the own gift', () => _run((from, seen) async {
        from.add(_Snap('old', cache: true));
        from.add(_Snap('only mine', cache: true, mine: true));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(seen, ['old']);
      }));

  testWidgets('Charm and Family stand still, CP turns with its number', (t) async {
    t.view.devicePixelRatio = 3;
    t.view.physicalSize = const Size(392 * 3, 140 * 3);
    addTearDown(t.view.reset);
    final people = [row('Zara', 90), row('Kamran', 50), row('Hina', 20)], cps = [row('Ayesha & Saad', 90), row('Sana & Ali', 50), row('Noor & Umar', 20)];
    final key = GlobalKey();
    final a = AnimationController(vsync: t, duration: const Duration(milliseconds: 480));
    addTearDown(a.dispose);
    Widget page(int at, {int was = 0, bool turn = false}) => MaterialApp(
        home: Scaffold(
            body: RepaintBoundary(
                key: key,
                child: Row(children: [
                  for (var k = 0; k < 3; k++) Expanded(child: HomeTopCard(k, k == 1 ? cps : people, k == 1 ? at : 0, was: was, turn: k == 1 && turn ? a : null)),
                ]))));
    for (var at = 0; at < 3; at++) {
      await t.pumpWidget(page(at));
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await t.pump();
      for (final k in [0, 2]) {
        final card = find.byType(HomeTopCard).at(k);
        double x(String s) => t.getCenter(find.descendant(of: card, matching: find.text(s))).dx;
        expect(x('Top2') < x('Top1') && x('Top1') < x('Top3'), true);
      }
      expect(find.textContaining('CP\nTop${at + 1}', findRichText: true), findsOneWidget);
      final out = Platform.environment['SHOTS'];
      if (out != null) {
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 3);
          File('$out/tops$at.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    }
    // the number changes together with the couple
    await t.pumpWidget(page(1, was: 0, turn: true));
    a.value = .2;
    await t.pump();
    expect(find.textContaining('CP\nTop1', findRichText: true), findsOneWidget);
    a.value = .8;
    await t.pump();
    expect(find.textContaining('CP\nTop2', findRichText: true), findsOneWidget);
  });
}

Future<void> _run(Future<void> Function(StreamController<DocumentSnapshot<Map<String, dynamic>>>, List<String>) body) async {
  final from = StreamController<DocumentSnapshot<Map<String, dynamic>>>();
  final seen = <String>[];
  final sub = settled(from.stream, wait: const Duration(milliseconds: 100)).listen((s) => seen.add((s as _Snap).name));
  await body(from, seen);
  await sub.cancel();
  await from.close();
}
