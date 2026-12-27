// Weak internet (owner 26 Dec: rooms did not open, only "?"). The Firebase line can hang for a long time when the net
// drops or changes while everything else on the phone works. Here: open that line anew, and read a room the ordinary
// web way, which gets through on nets where the other one hangs.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'cloud.dart';

class NetFix {
  static DateTime _last = DateTime(2020);

  /// close the hanging line and open a new one (at most every 15 seconds)
  static Future<void> renew() async {
    if (DateTime.now().difference(_last).inSeconds < 15) return;
    _last = DateTime.now();
    try {
      await FirebaseFirestore.instance.disableNetwork().timeout(const Duration(seconds: 4));
    } catch (_) {}
    try {
      await FirebaseFirestore.instance.enableNetwork().timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  /// does the Firebase line itself answer? (one small question to the server)
  static Future<bool> alive(DocumentReference<Map<String, dynamic>> ref) async {
    try {
      await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 6));
      return true;
    } catch (_) {
      return false;
    }
  }

  static final _http = HttpClient()..connectionTimeout = const Duration(seconds: 10);

  static Future<Map<String, dynamic>?> _get(String path) async {
    final t = await Cloud.user?.getIdToken().timeout(const Duration(seconds: 8));
    if (t == null) return null;
    final rq = await _http.getUrl(Uri.parse('https://firestore.googleapis.com/v1/projects/second-641ea/databases/(default)/documents/${AppDb.prefix}$path'));
    rq.headers.set('Authorization', 'Bearer $t');
    final r = await rq.close().timeout(const Duration(seconds: 15));
    final s = await r.transform(utf8.decoder).join().timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return null;
    return jsonDecode(s) as Map<String, dynamic>;
  }

  /// the first [n] documents of a list, the biggest [by] first: id -> data
  static Future<Map<String, Map<String, dynamic>>?> top(String col, String by, int n) async {
    try {
      final t = await Cloud.user?.getIdToken().timeout(const Duration(seconds: 8));
      if (t == null) return null;
      final rq = await _http.postUrl(Uri.parse('https://firestore.googleapis.com/v1/projects/second-641ea/databases/(default)/documents:runQuery'));
      rq.headers.set('Authorization', 'Bearer $t');
      rq.headers.contentType = ContentType.json;
      rq.write(jsonEncode({
        'structuredQuery': {
          'from': [{'collectionId': '${AppDb.prefix}$col'}],
          'orderBy': [{'field': {'fieldPath': by}, 'direction': 'DESCENDING'}],
          'limit': n,
        }
      }));
      final r = await rq.close().timeout(const Duration(seconds: 15));
      final s = await r.transform(utf8.decoder).join().timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return null;
      return {
        for (final x in jsonDecode(s) as List)
          if (x['document'] != null) '${x['document']['name']}'.split('/').last: _f(x['document']['fields'])
      };
    } catch (_) {
      return null;
    }
  }

  static dynamic _v(dynamic x) {
    final m = x as Map<String, dynamic>;
    if (m.isEmpty) return null;
    final v = m.values.first;
    return switch (m.keys.first) {
      'integerValue' => int.tryParse('$v') ?? 0,
      'doubleValue' => (v as num).toDouble(),
      'timestampValue' => Timestamp.fromDate(DateTime.parse('$v')),
      'mapValue' => _f((v as Map)['fields']),
      'arrayValue' => [for (final e in ((v as Map)['values'] as List?) ?? const []) _v(e)],
      'nullValue' => null,
      _ => v,
    };
  }

  static Map<String, dynamic> _f(dynamic f) => {for (final e in ((f as Map?) ?? const {}).entries) '${e.key}': _v(e.value)};

  /// one document, null = not there / no answer
  static Future<Map<String, dynamic>?> doc(String path) async {
    try {
      final j = await _get(path);
      return j == null ? null : _f(j['fields']);
    } catch (_) {
      return null;
    }
  }

  /// the documents of a small list: id -> data
  static Future<Map<String, Map<String, dynamic>>?> list(String path) async {
    try {
      final j = await _get('$path?pageSize=60');
      if (j == null) return null;
      return {for (final d in (j['documents'] as List?) ?? const []) '${d['name']}'.split('/').last: _f(d['fields'])};
    } catch (_) {
      return null;
    }
  }
}
