// Small banners between the trophy and the members count of a room (owner 1 Jan): a game win on the red dragon (the game's
// own logo on top, name, "Got" and what was won), a gift on the flowers (sender, receiver, gift, count).
// They stay inside their own row: never over the room name, the trophy or the mics. Art: tools/make_win_banners.py.
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'giftfly.dart' show giftPic;
import 'lightloop.dart';
import 'me.dart' show fmt;
import 'state.dart';
import 'ui.dart';

class WinItem {
  WinItem({required this.name, required this.pic, required this.gift, required this.count, this.won = 0, this.beans = false, this.game = '', this.note = '',
      this.to = '', this.toPic = ''});
  final String name, pic, game; // game: key of the game it was won in (empty = a gift)
  final String note; // own line instead of 'sent ...' (worldwide gifts from other rooms)
  final String to, toPic;
  final Gift gift;
  final bool beans; // won in Beans, not in Coins
  final int won;
  int count;
  final DateTime at = DateTime.now();

  bool same(WinItem o) => game.isEmpty && o.game.isEmpty && name == o.name && gift.name == o.gift.name && to == o.to && note == o.note;
}

/// the logo of a game: the coin games by their key, the room games by the name of their document
String gameLogo(String k) => 'assets/wg_g_${const {'ludo': 'lu', 'carrom': 'ca', 'chess': 'ch', 'domino': 'do', 'cards': 'cc'}[k] ?? k}.webp';

/// Wins of the coin games, told to the people in the same room. One small document per room (rooms/<id>/game/wheel, which every
/// phone in the room already listens to) with six places, so wins of the same round do not wipe each other out.
class WinNews {
  static Map<String, dynamic> line({required String uid, required String name, required String game, required int coins, required int beans, required String id, Object? at}) =>
      {'w': {'${uid.hashCode.abs() % 6}': {'u': uid, 'n': name, 'g': game, 'x': coins, 'b': beans, 'id': id, 'at': at}}};

  static Future<void> tell(CollectionReference<Map<String, dynamic>> rooms, String roomId, String game, {int coins = 0, int beans = 0}) async {
    final u = Cloud.user?.uid;
    if (roomId.isEmpty || u == null || Me.hidden || coins + beans <= 0) return;
    try {
      await rooms.doc(roomId).collection('game').doc('wheel').set(
          line(uid: u, name: Me.name, game: game, coins: coins, beans: beans, id: '${u}_${DateTime.now().millisecondsSinceEpoch}', at: FieldValue.serverTimestamp()),
          SetOptions(merge: true));
    } catch (_) {}
  }

  final _seen = <String>{};

  /// the wins of this document that were not there before; [first] = the state when I came in, nothing of it is shown
  List<Map<String, dynamic>> fresh(Map<String, dynamic>? d, {required bool first, required bool Function(Object? at) now}) {
    final out = <Map<String, dynamic>>[];
    for (final v in ((d?['w'] as Map?) ?? const {}).values) {
      if (v is! Map) continue;
      final m = Map<String, dynamic>.from(v);
      if (!_seen.add('${m['id']}') || first || !now(m['at'])) continue;
      out.add(m);
    }
    return out;
  }
}

class WinStrip extends StatefulWidget {
  const WinStrip({super.key});
  static const high = 50.0;
  @override
  State<WinStrip> createState() => WinStripState();
}

