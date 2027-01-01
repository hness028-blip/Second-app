// The golden Home look (owner 28 Dec: "the face of the app same like this picture"). Second only; Mehfil keeps its own.
// All art is our own (tools/make_home_look.py). Everything stands still; only the TOP cards turn, one at a time,
// half a second every two seconds, 24 pictures a second (LightLoop) = light on the battery.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'famcontrol.dart' show FamCut;
import 'cloud.dart';
import 'dm.dart' show dmUnread;
import 'lightloop.dart';
import 'newyear.dart';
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
                gradient: NewYear.on ? NewYear.btn : const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE39A), Color(0xFFF7A92C), Color(0xFFE07A10)]),
                border: Border.all(color: NewYear.on ? Colors.white : const Color(0xFFFFF0BE), width: 2),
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

/// New Year: "Hello 2027" and the banner of every day take turns, every 6 s; a finger can slide them too
class HomeSlides extends StatefulWidget {
  final List<Widget> more;
  const HomeSlides(this.more, {super.key});
  @override
  State<HomeSlides> createState() => _HomeSlidesState();
}

class _HomeSlidesState extends State<HomeSlides> {
  final _c = PageController();
  Timer? _t;
  int _at = 0;
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_awake || !_c.hasClients || _c.position.isScrollingNotifier.value) return;
      _c.animateToPage((_at + 1) % (widget.more.length + 1), duration: const Duration(milliseconds: 420), curve: Curves.easeInOut);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _awake = TickerMode.of(context);
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 390 / 100,
        child: DecoratedBox(
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              gradient: NewYear.metal(1),
              boxShadow: const [BoxShadow(color: Color(0x50000000), blurRadius: 8, offset: Offset(0, 4))]),
          child: Padding(
            padding: const EdgeInsets.all(2.5),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10.5),
              child: Stack(children: [
                PageView(controller: _c, onPageChanged: (i) => setState(() => _at = i), children: [
                  Image.asset('assets/ny_ban2027.webp', fit: BoxFit.cover, gaplessPlayback: true),
                  ...widget.more,
                ]),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 5,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i <= widget.more.length; i++)
                      Container(
                          width: i == _at ? 12 : 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: i == _at ? Colors.white : const Color(0x99FFFFFF))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// the small grey pill with the flame (room heat)
class HomeFirePill extends StatelessWidget {
  final int n;
  const HomeFirePill(this.n, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(4, 1, 6, 1),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: const Color(0x66605C6A)), // small and quiet (owner 1 Jan)
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ShaderMask(
            shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFFC23A), Color(0xFFFF4A12)], begin: Alignment.topCenter, end: Alignment.bottomCenter)
                .createShader(r),
            child: const Icon(Icons.local_fire_department_rounded, size: 12, color: Colors.white),
          ),
          const SizedBox(width: 2),
          Text('$n', style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// cream card of one room on Home, now and then a popper or balloons on its edge
class HomeRoomCard extends StatelessWidget {
  final Widget child;
  final String id, frame;
  final int rank; // 1, 2, 3 on Popular: metal edge and crest
  const HomeRoomCard({super.key, required this.child, required this.id, required this.frame, this.rank = 0});
  @override
  Widget build(BuildContext context) {
    final blue = frame == 'crystal';
    final deco = rank > 0 ? 0 : id.hashCode % 5; // the same room always looks the same
    return Padding(
      padding: EdgeInsets.only(bottom: rank > 0 ? 12 : 9),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          left: 22, // the picture frame stands out on the left
          child: NewYear.on ? NyCard(NyTint.frame(frame), light: true, rank: rank, line: rank > 0 ? 3 : 1.6) : DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                  colors: blue ? const [Color(0xFFE4F2FF), Color(0xFFC3DFFF)] : const [Color(0xFFFFFBF4), Color(0xFFFFF1DC)]),
              border: Border.all(width: rank > 0 ? 2.5 : 1, color: rank > 0 ? const [Color(0xFFE2A32A), Color(0xFFA3B0C2), Color(0xFFBE7A54)][rank - 1] : blue ? const Color(0xFFD8ECFF) : const Color(0xFFFFE9C6)),
              boxShadow: const [BoxShadow(color: Color(0x26C07020), blurRadius: 7, offset: Offset(0, 3))],
            ),
          ),
        ),
        child,
        if (rank > 0) Positioned(right: -7, top: -12, child: IgnorePointer(child: Image.asset('assets/home_crest$rank.webp', width: 56, gaplessPlayback: true))),
        if (deco == 1 || deco == 3)
          Positioned(right: deco == 1 ? 92 : 44, top: -15, child: IgnorePointer(child: Image.asset('assets/home_popper.png', width: 30))),
        if (deco == 2) Positioned(right: 30, top: -14, child: IgnorePointer(child: Image.asset('assets/home_balloons.png', width: 32))),
      ]),
    );
  }
}

