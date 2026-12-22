// Gmail and city of users live on the server behind the owner's password (owner 21 Dec), not in the open database.
// Each phone sends its own once; the owner's app moves what older builds left in 'uinfo' and removes it there.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart' show Guard;
import 'state.dart';

const _cityKeys = ['area', 'city', 'district', 'province', 'locCountry', 'cityAt'];

class PrivInfo {
  static Map<String, dynamic> _wipe(Iterable<String> keys) => {for (final k in keys) k: FieldValue.delete()};

  /// my own Gmail (+ city when [city] is given): only sent when something changed
  static Future<bool> sendMine(String email, [Map<String, dynamic>? city]) async {
    if (Me.uid.isEmpty || Guard.dev.isEmpty) return false;
    final p = await SharedPreferences.getInstance();
    final kSent = 'piSent_${Me.uid}', kMoved = 'piMoved_${Me.uid}';
    final body = <String, dynamic>{'sid': Me.shownId, 'name': Me.name, 'email': email, ...?city};
    final ref = Cloud.db.collection('uinfo').doc(Me.uid);
    final first = p.getBool(kMoved) != true;
    if (first) {
      // what an older build saved about my city comes along once
      final old = (await ref.get()).data() ?? {};
      for (final k in _cityKeys) {
        if (body[k] == null && old[k] != null) body[k] = old[k];
      }
    }
    final mark = jsonEncode(body);
    if (!first && p.getString(kSent) == mark) return true;
    final r = await Guard.post('/ban/myinfo', {...body, 'dev': Guard.dev, 'id': Me.uid});
    if (r['ok'] != true) return false;
    await p.setString(kSent, mark);
    if (first) {
      await ref.set(_wipe(['email', ..._cityKeys]), SetOptions(merge: true)); // removed only after the server has it
      await p.setBool(kMoved, true);
    }
    return true;
  }

  /// owner: everyone's Gmail + city, by inner ID
  static Future<Map<String, Map<String, dynamic>>> all(String pass) async {
    final r = await Guard.post('/ban/pinfo', {'pass': pass});
    if (r['ok'] != true) throw r['error'] ?? 'Error';
    return ((r['list'] as Map?) ?? const {}).map((k, v) => MapEntry(k.toString(), Map<String, dynamic>.from(v as Map)));
  }

  static bool _swept = false;

  /// owner: move what older builds wrote into the open database; a field is removed only after the server said it has it
  static Future<void> sweep(String pass, {bool again = false}) async {
    if (pass.isEmpty || (_swept && !again)) return;
    _swept = true;
    try {
      final col = Cloud.db.collection('uinfo');
      final docs = <String, Map<String, dynamic>>{};
      for (final f in const ['email', 'city']) {
        final q = await col.orderBy(f).limit(300).get().timeout(const Duration(seconds: 25)); // only docs that still have it
        for (final d in q.docs) {
          docs[d.id] = d.data();
        }
      }
      final ids = docs.keys.toList();
      for (var i = 0; i < ids.length; i += 25) {
        final part = ids.sublist(i, i + 25 > ids.length ? ids.length : i + 25);
        final r = await Guard.post('/ban/pimport', {
          'pass': pass,
          'rows': [
            for (final id in part)
              {
                'id': id,
                for (final k in ['sid', 'name', 'email', ..._cityKeys])
                  if (docs[id]![k] != null) k: docs[id]![k],
              }
          ],
        });
        if (r['ok'] != true) return;
        for (final id in (r['saved'] as List?) ?? const []) {
          await col.doc(id.toString()).update(_wipe(['email', ..._cityKeys])).catchError((_) {});
        }
      }
    } catch (_) {}
  }
}
