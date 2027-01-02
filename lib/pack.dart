// Light app (owner 28 Dec, the same way as AFFI Ludo): the big moving pictures (gifts, entries, frames, VIP cards) are not
// in the APK. Each one comes by itself the first time somebody looks at it, and then stays on the phone.
// ci/pack.py puts them, unchanged, into one file on GitHub and writes assets/pack.txt: name, from, length, check, pack.
// Pictures of older packs stay in those packs, so an update never fetches them again.
// No assets/pack.txt in a build = every picture is in the app itself, as before.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';


const kPackNo = 8; // 5 = the 11 whole-screen gift films of 29 Dec, 6 = the four box rockets of 31 Dec, 7 = sparks without a pale box, role badges without a black fringe, 8 = the rose car gift film of 1 Jan; new or changed pictures stay in the app until this number goes up
String packHome = 'https://github.com/hness028-blip/Second-app/releases/download'; // another one only in tests
String _url(int no) => '$packHome/second-pack-$no/pack.bin';

class Pack {
  static String _dir = '';
  static Future<Map<String, (int, int, int)>>? _index;
  @visibleForTesting
  static set index(Map<String, (int, int, int)> m) => _index = Future.value(m);
  static final _coming = <String, Future<Uint8List?>>{};
  static final _wait = <(String, Completer<void>)>[];
  static final _rush = <String>{}; // somebody is looking at these right now: they never stand in the queue
  static int _open = 0;

  /// A room is being opened, or a step on a mic is asked at the server: pictures wait until that answer is there.
  /// Owner 2 Jan: with the new frames and CP pictures (135 MB in pack 8) up to six big downloads at once took the whole
  /// internet of the phone, and a room stood empty until they were through. Each wait ends by itself after 25 seconds.
  static int _first = 0;
  static Completer<void>? _clear;
  @visibleForTesting
  static bool get waiting => _first > 0;

  /// gives back what ends the wait (harmless when called twice)
  static VoidCallback first([Duration most = const Duration(seconds: 25)]) {
    _first++;
    _clear ??= Completer<void>();
    var done = false;
    late final Timer t;
    void end() {
      if (done) return;
      done = true;
      t.cancel();
      if (--_first > 0) return;
      _clear?.complete();
      _clear = null;
      _next();
    }

    t = Timer(most, end);
    return end;
  }

  /// while I am in a room: fewer pictures at a time, so that voice, seats and chat always get through
  static int rooms = 0;
  static int get _most => rooms > 0 ? 2 : 6;
  static final _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..maxConnectionsPerHost = 10;

  static String get dir {
    if (_dir.isEmpty) {
      final m = RegExp(r'^(.*/com\.shutup\.[a-z]+)/').firstMatch('${Directory.systemTemp.path}/');
      _dir = '${m == null ? Directory.systemTemp.path : '${m.group(1)}/files'}/pack';
    }
    return _dir;
  }