/// the bottom bar, "Yaqoot" (picked by the owner, 1 Jan 2027): pearl white with a hair-thin silver edge, the open page in a
/// long ruby button that slides along; no thick rim, no gem, no fireworks, no water bubbles
class HomeBar extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTap;
  const HomeBar(this.tab, this.onTap, {super.key});
  static const names = ['Home', 'Live', 'Games', 'Chat', 'Me'];

  /// drawn 406 x 80, as wide as the phone; not wider on a tablet
  static double width(BuildContext c) => (MediaQuery.of(c).size.width - 6).clamp(0, 460).toDouble();
  static double height(BuildContext c) => width(c) * 80 / 406;

  @override
  Widget build(BuildContext context) {
    final w = width(context), u = w / 406;
    final one = 378 * u / 5.75, wide = one * 1.75; // the open page gets more room, for its name
    double at(int i) => 7 * u + i * one + (i > tab ? wide - one : 0);
    const t = Duration(milliseconds: 240), c = Curves.easeOutCubic;
    return Center(
      heightFactor: 1,
      child: SizedBox(
        width: w,
        height: w * 80 / 406,
        child: Padding(
          padding: EdgeInsets.fromLTRB(7 * u, 4 * u, 7 * u, 10 * u),
          child: Container(
            padding: EdgeInsets.all(1.3 * u),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(33 * u),
              gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Color(0xFFC6CDD9), Color(0xFFA4AEC0), Color(0xFFF7F9FC), Color(0xFFA4AEC0)],
                  stops: [0, .30, .62, .84, 1]),
              boxShadow: [
                BoxShadow(color: const Color(0x572D3A60), blurRadius: 14 * u, spreadRadius: -4 * u, offset: Offset(0, 8 * u)),
                BoxShadow(color: const Color(0x262D3A60), blurRadius: 4 * u, offset: Offset(0, 1.5 * u)),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32 * u),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFF5F7FA), Color(0xFFE6EAF1)], stops: [0, .55, 1]),
              ),
              child: Stack(clipBehavior: Clip.none, children: [
                AnimatedPositioned(duration: t, curve: c, left: at(tab) - 1.3 * u, width: wide, top: 5.7 * u, bottom: 5.7 * u, child: _ruby(u)),
                for (var i = 0; i < 5; i++)
                  AnimatedPositioned(
                    duration: t,
                    curve: c,
                    left: at(i) - 1.3 * u,
                    width: i == tab ? wide : one,
                    top: 0,
                    bottom: 0,
                    child: Semantics(
                      label: names[i],
                      button: true,
                      selected: tab == i,
                      excludeSemantics: true,
                      child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(i),
                          // while the button slides, its place is still narrow
                          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: HomeNavIcon(i, tab == i, u)))),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ruby(double u) => Container(
        padding: EdgeInsets.fromLTRB(1.2 * u, 1.4 * u, 1.2 * u, 1.2 * u),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26 * u),
          // light on the upper edge, deep below
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF9DB0), Color(0xFFDD2A52), Color(0xFF86052A)], stops: [0, .45, 1]),
          boxShadow: [BoxShadow(color: const Color(0x8CA0082E), blurRadius: 10 * u, spreadRadius: -3 * u, offset: Offset(0, 5 * u))],
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25 * u),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2486A), Color(0xFFCF1540), Color(0xFFA30A33)], stops: [0, .5, 1]),
          ),
        ),
      );
}

