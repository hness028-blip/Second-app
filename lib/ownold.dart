// What the app owner took off an ID does not come back by itself (owner 2 Jan): when that person takes the same old name or
// profile picture again, or one much like it, it goes to the owner first (Official > Alerts, with Approve / Refuse). Anything
// else they pick is theirs at once, as always. Rooms and families: ownplaces.dart.
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'notes.dart' show Sec, sendNote;
import 'ownedit.dart' show OwnEdit, Their;
import 'ownplaces.dart' show OldFam, OldRoom, tellAllowed;
import 'state.dart';
import 'words.dart' show Plain;

class Old {
  static const keepNames = 20, keepPics = 4;

  /// Me.oldOnes: 'n_<name key>' and 'p_<very small copy of the picture>', 'f_<family name>' and 'q_<its picture>', newest last;
  /// kept on the account
  static void add(String k) {
    if (k.length < 3) return;
    final l = Me.oldOnes..remove(k);
    l.add(k);
    for (final (p, most) in const [('n_', keepNames), ('p_', keepPics), ('f_', 10), ('q_', 3)]) {
      final own = l.where((e) => e.startsWith(p)).toList();
      for (final e in own.take(max(0, own.length - most))) {
        l.remove(e);
      }
    }
  }

  static String nameKey(String n) => n.trim().isEmpty ? '' : 'n_${_key(n)}';
  static String _key(String n) {
    final k = Plain(n).text.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true), '');
    return k.isNotEmpty ? k : n.trim();
  }

  static bool hasName(String n) => Me.oldOnes.any((e) => e.startsWith('n_') && near(e.substring(2), n));
  static bool hasPic(String b64) => samePic(picKey(b64), Me.oldOnes);
  static bool samePic(String k, Iterable<String> l, {String of = 'p_'}) => k.isNotEmpty && l.any((e) => e.startsWith(of) && same(e, k));

  // ---- names that are much alike

  static const _leet = {'0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '@': 'a', r'$': 's'};
  static final _word = RegExp(r"(?:['’]\s*s\s+)?(?<!\p{L})(?:rooms?|family|fam)(?!\p{L})", unicode: true);

  /// only what is read as letters: no fancy font, no numbers and signs, no letter twice. [place] = a room or family, whose
  /// names all end with the same words
  static String _letters(String n, bool place, {bool twice = false}) {
    var s = Plain(n).text.toLowerCase();
    if (place) s = s.replaceAll(_word, ' ');
    s = s.replaceAllMapped(RegExp(r'(?<=[a-z])[013457@$](?=[a-z])'), (m) => _leet[m[0]]!);
    s = s.replaceAll(RegExp(r'[ङञणनम]्(?=[क-ह])'), 'ं').replaceAll('़', ''); // two ways to write the same in Hindi
    s = s.replaceAll(RegExp(r'[^\p{L}\p{M}]', unicode: true), '');
    return twice ? s : s.replaceAllMapped(RegExp(r'(.)\1+', unicode: true), (m) => m[1]!);
  }

  /// nothing in it that is a name of its own ("Room 12345", "User200300")
  static bool plain(String n, {bool place = false}) => const ['', 'user', 'room', 'guest', 'family'].contains(_letters(n, place));

  /// [n] is the old name [old], or written only a little differently: other letters or numbers around it, letters doubled,
  /// one letter changed (two in a long name), the old name with more words
  static bool near(String old, String n, {bool place = false}) {
    if (_key(old) == _key(n)) return true;
    final a = _letters(old, place), b = _letters(n, place);
    if (a.length < 3 || b.length < 3 || plain(old, place: place) || plain(n, place: place)) return false;
    if (a == b || (a.length >= 4 && b.contains(a)) || (b.length >= 5 && a.contains(b) && b.length >= a.length * .7)) return true;
    final l = min(_letters(old, place, twice: true).length, _letters(n, place, twice: true).length), most = l < 5 ? 0 : (l < 9 ? 1 : 2);
    return most > 0 && (a.length - b.length).abs() <= most && _steps(a, b) <= most;
  }

  /// letters to change, add, leave out or swap with the next one
  static int _steps(String a, String b) {
    var p = <int>[], q = [for (var j = 0; j <= b.length; j++) j];
    for (var i = 1; i <= a.length; i++) {
      final r = [i];
      for (var j = 1; j <= b.length; j++) {
        var v = min(min(q[j], r[j - 1]) + 1, q[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) v = min(v, p[j - 2] + 1);
        r.add(v);
      }
      p = q;
      q = r;
    }
    return q.last;
  }

  /// what I have now is allowed: the owner gave it, or said yes
  static void clean() {
    Me.oldOnes.remove(nameKey(Me.name));
    final p = Me.oldOnes.any((e) => e.startsWith('p_')) ? picKey(Me.thumb) : '';
    if (p.isNotEmpty) Me.oldOnes.removeWhere((e) => e.startsWith('p_') && same(e, p));
  }

  // ---- pictures: cut round again or saved again it is another file, so the pictures themselves are compared

  static const _n = 20;

  /// 'p_' + 20 x 20 in colour; '' = no picture
  static String picKey(String b64) {
    if (b64.isEmpty) return '';
    try {
      final b = base64Decode(b64);
      final d = img.findDecoderForData(b), all = d?.startDecode(b)?.numFrames ?? 0;
      if (all < 1) return '';
      var o = _small(d!.decodeFrame(0));
      if (all > 1 && o != null && _empty(o)) o = _small(d.decodeFrame(all ~/ 2)) ?? o; // a moving one that begins with nothing
      if (o == null) return '';
      return 'p_${base64Encode(o)}';
    } catch (_) {
      return '';
    }
  }

  static bool _empty(Uint8List o) => o.reduce(max) - o.reduce(min) < 12;
  static Uint8List? _small(img.Image? im) {
    if (im == null) return null;
    final s = img.copyResize(im.convert(numChannels: 4), width: _n, height: _n, interpolation: img.Interpolation.average);
    final o = Uint8List(_n * _n * 3);
    var i = 0;
    for (final p in s) {
      for (final v in [p.r, p.g, p.b]) {
        o[i++] = (v * p.a / 255).round().clamp(0, 255);
      }
    }
    return o;
  }

  /// the same picture, also cut a little closer, wider or to the side
  static bool same(String a, String b) => a == b || alike(a, b) > .86;

  /// 1 = the same, 0 or less = nothing in common
  static double alike(String a, String b) {
    var best = -1.0;
    try {
      final x = base64Decode(a.substring(2)), y = base64Decode(b.substring(2));
      if (x.length != _n * _n * 3 || y.length != x.length) return -1;
      for (final z in const [1.0, .94, 1.06, .88, 1.14, .82, 1.22, .76, 1.32]) {
        for (var dy = -3.0; dy <= 3; dy += .5) {
          for (var dx = -3.0; dx <= 3; dx += .5) {
            best = max(best, _like(x, y, z, dx, dy, best));
          }
        }
      }
    } catch (_) {}
    return best;
  }

  static const _c = (_n - 1) / 2, _r2 = (_n / 2 - .7) * (_n / 2 - .7);
  /// the points inside the circle (the corners are cut off on a round picture)
  static final _in = [for (var j = 0; j < _n; j++) for (var i = 0; i < _n; i++) if ((i - _c) * (i - _c) + (j - _c) * (j - _c) <= _r2) (i, j)];

  /// how much of the picture the other one explains, colour by colour
  static double _like(Uint8List x, Uint8List y, double z, double dx, double dy, double best) {
    var n = 0, err = .0;
    final sum = [.0, .0, .0];
    var sq = .0;
    for (final (i, j) in _in) {
      final p = (i - _c) * z + dx, q = (j - _c) * z + dy;
      if (p * p + q * q > _r2) continue;
      n++;
      final px = p + _c, py = q + _c, x0 = min(px.floor(), _n - 2), y0 = min(py.floor(), _n - 2), fx = px - x0, fy = py - y0;
      final k = (y0 * _n + x0) * 3, o = (j * _n + i) * 3;
      for (var c = 0; c < 3; c++) {
        final b = (y[k + c] * (1 - fx) + y[k + 3 + c] * fx) * (1 - fy) + (y[k + _n * 3 + c] * (1 - fx) + y[k + _n * 3 + 3 + c] * fx) * fy;
        final a = x[o + c];
        err += (a - b) * (a - b);
        sum[c] += a;
        sq += a * a;
      }
    }
    if (n < _in.length * .6) return -1;
    final v = (sq - (sum[0] * sum[0] + sum[1] * sum[1] + sum[2] * sum[2]) / n) / n;
    return 1 - err / n / max(v, 150); // nearly one plain colour: small differences count as small
  }

  // ---- asking

  static const col = 'ownask';
  static const kinds = {'name': 'name', 'pic': 'profile picture', 'rname': 'room name', 'rpic': 'room picture', 'fname': 'family name', 'fpic': 'family picture'};
  static bool isPic(Object? kind) => '$kind'.endsWith('pic');
  static const sent = 'The app owner has to allow this one. Your request is sent: when it is approved, it comes by itself.';
  static const sentFam = 'The app owner has to allow this one. Your request is sent: you get a message with the answer.';
  static const waits = 'Your request is still with the app owner. You get it when it is approved.';
  static const soon = 'The app owner approved it. It comes by itself in a minute.';
  static const refused = 'The app owner did not allow this. You can ask again tomorrow.';
  static bool isAsk(String s) => s == sent || s == sentFam || s == waits || s == soon || s == refused;

  /// [kind]: see [kinds]; gives back what to tell the person. Families only: '' = he allowed it, go on (once)
  static Future<String> ask(String kind, String want, {String room = '', String about = ''}) async {
    final pic = isPic(kind), fam = kind.startsWith('f');
    try {
      final ref = Cloud.db.collection(col).doc('${Me.shownId}_$kind');
      final d = (await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10))).data();
      final was = '${d?['want'] ?? ''}', now = DateTime.now().millisecondsSinceEpoch;
      final again = d != null && '${d['room'] ?? ''}' == room && (pic ? same(picKey(was), picKey(want)) : nameKey(was) == nameKey(want));
      if (again && d['st'] == 'wait') return waits;
      if (again && fam && d['st'] == 'ok' && d['used'] != true) {
        await ref.update({'used': true}).timeout(const Duration(seconds: 12));
        return '';
      }
      if (again && !fam && d['st'] == 'ok' && now - ((d['ms'] as num?) ?? 0) < 600000) return soon;
      // a little other way to write what he refused is the same question
      if (d != null && (again || (!pic && '${d['room'] ?? ''}' == room && near(was, want, place: kind != 'name'))) && d['st'] == 'no' && now - ((d['ms'] as num?) ?? 0) < 86400000) return refused;
      await ref.set({'uid': Cloud.user?.uid ?? '', 'sid': Me.shownId, 'name': Me.name, 'kind': kind, 'want': want, if (room.isNotEmpty) 'room': room, if (about.isNotEmpty) 'about': about, 'st': 'wait', 'ms': now}).timeout(const Duration(seconds: 25));
      await sendNote(Sec.alerts, '143', '',
          '${Me.name} (ID ${Me.shownId}) wants the old ${kinds[kind]} back${pic ? '' : '\n"$want"'}${about.isEmpty ? '' : '\n${fam ? 'Family' : 'Room'} now: $about'}\nYou changed or closed this one before, or one much like it. Nobody sees it until you say yes.');
      return fam ? sentFam : sent;
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  /// before a new profile picture is put on. '' = go on, else what to tell the person. [photo] = the file on this phone
  static Future<String> picFirst(String thumb, String photo) async {
    if (Me.isOwner || !hasPic(thumb)) return '';
    final e = await ask('pic', thumb);
    if (e == sent) (await SharedPreferences.getInstance()).setString('askPic_${Me.uid}', photo);
    return e;
  }

  /// the picture I asked for came back: the clear one on this phone is shown to me, not the small copy
  static Future<void> photoBack(String thumb) async {
    final p = await SharedPreferences.getInstance(), f = p.getString('askPic_${Me.uid}') ?? '';
    if (f.isEmpty || thumb.isEmpty) return;
    Me.photo = f;
    p.remove('askPic_${Me.uid}');
  }

  /// the app owner says yes or no. '' = done
  static Future<String> answer(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> d, bool yes) async {
    if (!Me.isOwner) return 'Only the app owner can do this';
    final kind = '${d['kind']}', name = kind == 'name', want = '${d['want'] ?? ''}', sid = ref.id.split('_').first;
    try {
      if (yes) {
        final pub = (await Cloud.db.collection('pub').doc(sid).get().timeout(const Duration(seconds: 12))).data();
        if (pub == null || '${pub['uid']}' != '${d['uid']}') return 'This ID is not there any more';
        final t = name || kind == 'pic' ? await Their.load({...pub, 'sid': sid}) : null;
        if (t != null && !t.found) return 'This ID has no account on the server';
        final e = t == null
            ? await (kind.startsWith('r') ? OldRoom.allow(d) : OldFam.allow({...d, 'sid': sid}))
            : name
                ? await OwnEdit.rename(t, want, ok: true) : await OwnEdit.save(t, {'pic': want}, 'allowed the old picture of', ok: true);
        if (e.isNotEmpty) return e;
      }
      await ref.set({'st': yes ? 'ok' : 'no', 'ms': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      if (yes && !name && kind != 'pic') await tellAllowed({...d, 'sid': sid});
      if (!yes) await sendNote(Sec.alerts, sid, '${d['name'] ?? ''}', 'The app owner did not allow your old ${kinds[kind]}${isPic(kind) ? '' : ' "$want"'}. Please choose another one.');
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }
}
