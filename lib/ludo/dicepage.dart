// AFFI Ludo: the dice collection. Basic and Craft; a dice opens when its six sides came out of boxes.
import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';
import 'dice.dart';
import 'home.dart';
import 'play.dart' show LudoDialog;
import 'sfx.dart';
import 'skins.dart';
import 'wallet.dart';

/// opens the box when it is full, else says how many are missing
void openKillBox(BuildContext context) {
  if (!LM.boxReady) {
    final d = LM.nextDice, k = LM.boxNeed - LM.stat('kc');
    return ludoSay(context, d == null ? 'Kill $k more tokens for the next box' : 'Kill $k more tokens in Ludo: the box brings a side of the ${d.name} dice');
  }
  final got = LM.openBox(Random.secure());
  Sfx.play('open');
  showGeneralDialog(
    context: context,
    barrierColor: const Color(0xCC050818),
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, __, ___) => _BoxOpen(got),
  );
}

class _BoxOpen extends StatefulWidget {
  const _BoxOpen(this.got);
  final (int, Skin1?, int, int) got;
  @override
  State<_BoxOpen> createState() => _BoxOpenState();
}

class _BoxOpenState extends State<_BoxOpen> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (coins, d, n, gems) = widget.got;
    final done = d != null && n >= LM.kFaces;
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final v = a.value;
          final shake = v < .35 ? sin(v * 90) * 9 * (v / .35) : 0.0;
          final fly = Curves.easeOutBack.transform(((v - .35) / .35).clamp(0.0, 1.0));
          final show = ((v - .62) / .25).clamp(0.0, 1.0);
          return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              height: 330,
              child: Stack(alignment: Alignment.center, children: [
                if (v > .35) Transform.rotate(angle: v * 1.4, child: Opacity(opacity: fly.clamp(0.0, 1.0) * .85, child: CustomPaint(size: const Size(320, 320), painter: RaysP()))),
                Positioned(bottom: 0, child: Transform.translate(offset: Offset(shake, 0), child: Transform.scale(scale: v < .35 ? 1 + v * .3 : 1.1, child: Image.asset('assets/ludo/chest_big.webp', width: 230)))),
                if (d != null && v > .35)
                  Transform.translate(
                    offset: Offset(0, 70 - 120 * fly),
                    child: Transform.rotate(angle: (1 - fly) * 6, child: Transform.scale(scale: fly * (done ? 1.25 : 1), child: done ? DieCube(d, size: 140, glow: true) : DieFace(n, d, size: 120))),
                  ),
              ]),
            ),
            Opacity(
              opacity: show,
              child: Column(children: [
                if (d != null) GT(done ? '${d.name} is yours!' : d.name, size: 30),
                if (d != null) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: FaceDots(n)),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  coinIcon(28), const SizedBox(width: 6), GT('+${short(coins)}', size: 24), //
                  if (gems > 0) ...[const SizedBox(width: 22), gemIcon(28), const SizedBox(width: 6), GT('+$gems', size: 24)],
                ]),
                const SizedBox(height: 20),
                Btn3(
                  pad: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
                  onTap: () {
                    if (done) LM.wear('dice', d.id);
                    Navigator.pop(context);
                  },
                  child: GT.white(done ? 'Use it' : 'OK', size: 23, edge: const Color(0xFF14480A)),
                ),
              ]),
            ),
          ]);
        },
      ),
    );
  }
}

class RaysP extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = z.width / 2;
    for (var i = 0; i < 14; i++) {
      final a = i * pi / 7;
      final p = Path()..addPolygon([o, o + Offset(cos(a) * r, sin(a) * r), o + Offset(cos(a + .2) * r, sin(a + .2) * r)], true);
      c.drawPath(p, Paint()..shader = const RadialGradient(colors: [Color(0xCCFFE57F), Color(0x00FFE57F)]).createShader(Rect.fromCircle(center: o, radius: r)));
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// six small squares: how many sides are there
class FaceDots extends StatelessWidget {
  const FaceDots(this.n, {super.key, this.size = 16});
  final int n;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < LM.kFaces; i++)
          Container(
            width: size,
            height: size,
            margin: EdgeInsets.symmetric(horizontal: size * .12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * .28),
              gradient: i < n ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF1A8), Color(0xFFFF9D1E)]) : null,
              color: i < n ? null : const Color(0x66000000),
              border: Border.all(color: i < n ? Colors.white : Colors.white30, width: size * .08),
            ),
          ),
      ]);
}

class DicePage extends StatefulWidget {
  const DicePage({super.key, this.part});
  final String? part;
  @override
  State<DicePage> createState() => _DicePageState();
}

class _DicePageState extends State<DicePage> {
  late Skin1 pick = diceOf('emperor'); // the best one on top, so that everybody sees it (owner 27 Dec)
  late String part = widget.part ?? 'basic';