/// one place of the bottom row; Chat carries the number of unread messages
class HomeNavIcon extends StatefulWidget {
  final int i;
  final bool on;
  final double u; // size of one unit of the bar
  const HomeNavIcon(this.i, this.on, this.u, {super.key});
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
    final u = widget.u;
    final pic = Image.asset('assets/home_ic_${const ['home', 'live', 'games', 'msg', 'me'][i]}_${on ? 'on' : 'off'}.webp', height: (on ? 41 : 33) * u, gaplessPlayback: true);
    final name = Text(HomeBar.names[i],
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(fontSize: (on ? 15.5 : 11.5) * u, height: 1.2, fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? Colors.white : const Color(0xFF4A546E)));
    final icon = on ? Row(mainAxisSize: MainAxisSize.min, children: [pic, SizedBox(width: 5 * u), name]) : Column(mainAxisSize: MainAxisSize.min, children: [pic, name]);
    if (i != 3) return icon;
    return StreamBuilder<int>(
      stream: _unread(),
      builder: (_, s) => Stack(clipBehavior: Clip.none, children: [
        icon,
        if ((s.data ?? 0) > 0)
          Positioned(
            left: (on ? 25 : 21) * u,
            top: -1,
            child: Transform.scale(scale: u.clamp(.7, 1.1).toDouble(), alignment: Alignment.topLeft, child: Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0xFFE8153F), borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1.2)),
              child: Text(s.data! > 99 ? '99+' : '${s.data}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, height: 1.1)),
            )),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ Charm / CP / Family

class _Look {
  final String board, art, title;
  final List<List<double>> spots; // left, top, size of the photo frames, in units of the card (129 x 124)
  final Color shade; // behind the pictures
  const _Look(this.board, this.art, this.title, this.spots, this.shade);
}

const _three = [[31.0, 56.0, 67.0], [-1.0, 71.0, 50.0], [80.0, 71.0, 50.0]]; // the middle, left, right
const _looks = [
  _Look('charm', 'charm', 'Charm', _three, Color(0xFF7A24D8)),
  _Look('cp2', 'cp', 'CP', [[2, 57, 65], [62, 57, 65]], Color(0xFFD81C60)),
  _Look('family', 'family', 'Family', _three, Color(0xFF1C62E0)),
];

/// the first three of a board, biggest first
List<Map<String, dynamic>> topThree(Map<String, dynamic>? doc, {bool family = false}) => (family ? FamCut.rows(ranked(doc)) : ranked(doc)).take(3).toList();

/// Charm, CP and Family side by side, with the real people of the app. Owner 1 Jan: in Charm (and Family) everybody stays on
/// the own place, TOP 1 in the middle, 2 left, 3 right; only the CP card turns by itself: TOP 1, TOP 2, TOP 3.
class HomeTops extends StatefulWidget {
  const HomeTops({super.key});
  @override
  State<HomeTops> createState() => _HomeTopsState();
}

class _HomeTopsState extends State<HomeTops> with SingleTickerProviderStateMixin {
  // stays when Home is built again, so the pictures are there at once
  static final _top = <String, List<Map<String, dynamic>>>{};
  final _subs = <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
  int _at = 0, _was = 0, _beat = 0; // the couple shown now, and before this turn
  bool _turning = false;
  Timer? _t, _end;
  late final AnimationController _a = LightLoop(vsync: this, duration: const Duration(milliseconds: 480));

  @override
  void initState() {
    super.initState();
    _a; // made now, not first while the page closes
    _listen();
    _t = Timer.periodic(const Duration(seconds: 4), (_) => _next());
  }

  void _listen() {
    if (Cloud.user == null) return;
    for (final l in _looks) {
      _subs[l.board] ??= boardNow(l.board).listen((s) {
        if (!mounted) return;
        setState(() => _top[l.board] = topThree(s.data(), family: l.board == 'family'));
      }, onError: (_) {
        _subs.remove(l.board)?.cancel(); // tried again on a later beat
      });
    }
  }

  void _next() {
    if (!mounted || !_awake) return; // another tab or a room is in front: stand still
    _beat++;
    if (_subs.length < _looks.length && _beat % 3 == 0) _listen();
    final n = (_top['cp2'] ?? const []).length;
    if (n < 2) return;
    setState(() {
      _was = _at % n; // the board can get shorter
      _at = (_was + 1) % n;
      _turning = true;
    });
    _a.repeat();
    _end = Timer(const Duration(milliseconds: 440), () {
      _a.stop();
      if (mounted) setState(() => _turning = false);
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
              child: HomeTopCard(k, _top[_looks[k].board] ?? const [], k == 1 ? _at : 0, was: k == 1 ? _was : 0, turn: k == 1 && _turning ? _a : null),
            ),
          ),
        ],
      ]);
}

