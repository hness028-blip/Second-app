// Fewer writes to Firebase (owner 28 Dec: the daily limit ran out, new IDs and messages were not saved any more).
// - Burst: the first tap is saved at once, what follows within 3 s is added up and saved together (gift combos).
// - Beat: an "I am still here" mark is not sent again while the last one still waits for the server.
// - MicWait: mic minutes are kept on the phone and go up 5 at a time.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:shared_preferences/shared_preferences.dart';

/// adds things up under a key; the first one goes out at once, the rest at most every [gap]
class Burst<T> {
  Burst(this.write, this.join, {this.gap = const Duration(seconds: 3)}) {
    _all.add(this);
    _life ??= AppLifecycleListener(onInactive: flushAll, onHide: flushAll, onPause: flushAll);
  }
  final void Function(String key, T sum) write;
  final T Function(T a, T b) join;
  final Duration gap;
  final _wait = <String, T>{};
  Timer? _t;

  static final _all = <Burst>[];
  static AppLifecycleListener? _life;

  void add(String key, T v) {
    final old = _wait[key];
    _wait[key] = old == null ? v : join(old, v);
    // everything of one tap arrives in the same moment: it goes out together right after it
    if (_t == null) {
      scheduleMicrotask(flush);
      _t = Timer(gap, _again);
    }
  }

  void _again() {
    _t = null;
    if (_wait.isEmpty) return;
    flush();
    _t = Timer(gap, _again);
  }

  void flush() {
    if (_wait.isEmpty) return;
    final m = Map.of(_wait);
    _wait.clear();
    m.forEach(write);
  }

  /// the page it belongs to is gone
  void close() {
    flush();
    _t?.cancel();
    _t = null;
    _all.remove(this);
  }

  /// app goes to the background, logout: nothing waits any longer
  static void flushAll() {
    for (final b in [..._all]) {
      b.flush();
    }
  }
}

/// marks that only say "still here": while one waits for the server (no internet, daily limit) no second one is queued,
/// otherwise a phone collects hundreds of them and sends all when the limit opens again
class Beat {
  static final _busy = <String>{};
  static DateTime? _okAt;
  static void send(String key, Future<void> Function() write) {
    if (!_busy.add(key)) return;
    write().then((_) => ok(), onError: (_) {}).whenComplete(() => _busy.remove(key));
  }

  /// the server has just saved something of mine
  static void ok([DateTime? at]) => _okAt = at ?? DateTime.now();

  /// Does the server save marks right now? While it takes none (daily limit, trouble there) nobody's mark moves, and
  /// silence proves nothing: nobody may be taken off a mic or out of the list for it (owner 31 Dec: IDs vanished).
  static bool works(int sec) => _okAt != null && DateTime.now().difference(_okAt!).inSeconds < sec;
}

/// mic seconds waiting on the phone, for one login: day -> seconds. Kept on the phone, so closing the app loses nothing.
class MicWait {
  MicWait(this.write, {this.most = 300});
  /// saves the seconds of a login
  final void Function(String uid, Map<String, int> days) write;
  final int most;
  static const _key = 'micWait';
  String _uid = '';
  Map<String, int> _d = {};
  bool _read = false;
  Future<void> _line = Future.value(); // one after the other

  Future<void> add(String uid, String day, int sec) => _line = _line.then((_) async {
        await _load();
        if (_uid != uid) _out(); // the other login's minutes are only his
        _uid = uid;
        _d[day] = (_d[day] ?? 0) + sec;
        if (_d.values.fold<int>(0, (a, b) => a + b) >= most) _out();
        await _keep();
      }).catchError((_) {});

  /// left the mic, app in the background, page opened: what waits goes up now
  Future<void> flush() => _line = _line.then((_) async {
        await _load();
        if (_d.isEmpty) return;
        _out();
        await _keep();
      }).catchError((_) {});

  void _out() {
    if (_d.isEmpty || _uid.isEmpty) return;
    write(_uid, _d);
    _d = {};
  }

  Future<void> _load() async {
    if (_read) return;
    _read = true;
    try {
      final s = (await SharedPreferences.getInstance()).getString(_key) ?? '';
      if (s.isEmpty) return;
      final m = jsonDecode(s) as Map;
      _uid = '${m['u']}';
      _d = {for (final e in (m['d'] as Map).entries) '${e.key}': (e.value as num).toInt()};
    } catch (_) {}
  }

  Future<void> _keep() async {
    final p = await SharedPreferences.getInstance();
    if (_d.isEmpty) {
      await p.remove(_key);
    } else {
      await p.setString(_key, jsonEncode({'u': _uid, 'd': _d}));
    }
  }
}
