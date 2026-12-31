// The golden Home look (owner 28 Dec: "the face of the app same like this picture"). Second only; Mehfil keeps its own.
// All art is our own (tools/make_home_look.py). Everything stands still; only the TOP cards turn, one at a time,
// half a second every two seconds, 24 pictures a second (LightLoop) = light on the battery.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'dm.dart' show dmUnread;
import 'lightloop.dart';
import 'state.dart';
import 'toplist.dart';
import 'ui.dart';

const kHomeInk = Color(0xFF2A1A10);

/// golden round button in the Home header (my room, search)
class HomeGoldButton extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const HomeGoldButton(this.icon, this.tip, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE39A), Color(0xFFF7A92C), Color(0xFFE07A10)]),
                border: Border.all(color: const Color(0xFFFFF0BE), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x66A04A00), blurRadius: 5, offset: Offset(0, 2))],
              ),
              child: Icon(icon, color: Colors.white, size: 23, shadows: const [Shadow(color: Color(0x99904000), blurRadius: 3, offset: Offset(0, 1))]),
            ),
          ),
        ),
      );
}

/// the golden frame lying over the banner
class HomeBannerFrame extends StatelessWidget {
  final Widget child;
  const HomeBannerFrame({super.key, required this.child});
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1080 / 270,
        child: LayoutBuilder(
          builder: (_, b) => Stack(fit: StackFit.expand, children: [
            Padding(
              padding: EdgeInsets.fromLTRB(b.maxWidth * .02, b.maxHeight * .085, b.maxWidth * .02, b.maxHeight * .08),
              child: ClipRRect(borderRadius: BorderRadius.circular(b.maxWidth * .03), child: child),
            ),
            IgnorePointer(child: Image.asset('assets/home_banner_frame.webp', fit: BoxFit.fill, gaplessPlayback: true)),
          ]),
        ),
      );
}

/// the small silver button with the flame (room heat)
class HomeFirePill extends StatelessWidget {
  final int n;
  const HomeFirePill(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(7, 2, 10, 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD9D4D2), Color(0xFFA39C99), Color(0xFFBDB6B3)]),
          border: Border.all(color: Colors.white, width: 1.4),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 3, offset: Offset(0, 1.5))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ShaderMask(
            shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFFE04A), Color(0xFFFF4A12)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
                .createShader(r),
            child: const Icon(Icons.local_fire_department_rounded, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 3),
          Text('$n',
              style: const TextStyle(
                  color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800, shadows: [Shadow(color: Color(0x88000000), blurRadius: 2)])),
        ]),
      );
}

/// cream card of one room on Home, a pale crown behind, now and then a popper or balloons on its edge
class HomeRoomCard extends StatelessWidget {
  final Widget child;
  final String id, frame;
  const HomeRoomCard({super.key, required this.child, required this.id, required this.frame});
  @override
  Widget build(BuildContext context) {
    final blue = frame == 'crystal';
    final deco = id.hashCode % 5; // the same room always looks the same
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          left: 22, // the picture frame stands out on the left
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                  colors: blue ? const [Color(0xFFE4F2FF), Color(0xFFC3DFFF)] : const [Color(0xFFFFFBF4), Color(0xFFFFF1DC)]),
              border: Border.all(color: blue ? const Color(0xFFD8ECFF) : const Color(0xFFFFE9C6)),
              boxShadow: const [BoxShadow(color: Color(0x26C07020), blurRadius: 7, offset: Offset(0, 3))],
            ),
          ),
        ),
        Positioned(
          right: 22,
          top: 14,
          height: 62,
          child: IgnorePointer(
            child: Image.asset('assets/home_crown.png',
                opacity: AlwaysStoppedAnimation(blue ? .16 : .12), color: blue ? const Color(0xFF3E8CF0) : null, colorBlendMode: blue ? BlendMode.srcIn : null),
          ),
        ),
        child,
        if (deco == 1 || deco == 3)
          Positioned(right: deco == 1 ? 92 : 44, top: -15, child: IgnorePointer(child: Image.asset('assets/home_popper.png', width: 30))),
        if (deco == 2) Positioned(right: 30, top: -14, child: IgnorePointer(child: Image.asset('assets/home_balloons.png', width: 32))),
      ]),
    );
  }
}

/// a clear 3D water bubble with a golden thing inside (owner 28 Dec: no bar, only the buttons, like water bubbles)
class HomeBubble extends StatelessWidget {
  static const size = 52.0; // six of them fit on a phone 320 wide
  final String art;
  final bool on; // the chosen one is a golden bubble
  const HomeBubble(this.art, {super.key, this.on = false});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          Image.asset(on ? 'assets/home_bubble_on.webp' : 'assets/home_bubble.webp', width: size, height: size, gaplessPlayback: true),
          Image.asset('assets/home_nav_$art.png', width: on ? 32 : 29, height: on ? 32 : 29, gaplessPlayback: true),
          Image.asset('assets/home_bubble_shine.webp', width: size, height: size, gaplessPlayback: true),
        ]),
      );
}

