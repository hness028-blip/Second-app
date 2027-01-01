// A person changes and deletes the own custom gift (owner 1 Jan): the buttons are there for the maker, not for other people.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:second/customgift.dart';
import 'package:second/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Uint8List art(int r) => img.encodePng(img.fill(img.Image(width: 8, height: 8), color: img.ColorRgb8(r, 90, 160)));
// without a login the phone's own id is '-', so these are "mine"
Map<String, dynamic> gift(String name, String uid) => {'name': name, 'pic': base64Encode(art(200)), 'price': 520, 'uid': uid, 'sid': '1', 'by': 'X'};

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CustomGifts.list.clear();
    kCustomGift.clear();
    CustomGifts.put(gift('Other Gift', 'someone'), 'other_gift');
    CustomGifts.put(gift('My Gift', '-'), 'my_gift');
  });

  test('a change keeps the maker, the place and frees the old name', () {
    final d = CustomGifts.changed(gift('My Gift', '-'), name: 'New Name', price: 999);
    CustomGifts.put(d, 'new_name', old: 'my_gift');
    expect([for (final e in CustomGifts.list) e['key']], ['new_name', 'other_gift']);
    expect((kCustomGift.containsKey('My Gift'), kCustomGift['New Name']!.price, d['uid'], d['pic']), (false, 999 * (kCustomGift['Other Gift']!.price ~/ 520), '-', gift('a', '-')['pic']));
  });

  testWidgets('page behind the banner: Edit and Delete on my gift only', (t) async {
    await t.pumpWidget(const MaterialApp(home: MakeGiftPage()));
    await t.pump(const Duration(seconds: 1));
    expect((find.text('My Gift').evaluate().length, find.text('Other Gift').evaluate().length), (1, 0));
    expect((find.byTooltip('Edit').evaluate().length, find.byTooltip('Delete').evaluate().length), (1, 1));
    await t.tap(find.byTooltip('Edit'));
    await t.pumpAndSettle();
    expect((find.text('Edit gift').evaluate().length, find.widgetWithText(TextField, 'My Gift').evaluate().length, find.text('Save').evaluate().length), (1, 1, 1));
  });

  testWidgets('gift panel: three dots on my gift only, they open Edit and Delete', (t) async {
    Gift? sel;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: CustomGiftGrid(sel: null, pick: (g) => sel = g))));
    await t.pump(const Duration(seconds: 1));
    expect((find.text('Other Gift').evaluate().length, find.byIcon(Icons.more_vert_rounded).evaluate().length), (1, 1));
    await t.tap(find.byIcon(Icons.more_vert_rounded));
    await t.pumpAndSettle();
    expect((find.text('Edit').evaluate().length, find.text('Delete').evaluate().length, sel), (1, 1, null));
    await t.tap(find.text('Delete'));
    await t.pumpAndSettle();
    expect(find.text('Delete "My Gift"?'), findsOneWidget);
  });
}