  @override
  Widget build(BuildContext context) {
    final l = [for (final d in kDice) if (d.kind == part) d];
    final mine = l.where((d) => LM.has('dice', d.id)).length;
    final have = LM.has('dice', pick.id), on = LM.worn('dice') == pick.id, turn = LM.nextDice;
    return Page3(
      'Dice',
      Column(children: [
        SizedBox(
          height: 196,
          child: Stack(alignment: Alignment.center, children: [
            const Positioned(bottom: 6, child: CustomPaint(size: Size(250, 60), painter: _StandP())),
            Positioned(top: 6, child: Floating(child: DieCube(pick, size: 136, glow: have))),
            Positioned(right: 18, top: 24, child: Column(children: [for (final n in const [1, 4, 6]) Padding(padding: const EdgeInsets.only(bottom: 6), child: DieFace(n, pick, size: 44))])),
            Positioned(
              left: 14,
              top: 30,
              child: SizedBox(
                width: 104,
                child: Column(children: [
                  FittedBox(child: GT(pick.name, size: 22)),
                  const SizedBox(height: 8),
                  if (have) const Icon(Icons.check_circle_rounded, color: Color(0xFF69F0AE), size: 26) else if (pick.kind != 'event') ...[FaceDots(LM.faces(pick.id), size: 12), const SizedBox(height: 4), Text('${LM.faces(pick.id)}/${LM.kFaces}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 16))],
                ]),
              ),
            ),
          ]),
        ),
        if (have)
          Btn3(
            pad: const EdgeInsets.symmetric(horizontal: 46, vertical: 10),
            onTap: on
                ? null
                : () {
                    LM.wear('dice', pick.id);
                    Sfx.play('tap');
                    setState(() {});
                  },
            child: GT.white(on ? 'In use' : 'Use', size: 22, edge: const Color(0xFF14480A)),
          )
        else
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(color: const Color(0x99150B42), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x99E0A93A))),
            child: Text(
              pick.kind == 'event'
                  ? 'Opens in its event week'
                  : turn?.id == pick.id
                      ? 'Its turn now: every box brings one side. Next box in ${max(0, LM.boxNeed - LM.stat('kc'))} kills'
                      : 'Collect ${LM.before(pick)} more dice to unlock',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
        const SizedBox(height: 10),
        Pick3(const [('basic', 'Basic'), ('craft', 'Craft'), ('event', 'Event')], part, (v) => setState(() => part = v)),
        Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Text('$mine of ${l.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .8),
            itemCount: l.length,
            itemBuilder: (_, i) {
              final d = l[i], h = LM.has('dice', d.id), sel = d.id == pick.id, now = turn?.id == d.id && !h;
              return GestureDetector(
                onTap: () => setState(() => pick = d),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: LM.worn('dice') == d.id ? const [Color(0xFFFFC94D), Color(0xFFB5520A)] : h ? const [Color(0xFF6B8BFF), Color(0xFF2A3FA6)] : now ? const [Color(0xFFB067FF), Color(0xFF4A1BB0)] : const [Color(0xCC4A3A8C), Color(0xCC1E1450)]),
                    border: Border.all(color: sel ? Colors.white : now ? lGold : const Color(0x55FFFFFF), width: sel ? 3 : 2),
                  ),
                  child: Stack(children: [
                    Column(children: [
                      Expanded(child: Center(child: LayoutBuilder(builder: (_, b) => DieCube(d, size: b.biggest.shortestSide)))),
                      const SizedBox(height: 3),
                      if (h) FittedBox(child: Text(d.name, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 13.5))) else if (d.kind == 'event') const Text('Event', style: TextStyle(fontFamily: kFont, color: lGold, fontSize: 13.5)) else Text('${LM.faces(d.id)}/${LM.kFaces}', style: TextStyle(fontFamily: kFont, color: now ? lGold : Colors.white, fontSize: 14)),
                    ]),
                    if (!h && !now) const Positioned(right: 2, top: 0, child: Icon(Icons.lock_rounded, color: lGold, size: 19, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _StandP extends CustomPainter {
  const _StandP();
  @override
  void paint(Canvas c, Size z) {
    for (var i = 0; i < 3; i++) {
      final r = Rect.fromCenter(center: Offset(z.width / 2, z.height * (.62 - i * .1)), width: z.width * (1 - i * .2), height: z.height * (.7 - i * .14));
      c.drawOval(r.shift(const Offset(0, 5)), Paint()..color = const Color(0xFF6A3A00));
      c.drawOval(r, Paint()..shader = LinearGradient(colors: i.isEven ? const [Color(0xFFB57A00), Color(0xFFFFF1A8), Color(0xFFFFB52E), Color(0xFF8D5A00)] : const [Color(0xFF3A1CA0), Color(0xFF8A5CFF), Color(0xFF3A1CA0)]).createShader(r));
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

/// a gift from the owner, shown once
Future<void> showOwnerGifts(BuildContext context) async {
  for (final (shelf, id, words) in LM.takeGifts()) {
    if (!context.mounted) return;
    final s = skinOf(shelf, id);
    Sfx.play('win');
    await showDialog(
      context: context,
      builder: (c) => LudoDialog(
        title: 'A gift for you',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 6),
          if (shelf == 'dice') Floating(child: DieCube(s, size: 130, glow: true)) else if (shelf == 'crown') CrownPic(s, size: 120) else pic3d('wrapped_gift', 120),
          const SizedBox(height: 10),
          GT('${s.name}  ${kShelfNames[shelf]}', size: 22, lines: 2),
          if (words.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(words, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          const SizedBox(height: 16),
          Btn3(
            onTap: () {
              LM.wear(shelf, id);
              Navigator.pop(c);
            },
            child: const GT.white('Use it', edge: Color(0xFF14480A)),
          ),
        ]),
      ),
    );
  }
}