/// one place of the bottom row; Chat carries the number of unread messages
class HomeNavIcon extends StatefulWidget {
  final int i;
  final bool on;
  const HomeNavIcon(this.i, this.on, {super.key});
  @override
  State<HomeNavIcon> createState() => _HomeNavIconState();
}

class _HomeNavIconState extends State<HomeNavIcon> {
  int get i => widget.i;
  bool get on => widget.on;
  // kept, so a redraw does not ask the server again; a new one only for another ID
  Stream<int>? _mail;
  String _for = '';
  Stream<int>? _unread() {
    if (Cloud.user == null || Me.shownId.isEmpty) return null;
    if (_mail == null || _for != Me.shownId) {
      _for = Me.shownId;
      _mail = dmUnread();
    }
    return _mail;
  }

  @override
  Widget build(BuildContext context) {
    final icon = HomeBubble(const ['home', 'live', 'games', 'msg', 'me'][i], on: on);
    if (i != 3) return icon;
    return StreamBuilder<int>(
      stream: _unread(),
      builder: (_, s) => Stack(clipBehavior: Clip.none, children: [
        icon,
        if ((s.data ?? 0) > 0)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFFF2F62), borderRadius: BorderRadius.circular(9)),
              child: Text(s.data! > 99 ? '99+' : '${s.data}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, height: 1.1)),
            ),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ Charm / CP / Family

class _Look {
  final String board, art, title;
  final List<List<double>> holes; // x, y (parts of width, height), diameter (part of width)
  final double ribbon; // y of the ribbon
  final Color shade; // behind the letters
  const _Look(this.board, this.art, this.title, this.holes, this.ribbon, this.shade);
}

const _looks = [
  _Look('charm', 'charm', 'Charm', [[.501, .597, .375]], .845, Color(0xFF6A2A00)),
  _Look('cp2', 'cp', 'CP', [[.292, .552, .285], [.709, .552, .285]], .832, Color(0xFF9C0F55)),
  _Look('family', 'family', 'Family', [[.501, .577, .325]], .826, Color(0xFF6A2A00)),
];

/// the first three of a board, biggest first
List<Map<String, dynamic>> topThree(Map<String, dynamic>? doc) => ranked(doc).take(3).toList();

/// Charm, CP and Family side by side; each turns by itself: TOP 1, TOP 2, TOP 3 with the real people of the app.
class HomeTops extends StatefulWidget {
  const HomeTops({super.key});
  @override
  State<HomeTops> createState() => _HomeTopsState();
}

class _HomeTopsState extends State<HomeTops> with SingleTickerProviderStateMixin {
  // stays when Home is built again, so the pictures are there at once
  static final _top = <String, List<Map<String, dynamic>>>{};
  final _subs = <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
  final _at = [0, 0, 0], _was = [0, 0, 0];
  int _beat = 0, _turning = -1; // the card that turns now
  Timer? _t, _end;
  late final AnimationController _a = LightLoop(vsync: this, duration: const Duration(milliseconds: 480));

  @override
  void initState() {
    super.initState();
    _listen();
    // one card at a time: each of the three turns every 6 s
    _t = Timer.periodic(const Duration(seconds: 2), (_) => _next());
  }

  void _listen() {
    if (Cloud.user == null) return;
    for (final l in _looks) {
      _subs[l.board] ??= Cloud.db.collection('tops').doc(l.board).snapshots().listen((s) {
        if (!mounted) return;
        setState(() => _top[l.board] = topThree(s.data()));
      }, onError: (_) {
        _subs.remove(l.board)?.cancel(); // tried again on a later beat
      });
    }
  }

  void _next() {
    if (!mounted || !_awake) return; // another tab or a room is in front: stand still
    _beat++;
    if (_subs.length < _looks.length && _beat % 6 == 0) _listen();
    final k = _beat % 3;
    final have = (_top[_looks[k].board] ?? const []).length;
    final n = HomeTopCard.places(k, have);
    if (have == 0 || n < 2) return;
    setState(() {
      _was[k] = _at[k];
      _at[k] = (_at[k] + 1) % n;
      _turning = k;
    });
    _a.repeat();
    _end = Timer(const Duration(milliseconds: 440), () {
      _a.stop();
      if (mounted) setState(() => _turning = -1);
    });
  }

  bool _awake = true;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _awake = TickerMode.of(context);
  }

  @override
  void dispose() {
    _t?.cancel();
    _end?.cancel();
    _a.dispose();
    for (final s in _subs.values) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var k = 0; k < _looks.length; k++) ...[
          if (k > 0) const SizedBox(width: 5),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TopListPage(k))),
              child: HomeTopCard(k, _top[_looks[k].board] ?? const [], _at[k], was: _was[k], turn: _turning == k ? _a : null),
            ),
          ),
        ],
      ]);
}

