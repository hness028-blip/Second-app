// Worldwide gifts: big expensive gifts (rocket, lion, yacht, crown, supercar...) are announced to
// EVERYONE in the app with a banner flying across the top of the screen; tap it to join that room.
import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'lightloop.dart' show appHidden;
import 'updater.dart';
import 'cloud.dart';
import 'fx.dart' show giftByName;
import 'guard.dart' show Guard;
import 'state.dart';
import 'roomfx.dart' show RoomFx;
import 'roomplus.dart' show navKey;
import 'swirlshow.dart' show VideoGiftShow, kWorldGifts;
import 'ui.dart';

const kWorldGiftPrice = 19999; // gifts from this price are worldwide

class WorldGifts {
  static StreamSubscription? _sub;
  static bool _first = true;
  static final _seen = <String>{};
  static final _queue = <Map<String, dynamic>>[];
  static bool _showing = false;
  static void Function(String roomId)? openRoom;
  // set by the open room: worldwide gifts go into its one strip above the mics (no second banner on top)
  static bool Function(Map<String, dynamic> d)? toStrip;

  /// owner 28 Dec: the kWorldGifts play over the whole screen of everybody who has the app open, in every room,
  /// wherever they are sent. Touches go through. The room it was sent in plays it by itself. Several = one after another.
  static bool _bigOn = false;
  static final _big = <(Gift, DateTime)>[];
  static void _wholeScreen(Map<String, dynamic> d) {
    final g = giftByName((d['gift'] ?? '').toString());
    if (appHidden || !kWorldGifts.contains(g.pic) || _big.length >= 4 || (d['roomId'] ?? '').toString() == (Updater.inRoom)) return;
    _big.add((g, DateTime.now()));
    _nextBig();
  }

  static void _nextBig() {
    if (_bigOn || _big.isEmpty) return;
    final ov = navKey.currentState?.overlay;
    if (ov == null || appHidden || !RoomFx.on('aWorld')) return _big.clear();
    final (g, at) = _big.removeAt(0);
    // behind others for so long: not a minute after it was played (its banner has told it already)
    if (DateTime.now().difference(at).inSeconds > 20) return _nextBig();
    _bigOn = true;
    late OverlayEntry e;
    e = OverlayEntry(builder: (_) => Positioned.fill(child: VideoGiftShow(gift: g, onDone: () {
          e.remove();
          _bigOn = false;
          _nextBig();
        })));
    ov.insert(e);
  }

  static void start() {
    if (_sub != null) return;
    try {
      _sub = Cloud.db.collection('world').orderBy('at', descending: true).limit(3).snapshots().listen((q) {
        if (_first) {
          _first = false; // don't replay old ones when the app opens
          return;
        }
        for (final ch in q.docChanges) {
          final d = ch.doc.data();
          if (ch.type != DocumentChangeType.added || d == null || !Guard.justNow(d['at']) || !_seen.add(ch.doc.id)) continue;
          _wholeScreen(d);
          _queue.add(d);
        }
        _next();
      }, onError: (_) {});
    } catch (_) {}
  }