class HomeTopCard extends StatelessWidget {
  final int kind; // 0 Charm, 1 CP, 2 Family
  final List<Map<String, dynamic>> top;
  final int at, was; // CP: the couple shown now, and before this turn
  final Animation<double>? turn; // only while it turns
  const HomeTopCard(this.kind, this.top, this.at, {super.key, this.was = 0, this.turn});

  /// Charm and Family always show TOP 1, 2 and 3, each on its own place, also while the board has fewer; the CP card turns only
  /// through real couples
  static int places(int kind, int have) => kind == 1 ? have : 3;

  /// a place nobody has won yet
  Widget _free(double d) => Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
            shape: BoxShape.circle, gradient: RadialGradient(center: Alignment(-.4, -.5), colors: [Color(0x99FFFFFF), Color(0x22FFFFFF)])),
        child: Icon(kind == 2 ? Icons.shield_outlined : Icons.person_outline, size: d * .6, color: Colors.white),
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
  /// [flat]: only changes at the same moment (the 'Top2' of a couple never stands over the couple before)
  Widget _turn(Widget now, Widget old, {bool flat = false}) => turn == null
      ? now
      : AnimatedBuilder(
          animation: turn!,
          child: now,
          builder: (_, c) {
            final v = (turn!.value * 1.1).clamp(0.0, 1.0);
            if (flat) return v < .5 ? old : c!;
            return Transform.scale(scaleX: v < .5 ? 1 - v * 2 : v * 2 - 1, scaleY: 1, child: v < .5 ? old : c);
          },
        );

  Widget _title(_Look l, double u, int place) => Text.rich(
      TextSpan(text: l.title, children: [
        if (place >= 0) TextSpan(text: '\nTop${place + 1}', style: TextStyle(fontSize: 9 * u, color: const Color(0xFFFFEDB0))),
      ]),
      textScaler: TextScaler.noScaling,
      style: TextStyle(color: Colors.white, fontSize: 15.5 * u, height: 1.1, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Color(0xAA000000), blurRadius: 3, offset: Offset(0, 1))]));

  @override
  Widget build(BuildContext context) {
    final l = _looks[kind];
    return RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 129 / 124,
        child: LayoutBuilder(builder: (_, b) {
          final u = b.maxWidth / 129;
          final n = places(kind, top.length);
          final at = n == 0 ? 0 : this.at % n; // the board can get shorter
          final was = n == 0 ? 0 : this.was % n;
          return Stack(clipBehavior: Clip.none, children: [
            // the jewel stands out of the card at the top right
            Positioned(left: 0, top: 0, width: 138 * u, height: 124 * u, child: Image.asset('assets/home_card_${l.art}.webp', fit: BoxFit.fill, gaplessPlayback: true)),
            Positioned(
              left: 11 * u,
              top: 35 * u,
              child: _turn(_title(l, u, kind == 1 && n > 0 ? at : -1), _title(l, u, kind == 1 && n > 0 ? was : -1), flat: true),
            ),
            // Charm and Family: TOP 1 large in the middle, 2 left, 3 right, always; CP: the two of a couple
            for (final i in kind == 1 ? const [0, 1] : const [1, 2, 0])
              Positioned(
                left: l.spots[i][0] * u,
                top: l.spots[i][1] * u,
                width: l.spots[i][2] * u,
                height: l.spots[i][2] * u,
                child: _spot(l, i, l.spots[i][2] * u, kind == 1 ? at : i, kind == 1 ? was : i),
              ),
          ]);
        }),
      ),
    );
  }

  /// a person in the ornate frame, with the place on its ribbon
  Widget _spot(_Look l, int i, double s, int now, int old) {
    final d = s * .52, side = kind == 1 ? i : 0;
    return Stack(children: [
      Positioned(
        left: s * .5 - d / 2,
        top: s * .477 - d / 2,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, color: l.shade), // behind the turning picture
          child: _turn(_face(now, side, d), _face(old, side, d)),
        ),
      ),
      Positioned.fill(child: Image.asset('assets/home_ph_${l.art}.webp', gaplessPlayback: true)),
      if (kind != 1)
        Positioned(
          left: 0,
          right: 0,
          top: s * .725,
          height: s * .17,
          child: Center(
              child: Text('Top${now + 1}',
                  textScaler: TextScaler.noScaling, style: TextStyle(color: const Color(0xFF4A1A00), fontSize: s * .12, height: 1, fontWeight: FontWeight.w900))),
        ),
    ]);
  }
}