  static Future<Map<String, (int, int, int)>> _list() async {
    try {
      final out = <String, (int, int, int)>{};
      for (final l in const LineSplitter().convert(await rootBundle.loadString('assets/pack.txt'))) {
        final p = l.split(' ');
        if (p.length >= 3) out[p[0]] = (int.parse(p[1]), int.parse(p[2]), p.length > 4 ? int.parse(p[4]) : kPackNo);
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  static File _file(String key, int no) => File('$dir$no/${key.replaceAll('/', '_')}');

  /// is it in the app or on the phone already (nothing to wait for)?
  static Future<bool> here(String key) async {
    final at = (await (_index ??= _list()))[key];
    if (at == null) return true;
    try {
      final f = _file(key, at.$3);
      return await f.exists() && await f.length() == at.$2;
    } catch (_) {
      return false;
    }
  }

  /// a gift that is being played (or just picked in the panel): before every other picture, never behind them in the queue
  static Future<bool> rush(String key) async {
    _rush.add(key);
    for (final w in _wait.where((w) => w.$1 == key).toList()) {
      _wait.remove(w);
      w.$2.complete();
    }
    try {
      await get(key);
      return true;
    } catch (_) {
      return false;
    } finally {
      _rush.remove(key);
    }
  }

  /// null = this one is in the app itself. [calm]: fetched ahead of time, slowly, so the voice and everything else go first
  static Future<Uint8List?> get(String key, {bool calm = false}) async {
    if (!key.startsWith('assets/')) return null;
    final at = (await (_index ??= _list()))[key];
    if (at == null) return null;
    final f = _file(key, at.$3);
    try {
      if (await f.exists() && await f.length() == at.$2) return await f.readAsBytes();
    } catch (_) {}
    final b = await (_coming[key] ??= _fetch(key, f, at.$1, at.$2, at.$3, calm).whenComplete(() {
      // no '=>' here: it would give back the very same Future, and that one would wait for itself for ever
      _coming.remove(key);
    }));
    if (b == null) throw FlutterError('$key has not arrived yet');
    return b;
  }

  static void _next() {
    var free = _most - _open;
    while (free-- > 0 && _first == 0 && _wait.isNotEmpty) {
      _wait.removeAt(0).$2.complete();
    }
  }

  static Future<Uint8List?> _fetch(String key, File f, int from, int n, int no, bool calm) async {
    while (!_rush.contains(key) && (_first > 0 || _open >= _most)) {
      final c = Completer<void>();
      _wait.add((key, c)); // the place in the queue is kept: woken by the next one that is through, or by a rush
      await c.future;
    }
    _open++;
    final out = BytesBuilder(copy: false); // what came stays: after a broken line it goes on from there
    try {
      for (var t = 0; t < 3; t++) {
        try {
          final q = await _http.getUrl(Uri.parse(_url(no)));
          q.headers.set('Range', 'bytes=${from + out.length}-${from + n - 1}');
          final r = await q.close().timeout(const Duration(seconds: 25));
          if (r.statusCode != 206) {
            unawaited(r.listen((_) {}).cancel());
            throw 'HTTP ${r.statusCode}';
          }
          final clock = Stopwatch()..start();
          var got = 0;
          await for (final x in r.timeout(const Duration(seconds: 25))) {
            out.add(x);
            got += x.length;
            // the room's own data first: not reading on makes the sender stop, what came stays
            while (_first > 0 && !_rush.contains(key)) {
              await Future.any([_clear!.future, Future.delayed(const Duration(seconds: 1))]);
            }
            // ahead of time: at most about 400 KB a second (100 in a room), and not at all while a gift is waiting for its film
            while (calm && !_rush.contains(key) && (_rush.isNotEmpty || got > clock.elapsedMilliseconds * (rooms > 0 ? 100 : 400))) {
              await Future.delayed(const Duration(milliseconds: 50));
            }
          }
          if (out.length != n) throw 'cut off';
          final b = out.takeBytes();
          try {
            await f.parent.create(recursive: true);
            final tmp = File('${f.path}.part');
            await tmp.writeAsBytes(b, flush: true);
            await tmp.rename(f.path);
          } catch (_) {}
          return b;
        } catch (_) {
          if (out.length > n) out.clear();
          await Future.delayed(Duration(seconds: 1 + t * 2));
        }
      }
      return null;
    } finally {
      _open--;
      _next();
    }
  }
}

/// pictures: from the app itself, else from the phone / the internet
class PackBundle extends PlatformAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    final b = await Pack.get(key);
    return b == null ? await rootBundle.load(key) : ByteData.sublistView(b);
  }

  @override
  Future<ui.ImmutableBuffer> loadBuffer(String key) async {
    final b = await Pack.get(key);
    return b == null ? rootBundle.loadBuffer(key) : ui.ImmutableBuffer.fromUint8List(b);
  }
}

final _own = PackBundle();
AssetBundle get packBundle => _own;

class PackScope extends StatelessWidget {
  const PackScope({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => DefaultAssetBundle(bundle: _own, child: child);
}

/// A moving picture of the app. While it is on its way (or without internet) its first picture stands there, small (ci/pack.py still).
class PackPic extends StatelessWidget {
  const PackPic(this.path, {super.key, this.width, this.height, this.fit = BoxFit.contain, this.filter = FilterQuality.medium, this.none});
  final String path;
  final double? width, height;
  final BoxFit fit;
  final FilterQuality filter;
  final Widget? none; // when there is no picture at all

  @override
  Widget build(BuildContext context) {
    final name = path.split('/').last;
    final dot = name.lastIndexOf('.');
    Widget still() => Image.asset('assets/still_p_${dot < 0 ? name : name.substring(0, dot)}.webp',
        width: width, height: height, fit: fit, filterQuality: filter, gaplessPlayback: true,
        errorBuilder: (_, __, ___) => none ?? SizedBox(width: width, height: height));
    return Image.asset(path, width: width, height: height, fit: fit, filterQuality: filter, gaplessPlayback: true,
        frameBuilder: (_, child, n, sync) => sync || n != null ? child : still(), errorBuilder: (_, __, ___) => still());
  }
}
