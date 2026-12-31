// A level stays what it is (owner 31 Dec: levels went up and down by themselves). It only grows, by gifts and spending.
// - LvKeep: the highest totals my own account ever had. An older copy of the account (another phone, a login after the
//   server had taken nothing) brought lower totals back, and the level fell. Kept on the phone for each login (also over
//   a logout) and on the account (users/<uid>.lvTop). Only levels use it: coins and diamonds are never touched.
// - LvSeen: what this phone has already seen of other people and rooms. An old chat line, seat or list copy with a lower
//   level never pulls a level down on the screen.
import 'dart:convert';
import 'dart:math' show max;

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:shared_preferences/shared_preferences.dart';

int _i(Object? v) => v is num ? v.toInt() : 0;

class LvKeep {
  static const key = 'lvtop_';
  static String uid = '';
  static int sent = 0, recv = 0, bought = 0;
  static int fam = 0; // points of my family ...
  static String famName = ''; // ... with this name

  static Map<String, dynamic> get map => {'s': sent, 'r': recv, 'b': bought, 'f': fam, 'fn': famName};

  /// the totals of this login, from the phone
  static void use(SharedPreferences p, String login) {
    if (login == uid) return;
    clear();
    uid = login;
    if (login.isEmpty) return;
    try {
      take(jsonDecode(p.getString('$key$login') ?? '{}'));
    } catch (_) {}
  }

  /// another copy of my totals: the higher ones count. true = something went up
  static bool take(Object? m) {
    if (m is! Map) return false;
    final old = '$map';
    sent = max(sent, _i(m['s']));
    recv = max(recv, _i(m['r']));
    bought = max(bought, _i(m['b']));
    final fn = (m['fn'] ?? '').toString();
    if (fn.isNotEmpty && famName.isEmpty) {
      famName = fn;
      fam = _i(m['f']);
    } else if (fn == famName) {
      fam = max(fam, _i(m['f']));
    }
    return '$map' != old;
  }

  static bool takeWallet(Object? w) => w is Map && take({'s': w['sent'], 'r': w['received'], 'b': w['bought']});

  static void family(String name, int points, {bool fresh = false}) {
    fam = fresh || name != famName ? points : max(fam, points);
    famName = name;
  }

  static Future<void> store(SharedPreferences p) async {
    if (uid.isNotEmpty) await p.setString('$key$uid', jsonEncode(map));
  }

  /// the account is deleted or new: it starts at the beginning
  static Future<void> forget(String login) async {
    if (login == uid) clear();
    await (await SharedPreferences.getInstance()).remove('$key$login');
  }

  static void clear() {
    uid = famName = '';
    sent = recv = bought = fam = 0;
  }
}

class LvSeen {
  static final _p = <String, int>{};
  static final _r = <String, (int, int)>{}; // room -> (made at, all gifts)

  /// level [k] (wl, cl, flv) of the person of [d]; below 0 = hidden by the owner
  static int of(Map<String, dynamic> d, String k) {
    final v = d[k] is num ? _i(d[k]) : 1;
    final id = (d['sid'] ?? '').toString();
    if (v < 0 || id.isEmpty) return v;
    final key = k == 'flv' ? '$id|$k|${d['fam'] ?? ''}' : '$id|$k';
    return _p[key] = max(v, _p[key] ?? v);
  }

  /// the room's data, never with fewer gifts in all than already seen (a room made anew begins again)
  static Map<String, dynamic> room(String id, Map<String, dynamic> d) {
    if (id.isEmpty || d.isEmpty) return d;
    final c = d['createdAt'];
    final old = _r[id];
    final at = c is Timestamp ? c.millisecondsSinceEpoch : old?.$1 ?? 0;
    final now = max(_i(d['giftsAll']), _i(d['weekGifts']));
    if (old != null && old.$2 > now && (old.$1 == 0 || at == 0 || old.$1 == at)) return {...d, 'giftsAll': old.$2};
    _r[id] = (at, now);
    return d;
  }

  static void clear() {
    _p.clear();
    _r.clear();
  }
}
