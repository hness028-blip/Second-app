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

  static String home = 'https://firestore.googleapis.com/v1/$_db/documents'; // another one only in tests
  static const _db = 'projects/second-641ea/databases/(default)';
  static Future<String?> Function() token = () async => await Cloud.user?.getIdToken().timeout(const Duration(seconds: 8));

  /// the server's own time by its last web answer (no phone's clock): tells at once which ID on a mic is long gone
  static DateTime? serverTime;
  static void _clock(HttpClientResponse r) {
    try {
      serverTime = r.headers.date ?? serverTime;
    } catch (_) {}
  }

  static Future<Map<String, dynamic>?> _get(String path) async {
    final t = await token();
    if (t == null) return null;
    final rq = await _http.getUrl(Uri.parse('$home/${AppDb.prefix}$path'));
    rq.headers.set('Authorization', 'Bearer $t');
    final r = await rq.close().timeout(const Duration(seconds: 15));
    _clock(r);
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

  // ---- a step asked and answered in one go (like runTransaction), the ordinary web way

  static Future<dynamic> _post(String what, Map<String, dynamic> body) async {
    final t = await token();
    if (t == null) throw const SocketException('not logged in');
    final rq = await _http.postUrl(Uri.parse('$home:$what'));
    rq.headers.set('Authorization', 'Bearer $t');
    rq.headers.contentType = ContentType.json;
    rq.write(jsonEncode(body));
    final r = await rq.close().timeout(const Duration(seconds: 10));
    _clock(r);
    final s = await r.transform(utf8.decoder).join().timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) throw HttpException('${r.statusCode}');
    return jsonDecode(s);
  }

  /// [plan] sees the documents [ids] of the list [col] (full path) as the server has them now and says what to write:
  /// id -> whole document, null = delete. Somebody else changed one meanwhile = nothing is written, asked again.
  static Future<R> step<R>(String col, List<String> ids, (R, Map<String, Map<String, dynamic>?>) Function(Map<String, Map<String, dynamic>?> now) plan) async {
    for (var n = 0;; n++) {
      final tx = (await _post('beginTransaction', const {}))['transaction'];
      String name(String id) => '$_db/documents/$col/$id';
      final got = await _post('batchGet', {'documents': [for (final i in ids) name(i)], 'transaction': tx}) as List;
      final now = <String, Map<String, dynamic>?>{for (final i in ids) i: null};
      for (final g in got) {
        final f = g['found'];
        if (f != null) now['${f['name']}'.split('/').last] = _f(f['fields']);
      }
      final (r, w) = plan(now);
      try {
        await _post('commit', {
          'transaction': tx,
          'writes': [
            for (final e in w.entries)
              if (e.value == null)
                {'delete': name(e.key)}
              else
                {
                  'update': {
                    'name': name(e.key),
                    'fields': {for (final x in e.value!.entries) if (x.value is! FieldValue) x.key: _w(x.value)},
                  },
                  // the only FieldValue used on a mic is the server's time
                  'updateTransforms': [
                    for (final x in e.value!.entries)
                      if (x.value is FieldValue) {'fieldPath': '`${x.key}`', 'setToServerValue': 'REQUEST_TIME'}
                  ],
                }
          ],
        });
        return r;
      } on HttpException catch (e) {
        if (e.message != '409' || n >= 2) rethrow;
      }
    }
  }

  static Map<String, dynamic> _w(Object? v) => switch (v) {
        null => {'nullValue': null},
        bool b => {'booleanValue': b},
        int i => {'integerValue': '$i'},
        double d => {'doubleValue': d},
        String s => {'stringValue': s},
        Timestamp t => {'timestampValue': t.toDate().toUtc().toIso8601String()},
        Map m => {'mapValue': {'fields': {for (final e in m.entries) '${e.key}': _w(e.value)}}},
        Iterable l => {'arrayValue': {'values': [for (final e in l) _w(e)]}},
        _ => throw ArgumentError('not for the web way: ${v.runtimeType}'),
      };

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