  static Future<void> send(
      {required String from, required String gift, required String pic, required int count, required String to, required String roomId, required String roomTitle}) async {
    if (Me.hidden) return; // hidden owner: no worldwide banner
    try {
      await Cloud.db.collection('world').add({
        'from': from,
        'fromPic': Me.pic, // sender's DP for the round hole of the banner
        'gift': gift,
        'pic': pic,
        'count': count,
        'to': to,
        'roomId': roomId,
        'room': roomTitle,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  static void _next() {
    if (_showing || _queue.isEmpty) return;
    final ov = navKey.currentState?.overlay;
    if (ov == null) return;
    final d = _queue.removeAt(0);
    if (toStrip?.call(d) == true) {
      _next();
      return;
    }
    if (!RoomFx.on('fWorld')) return _queue.clear();
    _showing = true;
    // worldwide = only the banner at the top (the full-screen rocket plays inside the room)
    late OverlayEntry e;
    e = OverlayEntry(
      builder: (_) => _WorldBanner(
        d: d,
        onTap: () {
          final id = (d['roomId'] ?? '').toString();
          if (id.isNotEmpty) openRoom?.call(id);
        },
        onDone: () {
          e.remove();
          _showing = false;
          _next();
        },
      ),
    );
    ov.insert(e);
  }
}

class _WorldBanner extends StatefulWidget {
  final Map<String, dynamic> d;
  final VoidCallback onTap, onDone;
  const _WorldBanner({required this.d, required this.onTap, required this.onDone});
  @override
  State<_WorldBanner> createState() => _WorldBannerState();
}

class _WorldBannerState extends State<_WorldBanner> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(seconds: 8))
    ..forward().whenComplete(() => widget.onDone());

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final d0 = widget.d;
    final d = d0;
    final pic = (d['pic'] ?? '').toString();
    final to = (d['to'] ?? '').toString();
    final text = '${d['from'] ?? ''} sent ${d['gift'] ?? ''} x${d['count'] ?? 1}${to.isEmpty ? '' : ' to $to'}'
        '${(d['room'] ?? '').toString().isEmpty ? '' : '  in ${d['room']}'}';
    // his blue-and-gold strip: sender's DP in the round hole, the gift on the ribbon, tap to join
    final bw = w * 0.98;
    final bh = bw * 100 / 720;
    final hd = bw * 0.087 * 1.1;
    return Positioned(
      top: MediaQuery.of(context).padding.top + 52,
      left: 0,
      right: 0,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          // flies in from the right, waits in the middle, flies out to the left
          final v = a.value;
          final x = v < 0.12 ? (1 - v / 0.12) * w : (v > 0.88 ? -(v - 0.88) / 0.12 * w : 0.0);
          return Transform.translate(offset: Offset(x, 0), child: child);
        },
        child: Center(
          child: GestureDetector(
            onTap: widget.onTap,
            child: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: bw,
                height: bh,
                child: Stack(children: [
                  Positioned(
                    left: bw * 0.0926 - hd / 2,
                    top: bh * 0.5 - hd / 2,
                    child: ClipOval(child: Avatar((d0['from'] ?? '?').toString(), pic: (d0['fromPic'] ?? '').toString(), size: hd, ring: false)),
                  ),
                  Positioned.fill(child: ClipRRect(borderRadius: BorderRadius.circular(bh * 0.45), child: Image.asset('assets/win_strip.webp', fit: BoxFit.fill, gaplessPlayback: true))),
                  // the gift on the blue ribbon, with who sent it to whom
                  Positioned(
                    left: bw * 0.58,
                    right: bw * 0.07,
                    top: bh * 0.12,
                    bottom: bh * 0.12,
                    child: Row(children: [
                      if (pic.isNotEmpty) Image.asset(pic, height: bh * 0.62, errorBuilder: (_, __, ___) => const SizedBox()),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: bh * 0.17,
                                height: 1.15,
                                shadows: const [Shadow(color: Colors.black, blurRadius: 3)])),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen rocket launch: rises from the bottom with fire, smoke and coloured sparks, shakes a
/// little at take-off, crosses the whole screen and leaves a glowing trail.
class RocketLaunch extends StatefulWidget {
  final VoidCallback onDone;
  const RocketLaunch({super.key, required this.onDone});
  @override
  State<RocketLaunch> createState() => _RocketLaunchState();
}

class _RocketLaunchState extends State<RocketLaunch> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))
    ..forward().whenComplete(() => widget.onDone());
  final rnd = List.generate(40, (i) => (i * 7919 % 97) / 97.0);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.of(context).size;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final t = a.value;
          // 0-0.18 ignition on the ground (shake), then it accelerates up and off the top
          final lift = t < 0.18 ? 0.0 : Curves.easeInCubic.transform(((t - 0.18) / 0.82).clamp(0.0, 1.0));
          final shake = t < 0.18 ? sin(t * 160) * 4 : 0.0;
          final rw = sz.width * 0.55;
          final x = sz.width / 2 - rw / 2 + shake + sin(lift * pi) * sz.width * 0.08;
          final y = sz.height - rw * 0.9 - lift * (sz.height + rw * 1.4);
          final fade = t > 0.92 ? (1 - (t - 0.92) / 0.08) : 1.0;
          return Opacity(
            opacity: fade.clamp(0.0, 1.0),
            child: Stack(children: [
              // screen glow at ignition
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, 1),
                      radius: 1.2,
                      colors: [const Color(0xFFFF8A00).withValues(alpha: 0.35 * (1 - lift)), Colors.transparent],
                    ),
                  ),
                ),
              ),
              // coloured sparks + smoke trail behind the rocket
              for (var i = 0; i < rnd.length; i++)
                () {
                  final k = (lift - i * 0.012).clamp(0.0, 1.0);
                  final py = sz.height - rw * 0.3 - k * (sz.height + rw * 1.4) + rw * 0.85;
                  final px = sz.width / 2 + (rnd[i] - 0.5) * rw * 0.5 * (1 + i / 20);
                  final c = [const Color(0xFFFFD45E), const Color(0xFFFF4FA3), const Color(0xFF4FC3FF), const Color(0xFFB57BFF), const Color(0xFF7CFF3A)][i % 5];
                  final s = 6.0 + rnd[i] * 10;
                  return Positioned(
                    left: px - s / 2,
                    top: py + i * 6,
                    child: Opacity(
                      opacity: (t < 0.1 ? t * 10 : 1.0) * (1 - i / rnd.length),
                      child: Container(
                        width: s,
                        height: s,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [BoxShadow(color: c, blurRadius: 8)]),
                      ),
                    ),
                  );
                }(),
              // flame
              Positioned(
                left: x + rw * 0.36,
                top: y + rw * 0.78,
                child: Container(
                  width: rw * 0.28,
                  height: rw * (0.5 + 0.15 * sin(t * 60).abs()),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(rw)),
                    gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFFFFFF), Color(0xFFFFD45E), Color(0xFFFF6A00), Color(0x00FF2A00)]),
                    boxShadow: const [BoxShadow(color: Color(0xAAFF8A00), blurRadius: 24)],
                  ),
                ),
              ),
              Positioned(
                left: x,
                top: y,
                width: rw,
                height: rw,
                child: Image.asset('assets/menu_rocket.webp', fit: BoxFit.contain, gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => Image.asset('assets/gift_rocket.png', fit: BoxFit.contain)),
              ),
            ]),
          );
        },
      ),
    );
  }
}
