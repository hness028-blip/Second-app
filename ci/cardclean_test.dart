// The small card of another person: nobody but ID 143 sees more than the person, their tags, CPs and
// Follow, Mention, Chat, Track, Profile, Gift (owner 2 Jan, like Ayoom).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/cplevel.dart' show CpPts;
import 'package:second/procard.dart' show CardCpRow;
import 'package:second/social.dart' show ShinyName, cardMentionHook, showUserCard;
import 'package:second/state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setupFirebaseCoreMocks();
  setUpAll(Firebase.initializeApp);
  final dir = Platform.environment['SHOTS'];
  if (dir != null) {
    setUpAll(() async {
      for (final (n, f) in [('Roboto', Platform.environment['CARD_FONT'] ?? ''), ('MaterialIcons', Platform.environment['CARD_ICONS'] ?? '')]) {
        if (f.isNotEmpty) await (FontLoader(n)..addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())))).load();
      }
    });
  }
  for (final role in const ['User', 'Reseller', 'Official', 'Manager', 'Super Admin', 'CEO', 'OWNER143']) {
    for (final w in const [320, 392]) {
      testWidgets('card seen by $role, $w wide', (t) async {
        t.view.devicePixelRatio = 2;
        t.view.physicalSize = Size(w * 2, 1700);
        addTearDown(t.view.reset);
        final owner = role == 'OWNER143';
        Me.uid = owner ? '143' : '555123';
        Me.role = owner ? 'User' : role;
        Me.roles = [Me.role];
        for (var i = 0; i < 4; i++) {
          CpPts.all[CpPts.key('u777', 'c$i')] = 900000 ~/ (i + 1); // CPs show from level 1 on
        }
        cardMentionHook = (_) {};
        addTearDown(() => cardMentionHook = null);
        final key = GlobalKey();
        late BuildContext cx;
        await t.pumpWidget(RepaintBoundary(
            key: key,
            child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData.dark(),
                home: Scaffold(
                    backgroundColor: const Color(0xFF3A2160),
                    body: Builder(builder: (c) {
                      cx = c;
                      return const SizedBox.expand();
                    })))));
        showUserCard(cx, {
          'sid': '777888', 'uid': 'u777', 'name': 'Sana', 'sv': 7, 'wl': 35, 'cl': 27, 'roles': ['Manager', 'BD', 'Agent'],
          'cps': ['Ali|Couple', 'Omar|Brother', 'Hina|Sister', 'Zara|Best Friend'], 'cpu': ['c0|Couple', 'c1|Brother', 'c2|Sister', 'c3|Best Friend'],
        });
        for (var i = 0; i < 20; i++) {
          await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(t.takeException(), null);
        for (final b in const ['Follow', 'Mention', 'Track', 'Profile', 'Gift']) {
          if (!owner) expect(find.text(b), findsOneWidget, reason: b);
        }
        expect(find.byType(CardCpRow), findsOneWidget);
        expect(find.byType(ShinyName), findsOneWidget); // the name stands once, also with a nameplate
        final again = find.byWidgetPredicate((x) => x is RichText && x.text.toPlainText() == 'Sana', skipOffstage: false);
        expect(again.evaluate().where((e) => e.findAncestorWidgetOfExactType<ShinyName>() == null), isEmpty);
        final more = find.byWidgetPredicate((x) => x is ButtonStyleButton, skipOffstage: false);
        expect(more, owner ? findsWidgets : findsNothing);
        expect(find.text('copied'), owner ? findsOneWidget : findsNothing);
        if (dir != null) {
          await t.runAsync(() async {
            final im = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 2);
            File('$dir/clean_${role}_$w.png').writeAsBytesSync((await im.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 12));
      });
    }
  }
}