class WinStripState extends State<WinStrip> with TickerProviderStateMixin {
  final _queue = <WinItem>[];
  WinItem? cur;
  DateTime _since = DateTime(2000), _last = DateTime(2000);
  late final AnimationController shine = LightLoop(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  void add(WinItem it) {
    if (it.name.isEmpty || !mounted) return;
    // quick taps of the same gift: the number goes up, no second banner
    final c = cur;
    if (c != null && c.same(it) && slide.status != AnimationStatus.reverse) {
      setState(() => c.count += it.count);
      _last = DateTime.now();
      return;
    }
    for (final q in _queue) {
      if (q.same(it)) {
        q.count += it.count;
        return;
      }
    }
    _queue.add(it);
    // never long behind what really happens: the newest three wait, a gift makes room before a win
    if (_queue.length > 3) {
      final i = _queue.indexWhere((e) => e.game.isEmpty);
      _queue.removeAt(max(0, i));
    }
    if (c == null) _run();
  }

  Future<void> _run() async {
    while (mounted) {
      _queue.removeWhere((e) => DateTime.now().difference(e.at).inSeconds >= 10);
      if (_queue.isEmpty) break;
      setState(() => cur = _queue.removeAt(0));
      _since = _last = DateTime.now();
      shine.repeat();
      await slide.forward(from: 0);
      while (mounted) {
        await Future.delayed(const Duration(milliseconds: 150));
        final now = DateTime.now();
        if (_queue.isEmpty ? now.difference(_last).inMilliseconds > 3500 : now.difference(_since).inMilliseconds > 2000) break;
      }
      if (!mounted) return;
      await slide.reverse();
    }
    if (!mounted) return;
    shine.stop();
    setState(() => cur = null);
  }

  @override
  void dispose() {
    shine.dispose();
    slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = cur;
    // its place is always kept, so the mics never jump
    return SizedBox(
      height: WinStrip.high,
      child: it == null
          ? null
          : LayoutBuilder(builder: (_, box) {
              // a narrow phone: the picture gets a little narrower first, then the whole banner smaller
              final w = box.maxWidth.clamp(200.0, 260.0);
              return IgnorePointer(
                child: ClipRect(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedBuilder(
                      animation: slide,
                      builder: (_, child) => Opacity(
                        opacity: slide.value,
                        child: Transform.scale(scale: 0.5 + 0.5 * Curves.easeOutBack.transform(slide.value).clamp(0.0, 1.0), child: child),
                      ),
                      child: SizedBox(width: w, height: WinStrip.high, child: WinBanner(it, key: ObjectKey(it), shine: shine)),
                    ),
                  ),
                ),
              );
            }),
    );
  }
}

/// one banner: the art is 5 : 1, the texts sit in its dark field
class WinBanner extends StatelessWidget {
  final WinItem it;
  final Animation<double> shine;
  const WinBanner(this.it, {super.key, required this.shine});

  static const _sh = [Shadow(color: Colors.black, blurRadius: 3)];
  Text _t(String s, double size, Color c, [FontWeight w = FontWeight.w800]) => Text(s,
      maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false, textScaler: TextScaler.noScaling,
      style: TextStyle(fontSize: size, height: 1.15, color: c, fontWeight: w, shadows: _sh));

