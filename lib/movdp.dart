// DPs travel light (owner 25 Dec: the app eats too much data and battery). Before, the full picture (a moving DP is up to
// 200 KB) was inside every seat, member mark, room, gift and chat list entry, and was downloaded again by every phone each
// time anything of those changed - every minute for each person on a mic. Now only a small still JPEG travels (about 8 KB).
// A moving picture is stored once in mpic/<id>; the small picture carries that id inside (a JPEG comment, invisible, other
// phones simply show the still picture). Every phone fetches the moving one ONCE, keeps it on the phone, and shows it.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:image/image.dart' as img;

import 'cloud.dart';
import 'state.dart';
import 'ui.dart' show savePic;

const _tag = 'MPIC:';

/// GIF or moving WebP file?
bool isMovingPic(Uint8List b) {
  if (b.length < 32) return false;
  if (b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return true; // GIF
  return b[0] == 0x52 && b[1] == 0x49 && b[8] == 0x57 && b[9] == 0x45 && // RIFF....WEBP
      String.fromCharCodes(b, 12, 16) == 'VP8X' && (b[20] & 0x02) != 0;
}

class MoveDp {
  /// goes up when a moving picture arrived: pictures on the screen start to move
  static final tick = ValueNotifier<int>(0);
  static final _have = <String, Uint8List>{};
  static final _busy = <String>{};
  static final _tries = <String, int>{};
  static final _next = <String, DateTime>{};

  /// the id of the moving picture inside a small still one ('' = an ordinary picture)
  static String idOf(Uint8List b) {
    if (b.length < 40 || b[0] != 0xFF || b[1] != 0xD8 || b[2] != 0xFF || b[3] != 0xFE) return '';
    final n = b[4] * 256 + b[5] - 2;
    if (n < _tag.length + 4 || n > 60 || b.length < 6 + n) return '';
    final s = String.fromCharCodes(b, 6, 6 + n);
    return s.startsWith(_tag) ? s.substring(_tag.length) : '';
  }

  static bool ready(String id) => _have.containsKey(id);

  /// the moving picture when this phone has it; else null and it is fetched
  static Uint8List? get(String id) {
    final b = _have[id];
    if (b == null) unawaited(_fetch(id));
    return b;
  }

  static void _keep(String id, Uint8List b) {
    while (_have.length >= 60) {
      _have.remove(_have.keys.first);
    }
    _have[id] = b;
  }

  static List<String> get _dirs {
    final base = Directory.systemTemp.parent.path;
    return ['$base/files/pics', '$base/app_flutter/pics', Directory.systemTemp.path];
  }

  static bool _cleaned = false;
  static void _clean() {
    if (_cleaned) return;
    _cleaned = true;
    try {
      final l = <File>[
        for (final d in _dirs)
          if (Directory(d).existsSync())
            for (final f in Directory(d).listSync())
              if (f is File && f.path.contains('/mp_')) f
      ];
      if (l.length <= 200) return;
      l.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
      for (final f in l.take(l.length - 150)) {
        f.deleteSync();
      }
    } catch (_) {}
  }

  static Future<void> _fetch(String id) async {
    if (_busy.contains(id) || id.contains('/')) return;
    final wait = _next[id];
    if (wait != null && DateTime.now().isBefore(wait)) return;
    _busy.add(id);
    try {
      _clean();
      for (final d in _dirs) {
        final f = File('$d/mp_$id');
        if (await f.exists()) {
          final b = await f.readAsBytes();
          if (isMovingPic(b)) {
            _keep(id, b);
            tick.value++;
            return;
          }
        }
      }
      final s = await Cloud.db.collection('mpic').doc(id).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 25));
      final t = (s.data()?['b'] ?? '').toString();
      if (t.isNotEmpty) {
        final b = base64Decode(t);
        if (isMovingPic(b)) {
          _keep(id, b);
          tick.value++;
          await savePic(b, 'mp_$id');
          return;
        }
      }
      _later(id);
    } catch (_) {
      _later(id);
    } finally {
      _busy.remove(id);
    }
  }

  /// not there yet (still going up from the other phone) or no internet: asked again after 10 s, 20 s, 40 s ... 10 minutes
  static void _later(String id) {
    final n = (_tries[id] ?? 0) + 1;
    _tries[id] = n;
    final secs = n > 6 ? 600 : 5 << n;
    _next[id] = DateTime.now().add(Duration(seconds: secs));
    Timer(Duration(seconds: secs + 1), () => tick.value++); // whoever still shows it asks again
  }

  static String _idFor(Uint8List b) {
    var x = 0x811c9dc5, y = 0x1234567;
    for (final v in b) {
      x = ((x ^ v) * 0x01000193) & 0xffffffff;
      y = ((y + v) * 0x01000193 + 7) & 0xffffffff;
    }
    return '${x.toRadixString(16)}${y.toRadixString(16)}${b.length.toRadixString(16)}';
  }

  /// a picture as a small still JPEG; [id] = its moving picture
  static Future<Uint8List?> _still(Uint8List b, String id, int px) async {
    try {
      final codec = await ui.instantiateImageCodec(b, targetWidth: px, targetHeight: px);
      final at = codec.frameCount ~/ 4; // the first picture of a GIF is often empty
      ui.Image? im;
      for (var i = 0; i <= at; i++) {
        im?.dispose();
        im = (await codec.getNextFrame()).image;
      }
      codec.dispose();
      final bd = await im!.toByteData(format: ui.ImageByteFormat.rawRgba);
      final w = im.width, h = im.height;
      im.dispose();
      if (bd == null) return null;
      final j = img.encodeJpg(img.Image.fromBytes(width: w, height: h, bytes: bd.buffer, numChannels: 4), quality: 82);
      if (id.isEmpty) return j;
      final c = ascii.encode('$_tag$id');
      return (BytesBuilder()..add(j.sublist(0, 2))..add([0xFF, 0xFE, 0, c.length + 2])..add(c)..add(j.sublist(2))).toBytes();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _up(String id, String b64) async {
    try {
      await Cloud.db.collection('mpic').doc(id).set({'b': b64, 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 60));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// any picture (base64) as a light one; a moving one is put on the server first. Not possible = '' (nothing is lost)
  /// a very small one of a picture that is already light; a moving DP keeps its mark, so it still moves
  static Future<String> tiny(String b64, int px) async {
    try {
      final b = base64Decode(b64);
      final s = await _still(b, idOf(b), px);
      return s == null ? '' : base64Encode(s);
    } catch (_) {
      return '';
    }
  }

  static Future<String> light(String b64, {int px = 160}) async {
    try {
      final b = base64Decode(b64);
      if (idOf(b).isNotEmpty) return b64; // already light
      final mv = isMovingPic(b);
      final id = mv ? _idFor(b) : '';
      final s = await _still(b, id, px);
      if (s == null) return '';
      if (mv) {
        _keep(id, b);
        if (!await _up(id, b64)) return '';
      }
      return base64Encode(s);
    } catch (_) {
      return '';
    }
  }

  // ---- my own DP
  static bool _on = false, _syncing = false;
  static Timer? _t;
  static void start() {
    if (!_on) {
      _on = true;
      Me.saved.addListener(_soon);
    }
    unawaited(sync());
  }

  static void _soon() {
    if (Me.lightOf == Me.thumbKey && Me.lightUp) return;
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 300), sync);
  }

  /// makes my light DP and puts my moving one on the server (once for each new DP)
  static Future<void> sync() async {
    if (_syncing || Me.thumb.length < Me.lightMax || (Me.lightOf == Me.thumbKey && Me.lightUp)) return;
    _syncing = true;
    try {
      final t = Me.thumb, k = Me.thumbKey;
      final b = base64Decode(t);
      final mv = isMovingPic(b);
      final id = mv ? _idFor(b) : '';
      if (Me.lightOf != k) {
        final s = await _still(b, id, 160);
        if (s == null || Me.thumbKey != k) return;
        Me.light = base64Encode(s);
        Me.lightOf = k;
        Me.lightUp = !mv;
        if (mv) _keep(id, b);
        await Me.save(); // the small one goes out everywhere now
      }
      if (mv && !Me.lightUp) {
        final ok = Cloud.user != null && await _up(id, t);
        if (Me.thumbKey != k) return;
        if (ok) {
          Me.lightUp = true;
          await Me.save();
        } else {
          _t?.cancel();
          _t = Timer(const Duration(seconds: 30), sync);
        }
      }
    } catch (_) {
    } finally {
      _syncing = false;
    }
  }
}
