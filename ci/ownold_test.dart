// What the owner took off an ID comes back only with his yes (owner 2 Jan): the same name, the same picture.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:second/notes.dart';
import 'package:second/ownedit.dart';
import 'package:second/famcontrol.dart';
import 'package:second/ownerplus.dart';
import 'package:second/ownold.dart';
import 'package:second/ownplaces.dart';
import 'package:second/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// a "photo": soft spots of light, other ones for every seed
img.Image photo(int seed) {
  final r = Random(seed), im = img.Image(width: 300, height: 300);
  final l = [for (var i = 0; i < 9; i++) (r.nextDouble() * 300, r.nextDouble() * 300, 25 + r.nextDouble() * 60, r.nextInt(255), r.nextInt(255), r.nextInt(255))];
  for (final p in im) {
    var a = 40.0, b = 40.0, c = 40.0;
    for (final (x, y, s, cr, cg, cb) in l) {
      final w = exp(-(pow(p.x - x, 2) + pow(p.y - y, 2)) / (2 * s * s));
      a += cr * w;
      b += cg * w;
      c += cb * w;
    }
    p.setRgb(min(255, a), min(255, b), min(255, c));
  }
  return im;
}

String b64(img.Image i, {int x = 0, int y = 0, int size = 300, int q = 85}) =>
    base64Encode(img.encodeJpg(img.copyResize(img.copyCrop(i, x: x, y: y, width: size, height: size), width: 160, height: 160), quality: q));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Me.reset();
  });

  test('the same picture is known again, also cut or saved differently; other pictures are not', () {
    for (var s = 0; s < 12; s++) {
      final p = photo(s), k = Old.picKey(b64(p));
      for (final v in [b64(p, q: 40), b64(p, x: 15, y: 15, size: 270), b64(p, x: 0, y: 30, size: 250), b64(p, x: 30, y: 20, size: 240)]) {
        expect(Old.same(k, Old.picKey(v)), true, reason: 'photo $s');
      }
    }
    var wrong = 0;
    for (var a = 0; a < 12; a++) {
      for (var b = a + 1; b < 12; b++) {
        if (Old.same(Old.picKey(b64(photo(a))), Old.picKey(b64(photo(b))))) wrong++;
      }
    }
    expect(wrong, 0);
    expect((Old.picKey(''), Old.picKey('bad')), ('', ''));
  });

  test('real pictures of the app are told apart', () {
    final keys = <String>[];
    for (final f in Directory('assets').listSync().whereType<File>().where((f) => RegExp(r'/(ga_|cp_|top_)[a-z0-9_]+\.webp$').hasMatch(f.path)).take(14)) {
      final k = Old.picKey(base64Encode(f.readAsBytesSync()));
      if (k.isNotEmpty) keys.add(k);
    }
    var same = 0, all = 0;
    for (var a = 0; a < keys.length; a++) {
      for (var b = a + 1; b < keys.length; b++) {
        all++;
        if (Old.same(keys[a], keys[b])) same++;
      }
    }
    expect(all > 20, true);
    expect(same, 0, reason: '$same of $all');
  });

  test('what the owner changed is remembered; his yes takes it off the list', () {
    final pic = b64(photo(1)), other = b64(photo(2));
    Me.name = 'Ganda Naam';
    Me.thumb = pic;
    OwnEdit.take({'at': 5, 'f': {'name': [5, 'Acha'], 'pic': [5, ''], 'was.${Old.nameKey('Aur Ganda')}': [5, true]}});
    expect((Old.hasName('ganda  NAAM!'), Old.hasName('Aur Ganda'), Old.hasName('Acha'), Old.hasName('Ganda Naam 7'), Old.hasName('Saaf Naam')), (true, true, false, true, false));
    expect((Old.hasPic(pic), Old.hasPic(other), Old.hasPic('')), (true, false, false));
    OwnEdit.take({'at': 6, 'f': {'name': [6, 'Ganda Naam'], 'pic': [6, pic]}});
    expect((Me.name, Me.thumb == pic, Old.hasName('Ganda Naam'), Old.hasPic(pic), Old.hasName('Acha')), ('Ganda Naam', true, false, false, true));
  });

  test('a name much like the old one is known, another name is not', () {
    for (final (a, b) in const [
      ('Ganda Naam', 'GANDA-naam'), ('Ganda Naam', 'Gandaa Naam 786'), ('Ganda Naam', 'g4nda na4m'), ('Ganda Naam', '𝓖𝓪𝓷𝓭𝓪 𝓝𝓪𝓪𝓶'), ('Ganda Naam', 'King Ganda Naam'),
      ('Ganda Naam', 'Gnada Nam'), ('Kutta', 'Kuta'), ('Kutta', 'Kutti'), ('Ali', 'ALI 7'), ('786', '7 8 6'), ('गंदा नाम', 'गन्दा नाम 1'), ('گندا', 'گندا ۔'),
    ]) {
      expect(Old.near(a, b), true, reason: '$a / $b');
    }
    for (final (a, b) in const [
      ('Ganda Naam', 'Saaf Naam'), ('Ali', 'Adi'), ('Ali', 'Alina'), ('Sana', 'Sara'), ('786', '787'), ('Ali Khan', 'Bilal Khan'), ('Ganda Naam', 'Affi'),
      ('User200300', 'User5'), ('राम', 'रोमा'), ('Kutta', 'Kitab'), ('A1', 'A2'), ('Zoya Malik', 'Zara Malik Sheikh'), ('Ganda', ''),
    ]) {
      expect(Old.near(a, b), false, reason: '$a / $b');
    }
    // rooms and families: the word at the end is everybody's
    expect((Old.near("Ganda's room", 'ganda family', place: true), Old.near("Ali's room", "Adi's room", place: true), Old.near('Room 12', 'Room 13', place: true), Old.near('Royal Family', 'Lovely Family', place: true)),
        (true, false, false, false));
  });

  test('a room remembers what the owner took off, and forgets what he gives', () {
    final pic = b64(photo(3)), other = b64(photo(4));
    var m = OldRoom.next(null, {'title': 'Ganda Room', 'rpic': pic}, title: 'Room 5', pic: '');
    expect(m['t'], ['Ganda Room']);
    expect((m['p'] as List).length, 1);
    m = OldRoom.next(m, {'title': 'Room 5', 'rpic': ''}, title: 'Room 6');
    expect(m['t'], ['Ganda Room']);
    m = OldRoom.next(m, {'title': 'Room 6', 'rpic': other}, title: 'ganda room', pic: pic);
    expect(((m['t'] as List).isEmpty, (m['p'] as List).length, Old.samePic(Old.picKey(other), [for (final e in m['p'] as List) '$e'])), (true, 1, true));
  });

  test('family names and pictures: only while the owner keeps them closed', () {
    final was = AppCfg.c;
    addTearDown(() => AppCfg.c = was);
    AppCfg.c = {'famCut': FamCut.next(const {}, 'Ganda Family', 'gone')};
    expect((OldFam.has('ganda  family'), OldFam.has('Gandaa Fam')), (true, false)); // much alike: only for those who had it
    Old.add(OldFam.key('Ganda Family'));
    expect((OldFam.has('Gandaa Fam'), OldFam.has('Phool')), (true, false));
    AppCfg.c = {'famCut': FamCut.next(FamCut.all, 'Ganda Family', 'free')};
    expect((OldFam.has('Ganda Family'), OldFam.has('Gandaa Fam')), (false, false));
    var c = FamCut.next(const {}, 'Phool', 'pic', pic: 'abc');
    c = FamCut.next(c, 'Phool', 'pic', pic: 'xyz');
    c = FamCut.next(c, 'Phool', 'picok', pic: 'abc');
    expect((c['phool'] as Map)['p'], [FamCut.mark('xyz')]);
    expect(FamCut.next(c, 'Phool', 'picok', pic: 'xyz'), {});
  });

  test('the list stays short', () {
    for (var i = 0; i < 40; i++) {
      Old.add('n_$i');
      Old.add('p_$i');
    }
    expect((Me.oldOnes.length, Me.oldOnes.contains('n_39'), Me.oldOnes.contains('n_1'), Me.oldOnes.contains('p_39')), (Old.keepNames + Old.keepPics, true, false, true));
  });

  test('the message can be answered, and a name can not point to another ID', () {
    expect(askOf(Sec.alerts, 'x (ID 5) wants the old name back\n"Ganda"', '143'), (Ask.old, '5_name'));
    expect(askOf(Sec.alerts, 'a (ID 9) wants the old name back (ID 5) wants the old profile picture back', '143'), (Ask.old, '5_pic'));
    expect(askOf(Sec.alerts, 'x (ID 5) wrote your name\n(ID 5) wants the old name back', '143'), null);
    expect(askOf(Sec.alerts, 'x (ID 5) wants the old room name back\n"Ganda"', '143'), (Ask.old, '5_rname'));
    expect(askOf(Sec.alerts, 'x (ID 5) wants the old family picture back', '143'), (Ask.old, '5_fpic'));
    expect(askOf(Sec.posts, 'x (ID 5) wants the old name back', '143'), null);
  });
}