  Widget _dp(String name, String pic, double s) => Container(
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFD98A)),
      padding: const EdgeInsets.all(1),
      child: ClipOval(child: Avatar(name, pic: pic, size: s - 2, ring: false)));

  Widget _win(bool wide) => Row(children: [
        _dp(it.name, it.pic, 21),
        const SizedBox(width: 4),
        Expanded(child: _Run(child: _t(it.name, 11, Colors.white))),
        const SizedBox(width: 3),
        if (it.won > 0) ...[
          if (wide) _t('Got ', 9.5, const Color(0xFFFFE9C4)),
          Image.asset(it.beans ? 'assets/wg_bean.webp' : 'assets/coin.png', width: 13, height: 13, gaplessPlayback: true),
          const SizedBox(width: 2),
          _t(fmt(it.won), 12.5, const Color(0xFFFFD84A), FontWeight.w900),
        ] else
          _t('WIN', 12.5, const Color(0xFFFFD84A), FontWeight.w900),
      ]);

  Widget _gift() {
    final two = it.to.isNotEmpty && it.note.isEmpty;
    return Row(children: [
      SizedBox(
        width: two ? 31 : 21,
        height: 21,
        child: Stack(children: [
          if (two) Positioned(left: 11, child: _dp(it.to, it.toPic, 20)),
          _dp(it.name, it.pic, 20),
        ]),
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(child: _t(it.name, 9.5, Colors.white)),
            if (two) ...[
              const Icon(Icons.arrow_right_rounded, size: 11, color: Color(0xFFFFB3C4)),
              Flexible(child: _t(it.to, 9.5, const Color(0xFFFFC9D6))),
            ],
          ]),
          it.note.isNotEmpty
              ? _Run(child: _t(it.note, 9, const Color(0xFFFFE08A)))
              : _Whole(_t(it.gift.name, 9.5, const Color(0xFFFFE08A))),
        ]),
      ),
      const SizedBox(width: 2),
      // how many: on the gift itself, so the gift's name has the whole line
      SizedBox(
        width: 25,
        height: 27,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 1, top: 0, child: giftPic(it.gift, 23)),
          if (it.note.isEmpty)
            Positioned(
              left: 0, right: 0, bottom: -1,
              child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomRight, child: _t('x${it.count}', 11, Colors.white, FontWeight.w900)),
            ),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final win = it.game.isNotEmpty;
    return LayoutBuilder(builder: (_, b) {
      final w = b.maxWidth, h = b.maxHeight;
      return Stack(children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: shine,
            // a light runs over the picture, only where the picture is
            builder: (_, child) => ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) {
                final x = -0.3 + 1.9 * shine.value;
                return LinearGradient(
                  begin: const Alignment(-1, -0.3),
                  end: const Alignment(1, 0.3),
                  colors: [const Color(0x00FFF3D0), Color.fromRGBO(255, 243, 208, 0.34 * sin(pi * x.clamp(0.0, 1.0))), const Color(0x00FFF3D0)],
                  stops: [(x - 0.07).clamp(0.0, 1.0), x.clamp(0.0, 1.0), (x + 0.07).clamp(0.0, 1.0)],
                ).createShader(r);
              },
              child: child,
            ),
            child: Image.asset('assets/win_${win ? 'dragon' : 'flowers'}.webp', fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium),
          ),
        ),
        Positioned(
          left: w * (win ? .268 : .238),
          right: w * (win ? .195 : .212),
          top: h * .385,
          bottom: h * (win ? .155 : .09),
          child: win ? _win(w >= 230) : _gift(),
        ),
        // the game's own logo, top middle
        if (win)
          Positioned(
            left: w * .506 - 11,
            top: 0,
            child: Image.asset(gameLogo(it.game), width: 22, height: 22, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => const Icon(Icons.emoji_events_rounded, size: 20, color: Color(0xFFFFD45E))),
          ),
      ]);
    });
  }
}

/// a name that has to be readable: a little smaller when it does not fit, and only a really long one runs
class _Whole extends StatelessWidget {
  final Text text;
  const _Whole(this.text);
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        final p = TextPainter(text: TextSpan(text: text.data, style: DefaultTextStyle.of(context).style.merge(text.style)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
        final w = p.width;
        p.dispose();
        return w * .78 <= b.maxWidth ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: text) : _Run(child: text);
      });
}

/// a text that is too long runs to its end and back, as long as the banner stands
class _Run extends StatefulWidget {
  final Widget child;
  const _Run({required this.child});
  @override
  State<_Run> createState() => _RunState();
}

class _RunState extends State<_Run> {
  final _sc = ScrollController();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _wait(true);
  }

  void _wait(bool on) => _t = Timer(const Duration(milliseconds: 800), () async {
        if (!mounted || !_sc.hasClients) return;
        final m = _sc.position.maxScrollExtent;
        if (m <= 0) return;
        await _sc.animateTo(on ? m : 0, duration: Duration(milliseconds: (m * 22).round().clamp(300, 1600)), curve: Curves.easeInOut);
        if (mounted) _wait(!on);
      });

  @override
  void dispose() {
    _t?.cancel();
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SingleChildScrollView(controller: _sc, scrollDirection: Axis.horizontal, physics: const NeverScrollableScrollPhysics(), child: widget.child);
}