class HomeTopCard extends StatelessWidget {
  final int kind; // 0 Charm, 1 CP, 2 Family
  final List<Map<String, dynamic>> top;
  final int at, was; // the place in the middle now, and before this turn
  final Animation<double>? turn; // only while it turns
  const HomeTopCard(this.kind, this.top, this.at, {super.key, this.was = 0, this.turn});

  /// Charm and Family always show TOP 1, 2 and 3, also while the board has fewer; a couple's card turns only through real couples
  static int places(int kind, int have) => kind == 1 ? have : 3;

  /// a place nobody has won yet
  Widget _free(double d) => Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
            shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xFF9A2418), Color(0xFF4A0A08)])),
        child: Icon(kind == 2 ? Icons.shield_outlined : Icons.person_outline, size: d * .56, color: const Color(0xFFFFDC70)),
      );

  Widget _face(int rank, int side, double d) {
    if (kind != 1 && rank >= top.length) return _free(d);
    var name = '', pic = '';
    if (rank < top.length) {
      final m = top[rank];
      name = (m['name'] ?? '').toString();
      pic = ((side == 0 ? m['pic'] : m['pic2']) ?? '').toString();
      if (kind == 1) {
        final two = name.split(' & ');
        name = two.length > side ? two[side] : '';
      }
    }
    return Avatar(name, pic: pic, size: d, ring: false);
  }

  /// while turning, the old picture closes and then the new one opens, like a coin: never two people in one frame
  /// (owner 31 Dec: the new one growing over the old one looked like two pictures on top of each other)
  Widget _turn(Widget now, Widget old) => turn == null
      ? now
      : AnimatedBuilder(
          animation: turn!,
          child: now,
          builder: (_, c) {
            final v = (turn!.value * 1.1).clamp(0.0, 1.0);
            return Transform.scale(scaleX: v < .5 ? 1 - v * 2 : v * 2 - 1, scaleY: 1, child: v < .5 ? old : c);
          },
        );

  Widget _title(String s, double w, Color? c, List<Shadow>? shadows) => SizedBox(
        width: double.infinity,
        child: Text(s,
            textAlign: TextAlign.center,
            textScaler: TextScaler.noScaling,
            style: TextStyle(color: c ?? const Color(0xFFFFDC70), fontSize: w * .125, height: 1.15, fontWeight: FontWeight.w900, shadows: shadows)),
      );

  @override
  Widget build(BuildContext context) {
    final l = _looks[kind];
    return RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 372 / 334,
        child: LayoutBuilder(builder: (_, b) {
          final w = b.maxWidth, h = b.maxHeight;
          final n = places(kind, top.length);
          final at = n == 0 ? 0 : this.at % n; // the board can get shorter
          final was = n == 0 ? 0 : this.was % n;
          final small = w * .2;
          return Stack(children: [
            for (var i = 0; i < l.holes.length; i++)
              Positioned(
                left: w * l.holes[i][0] - w * l.holes[i][2] / 2,
                top: h * l.holes[i][1] - w * l.holes[i][2] / 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, color: l.shade), // behind the turning picture
                  child: _turn(_face(at, i, w * l.holes[i][2]), _face(was, i, w * l.holes[i][2])),
                ),
              ),
            Positioned.fill(child: Image.asset('assets/home_card_${l.art}.webp', fit: BoxFit.fill, gaplessPlayback: true)),
            // the two others wait at the sides (a couple has no room for them)
            if (kind != 1)
              for (var i = 1; i < n; i++)
                Positioned(
                  left: (i == 1 ? w * .195 : w * .805) - small / 2,
                  top: h * .7 - small / 2,
                  child: Container(
                    padding: const EdgeInsets.all(1.6),
                    decoration: const BoxDecoration(
                        shape: BoxShape.circle, gradient: goldGrad, boxShadow: [BoxShadow(color: Color(0x88000000), blurRadius: 3)]),
                    child: _turn(_face((at + i) % n, 0, small - 3.2), _face((was + i) % n, 0, small - 3.2)),
                  ),
                ),
            Positioned(
              left: 0,
              right: 0,
              top: h * .1,
              child: Stack(children: [
                _title(l.title, w, null, [Shadow(color: l.shade, offset: const Offset(0, 1.2), blurRadius: 2), Shadow(color: l.shade, blurRadius: 4)]),
                ShaderMask(
                  shaderCallback: (r) => const LinearGradient(
                          begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFBE0), Color(0xFFFFDC70), Color(0xFFFFB02E)])
                      .createShader(r),
                  child: _title(l.title, w, Colors.white, null),
                ),
              ]),
            ),
            Positioned(
              left: w * .3,
              right: w * .3,
              top: h * l.ribbon - w * .055,
              child: Text('TOP ${at + 1}',
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                      color: const Color(0xFFFFF8DC),
                      fontSize: w * .09,
                      height: 1.2,
                      fontWeight: FontWeight.w900,
                      shadows: [for (final o in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) Shadow(color: l.shade, offset: o, blurRadius: 1.5)])),
            ),
          ]);
        }),
      ),
    );
  }
}
