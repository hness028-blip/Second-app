// Carrom inside the room: 2 players live (White vs Black), real physics.
// The shooter's phone writes the shot (striker start + speed) and the result; every phone replays the
// same simulation from the "before" coins, so everyone watches the coins fly, then snaps to the result.
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'gamekit.dart';
import 'ui.dart';

void openCarrom(BuildContext context, GameDocRef room, {required bool roomOwner}) =>
    openRoomGame(context, () => CarromView(game: room.collection('game').doc('carrom'), roomOwner: roomOwner));

// board units: playing surface is 0..1 on both axes
const _coinR = 0.031;
const _strikerR = 0.042;
const _pocketR = 0.055;
const _pockets = [Offset(0.045, 0.045), Offset(0.955, 0.045), Offset(0.045, 0.955), Offset(0.955, 0.955)];
const _baseY = [0.84, 0.16]; // player 0 shoots from the bottom line, player 1 from the top line
const _baseMin = 0.2, _baseMax = 0.8;
const _maxSpeed = 3.2; // board widths per second

class Piece {
  Piece(this.x, this.y, this.c, {this.vx = 0, this.vy = 0});
  double x, y, vx, vy;
  final int c; // 0 white, 1 black, 2 queen, 3 striker
  bool gone = false;
  double get r => c == 3 ? _strikerR : _coinR;
  double get m => c == 3 ? 1.6 : 1.0;
  Map<String, dynamic> toMap() => {'x': x, 'y': y, 'c': c};
}

List<Piece> _startCoins() {
  final out = <Piece>[Piece(0.5, 0.5, 2)];
  const d = _coinR * 2.05;
  for (var i = 0; i < 6; i++) {
    final a = i * pi / 3;
    out.add(Piece(0.5 + cos(a) * d, 0.5 + sin(a) * d, i % 2));
  }
  for (var i = 0; i < 12; i++) {
    final a = i * pi / 6 + pi / 12;
    final rr = d * 1.95;
    out.add(Piece(0.5 + cos(a) * rr, 0.5 + sin(a) * rr, (i + 1) % 2));
  }
  return out;
}

List<Piece> _coinsFrom(dynamic v) => ((v as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .map((m) => Piece((m['x'] as num).toDouble(), (m['y'] as num).toDouble(), (m['c'] as num).toInt()))
    .toList();

class SimResult {
  SimResult(this.frames, this.left, this.pocketed);
  final List<List<Offset?>> frames; // per frame, position of every piece (null = pocketed); last item = striker
  final List<Piece> left; // coins still on the board at the end (striker not included)
  final List<int> pocketed; // colours pocketed, 3 = striker
}

/// Runs the shot. Deterministic for the same input.
SimResult simulate(List<Piece> coins, double sx, double sy, double vx, double vy) {
  final ps = [for (final c in coins) Piece(c.x, c.y, c.c), Piece(sx, sy, 3, vx: vx, vy: vy)];
  const dt = 1 / 240;
  const friction = 0.55; // speed lost per second (board widths / s^2)
  final frames = <List<Offset?>>[];
  final pocketed = <int>[];
  for (var step = 0; step < 240 * 9; step++) {
    var moving = false;
    for (final p in ps) {
      if (p.gone) continue;
      final sp = sqrt(p.vx * p.vx + p.vy * p.vy);
      if (sp > 0) {
        final ns = max(0.0, sp - friction * dt) * 0.9995;
        p.vx = p.vx / sp * ns;
        p.vy = p.vy / sp * ns;
        if (ns < 0.004) {
          p.vx = 0;
          p.vy = 0;
        } else {
          moving = true;
        }
      }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      // walls
      if (p.x < p.r) {
        p.x = p.r;
        p.vx = -p.vx * 0.78;
      } else if (p.x > 1 - p.r) {
        p.x = 1 - p.r;
        p.vx = -p.vx * 0.78;
      }
      if (p.y < p.r) {
        p.y = p.r;
        p.vy = -p.vy * 0.78;
      } else if (p.y > 1 - p.r) {
        p.y = 1 - p.r;
        p.vy = -p.vy * 0.78;
      }
      for (final k in _pockets) {
        if ((Offset(p.x, p.y) - k).distance < _pocketR - p.r * 0.35) {
          p.gone = true;
          p.vx = 0;
          p.vy = 0;
          pocketed.add(p.c);
          break;
        }
      }
    }
    // collisions
    for (var i = 0; i < ps.length; i++) {
      final a = ps[i];
      if (a.gone) continue;
      for (var j = i + 1; j < ps.length; j++) {
        final b = ps[j];
        if (b.gone) continue;
        final dx = b.x - a.x, dy = b.y - a.y;
        final dist = sqrt(dx * dx + dy * dy);
        final minD = a.r + b.r;
        if (dist >= minD || dist == 0) continue;
        final nx = dx / dist, ny = dy / dist;
        // push apart
        final over = minD - dist;
        final tm = a.m + b.m;
        a.x -= nx * over * b.m / tm;
        a.y -= ny * over * b.m / tm;
        b.x += nx * over * a.m / tm;
        b.y += ny * over * a.m / tm;
        final rel = (a.vx - b.vx) * nx + (a.vy - b.vy) * ny;
        if (rel <= 0) continue;
        const e = 0.92;
        final jImp = (1 + e) * rel / (1 / a.m + 1 / b.m);
        a.vx -= jImp / a.m * nx;
        a.vy -= jImp / a.m * ny;
        b.vx += jImp / b.m * nx;
        b.vy += jImp / b.m * ny;
        moving = true;
      }
    }
    if (step % 4 == 0) frames.add([for (final p in ps) p.gone ? null : Offset(p.x, p.y)]);
    if (!moving && step > 10) break;
  }
  frames.add([for (final p in ps) p.gone ? null : Offset(p.x, p.y)]);
  return SimResult(frames, [for (final p in ps) if (!p.gone && p.c != 3) p], pocketed);
}

class CarromView extends StatefulWidget {
  const CarromView({super.key, required this.game, required this.roomOwner});
  final GameDocRef game;
  final bool roomOwner;
  @override
  State<CarromView> createState() => _CarromViewState();
}

class _CarromViewState extends LiveGameState<CarromView> {
  @override
  GameDocRef get doc => widget.game;

  double strikerX = 0.5;
  Offset? aim; // finger position while aiming (board units)
  List<List<Offset?>>? anim;
  List<int> animColours = [];
  int frame = 0;
  late final Ticker ticker = createTicker(_onTick);
  Duration _t0 = Duration.zero;
  int _shownShot = -1;
  bool shooting = false;

  List<Piece> get coins => _coinsFrom(g['coins']);
  int sideOf(int i) => i; // player 0 = White (0), player 1 = Black (1)

  @override
  void onDoc(Map<String, dynamic> old, Map<String, dynamic> now) {
    final n = now['shotN'] as int? ?? 0;
    if (_shownShot < 0) {
      _shownShot = n; // don't replay an old shot when opening the sheet
      return;
    }
    if (n != _shownShot && now['shot'] is Map && now['before'] is List) {
      _shownShot = n;
      final s = Map<String, dynamic>.from(now['shot'] as Map);
      final before = _coinsFrom(now['before']);
      final r = simulate(before, (s['sx'] as num).toDouble(), (s['sy'] as num).toDouble(), (s['vx'] as num).toDouble(),
          (s['vy'] as num).toDouble());
      anim = r.frames;
      animColours = [for (final c in before) c.c, 3];
      frame = 0;
      _t0 = Duration.zero;
      if (!ticker.isActive) ticker.start();
    }
  }

  void _onTick(Duration el) {
    if (_t0 == Duration.zero) _t0 = el;
    final f = ((el - _t0).inMicroseconds / (1e6 / 60)).floor();
    if (anim == null || f >= anim!.length) {
      ticker.stop();
      if (mounted) setState(() => anim = null);
      return;
    }
    if (mounted) setState(() => frame = f);
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  void _start(Map<String, dynamic> d) {
    final ps = gamePlayers(d);
    d['players'] = ps.take(2).toList();
    d['coins'] = [for (final c in _startCoins()) c.toMap()];
    d['score'] = {'0': 0, '1': 0};
    d['queen'] = null; // index of the player who covered the queen
    d['queenWait'] = null; // player who pocketed the queen and must cover it
    d['turn'] = 0;
    d['shotN'] = 0;
    d['shot'] = null;
    d['before'] = null;
    d['state'] = 'play';
    d['winner'] = null;
    d['log'] = '${ps.first['name']} (White) breaks';
  }

  bool _strikerFree(List<Piece> cs, double x, double y) =>
      cs.every((c) => (Offset(c.x, c.y) - Offset(x, y)).distance > c.r + _strikerR + 0.002);

  Future<void> _shoot(Offset dir, double power) async {
    if (!myTurn || shooting || anim != null) return;
    final sy = _baseY[turn];
    final cs = coins;
    if (!_strikerFree(cs, strikerX, sy)) {
      setState(() => err = 'Striker is on a coin - slide it a little');
      return;
    }
    shooting = true;
    final v = dir / dir.distance * (power * _maxSpeed);
    final r = simulate(cs, strikerX, sy, v.dx, v.dy);
    final sx = strikerX;
    await tx((d) {
      final ps = gamePlayers(d);
      final t = d['turn'] as int? ?? 0;
      if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != gameMe) return;
      final mySide = sideOf(t), other = 1 - mySide;
      final score = Map<String, dynamic>.from((d['score'] as Map?) ?? {'0': 0, '1': 0});
      final left = [...r.left];
      var again = false;
      final me = ps[t]['name'];
      final parts = <String>[];
      final mine = r.pocketed.where((c) => c == mySide).length;
      final theirs = r.pocketed.where((c) => c == other).length;
      final queenIn = r.pocketed.contains(2);
      final foul = r.pocketed.contains(3);
      score['$mySide'] = (score['$mySide'] as int? ?? 0) + mine;
      score['$other'] = (score['$other'] as int? ?? 0) + theirs;
      if (mine > 0) {
        again = true;
        parts.add('pocketed $mine');
      }
      if (theirs > 0) parts.add('pocketed $theirs for the other side');
      // queen: must be covered by pocketing an own coin in the same or the next shot
      final wait = d['queenWait'];
      if (queenIn) {
        if (mine > 0) {
          d['queen'] = t;
          parts.add('took the QUEEN 👑');
        } else {
          d['queenWait'] = t;
          again = true;
          parts.add('pocketed the queen - cover it next shot!');
        }
      } else if (wait == t) {
        d['queenWait'] = null;
        if (mine > 0) {
          d['queen'] = t;
          parts.add('covered the QUEEN 👑');
        } else {
          left.add(_freeSpot(left, 2));
          parts.add('missed the cover - queen back to the centre');
        }
      }
      if (foul) {
        again = false;
        parts.add('FOUL - striker in the pocket');
        if ((score['$mySide'] as int? ?? 0) > 0) {
          score['$mySide'] = (score['$mySide'] as int) - 1;
          left.add(_freeSpot(left, mySide));
        }
        if (d['queenWait'] == t) {
          d['queenWait'] = null;
          left.add(_freeSpot(left, 2));
        }
      }
      d['before'] = [for (final c in coinsFromDoc(d)) c.toMap()];
      d['coins'] = [for (final c in left) c.toMap()];
      d['shot'] = {'sx': sx, 'sy': sy, 'vx': v.dx, 'vy': v.dy};
      d['shotN'] = (d['shotN'] as int? ?? 0) + 1;
      d['score'] = score;
      final myLeft = left.where((c) => c.c == mySide).length;
      final theirLeft = left.where((c) => c.c == other).length;
      if (myLeft == 0 || theirLeft == 0) {
        // queen still on the board when all of one colour is gone: whoever finished gets it
        final winSide = myLeft == 0 ? mySide : other;
        d['state'] = 'done';
        d['winner'] = ps[winSide]['name'];
        final bonus = d['queen'] == winSide || left.any((c) => c.c == 2) ? ' + queen' : '';
        d['log'] = '${ps[winSide]['name']} cleared all ${winSide == 0 ? 'White' : 'Black'} coins$bonus!';
        return;
      }
      if (!again) d['turn'] = (t + 1) % ps.length;
      d['log'] = parts.isEmpty ? '$me missed' : '$me ${parts.join(', ')}${again ? ' - plays again' : ''}';
    });
    shooting = false;
    if (mounted) setState(() => strikerX = 0.5);
  }

  static List<Piece> coinsFromDoc(Map<String, dynamic> d) => _coinsFrom(d['coins']);

  /// A free spot near the centre for a coin that goes back on the board.
  static Piece _freeSpot(List<Piece> cs, int colour) {
    for (var ring = 0; ring < 6; ring++) {
      for (var k = 0; k < 12; k++) {
        final a = k * pi / 6;
        final x = 0.5 + cos(a) * ring * _coinR * 2.1, y = 0.5 + sin(a) * ring * _coinR * 2.1;
        if (cs.every((c) => (Offset(c.x, c.y) - Offset(x, y)).distance > _coinR * 2.05)) return Piece(x, y, colour);
        if (ring == 0) break;
      }
    }
    return Piece(0.5, 0.5, colour);
  }

  @override
  void passIdle(Map<String, dynamic> d, int stuck) {
    final ps = gamePlayers(d);
    d['turn'] = (stuck + 1) % ps.length;
    if (d['queenWait'] == stuck) {
      d['queenWait'] = null;
      final cs = coinsFromDoc(d)..add(_freeSpot(coinsFromDoc(d), 2));
      d['coins'] = [for (final c in cs) c.toMap()];
    }
    d['log'] = '${ps[stuck]['name']} took too long - turn passed';
  }

  @override
  Widget build(BuildContext context) {
    final ps = players;
    final playing = state == 'play';
    final score = (g['score'] as Map?) ?? {};
    final canAim = myTurn && anim == null && !shooting;
    return Column(children: [
      header('CARROM'),
      const SizedBox(height: 6),
      playersRow(
        colorOf: (i) => i == 0 ? Colors.white : const Color(0xFF555555),
        sub: playing || state == 'done'
            ? (i) => '${i == 0 ? '⚪ White' : '⚫ Black'} ${score['$i'] ?? 0}/9${g['queen'] == i ? ' 👑' : ''}'
            : null,
      ),
      const SizedBox(height: 6),
      Expanded(
        child: Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: LayoutBuilder(builder: (_, box) {
                final w = box.maxWidth;
                const frameW = 0.06; // wooden frame around the surface
                final inner = w / (1 + frameW * 2);
                final off = inner * frameW;
                Offset toBoard(Offset local) => (local - Offset(off, off)) / inner;
                final sy = playing && turn < 2 ? _baseY[turn] : _baseY[0];
                final sPos = Offset(strikerX, sy);
                return GestureDetector(
                  onPanStart: canAim ? (e) => setState(() => aim = toBoard(e.localPosition)) : null,
                  onPanUpdate: canAim ? (e) => setState(() => aim = toBoard(e.localPosition)) : null,
                  onPanEnd: canAim
                      ? (_) {
                          final a = aim;
                          setState(() => aim = null);
                          if (a == null) return;
                          final pull = sPos - a; // drag back to shoot forward
                          final len = pull.distance;
                          if (len < 0.03) return;
                          _shoot(pull, (len / 0.35).clamp(0.08, 1.0));
                        }
                      : null,
                  child: CustomPaint(
                    size: Size(w, w),
                    painter: _BoardPainter(
                      inner: inner,
                      off: off,
                      coins: anim != null ? null : coins,
                      frame: anim != null ? anim![min(frame, anim!.length - 1)] : null,
                      frameColours: animColours,
                      striker: anim != null || !playing ? null : sPos,
                      aim: aim,
                      strikerAt: sPos,
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
      footerInfo(),
      if (playing && myIdx >= 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(children: [
            Text(
              myTurn
                  ? 'Your turn (${turn == 0 ? 'White' : 'Black'}): slide the striker, then pull back and let go'
                  : (turn < ps.length ? '${ps[turn]['name']}\'s turn' : ''),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            if (myTurn)
              Slider(
                value: strikerX,
                min: _baseMin,
                max: _baseMax,
                activeColor: kGold,
                onChanged: canAim ? (v) => setState(() => strikerX = v) : null,
              ),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: playing
            ? (myIdx >= 0 ? Align(alignment: Alignment.centerRight, child: TextButton(onPressed: leave, child: const Text('Quit', style: TextStyle(color: kSub)))) : const SizedBox())
            : lobbyBar(minPlayers: 2, maxPlayers: 2, start: _start, roomOwner: widget.roomOwner),
      ),
    ]);
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.inner,
    required this.off,
    required this.coins,
    required this.frame,
    required this.frameColours,
    required this.striker,
    required this.aim,
    required this.strikerAt,
  });
  final double inner, off;
  final List<Piece>? coins;
  final List<Offset?>? frame;
  final List<int> frameColours;
  final Offset? striker, aim;
  final Offset strikerAt;

  Offset p(Offset b) => Offset(off + b.dx * inner, off + b.dy * inner);

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    // wooden frame
    canvas.drawRRect(
        RRect.fromRectAndRadius(all, Radius.circular(size.width * 0.04)),
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFF6B3A1E), Color(0xFF3E1F0E), Color(0xFF7A4423)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight)
              .createShader(all));
    final surf = Rect.fromLTWH(off, off, inner, inner);
    canvas.drawRect(
        surf,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFFF6DFAE), Color(0xFFE2BC7C)], radius: 0.9).createShader(surf));
    final ink = Paint()
      ..color = const Color(0xFF6B3A1E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // base lines (both sides) and side lines
    for (final y in _baseY) {
      canvas.drawLine(p(Offset(_baseMin, y - 0.025)), p(Offset(_baseMax, y - 0.025)), ink);
      canvas.drawLine(p(Offset(_baseMin, y + 0.025)), p(Offset(_baseMax, y + 0.025)), ink);
      for (final x in [_baseMin, _baseMax]) {
        canvas.drawCircle(p(Offset(x, y)), 0.025 * inner, Paint()..color = const Color(0xFFC0392B));
      }
    }
    for (final x in _baseY) {
      canvas.drawLine(p(Offset(x - 0.025, _baseMin)), p(Offset(x - 0.025, _baseMax)), ink);
      canvas.drawLine(p(Offset(x + 0.025, _baseMin)), p(Offset(x + 0.025, _baseMax)), ink);
    }
    // centre circles
    canvas.drawCircle(p(const Offset(0.5, 0.5)), 0.16 * inner, ink);
    canvas.drawCircle(p(const Offset(0.5, 0.5)), 0.03 * inner, Paint()..color = const Color(0xFFC0392B).withOpacity(0.7));
    // corner arrows
    for (final k in _pockets) {
      final dir = (const Offset(0.5, 0.5) - k);
      final a = p(k + dir * 0.18), b = p(k + dir * 0.42);
      canvas.drawLine(a, b, ink);
    }
    // pockets
    for (final k in _pockets) {
      canvas.drawCircle(p(k), _pocketR * inner, Paint()..color = const Color(0xFF151010));
      canvas.drawCircle(
          p(k),
          _pocketR * inner,
          Paint()
            ..color = const Color(0xFF3E1F0E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
    // aim line
    if (aim != null) {
      final pull = strikerAt - aim!;
      if (pull.distance > 0.02) {
        final pw = (pull.distance / 0.35).clamp(0.0, 1.0);
        final dir = pull / pull.distance;
        final end = strikerAt + dir * (0.15 + 0.45 * pw);
        final paint = Paint()
          ..color = Color.lerp(Colors.green, Colors.red, pw)!.withOpacity(0.85)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p(strikerAt), p(end), paint);
        canvas.drawCircle(p(end), 4, paint);
      }
    }
    // pieces
    if (frame != null) {
      for (var i = 0; i < frame!.length; i++) {
        final o = frame![i];
        if (o == null) continue;
        final c = i < frameColours.length ? frameColours[i] : 3;
        _piece(canvas, p(o), c);
      }
    } else {
      for (final c in coins ?? const <Piece>[]) {
        _piece(canvas, p(Offset(c.x, c.y)), c.c);
      }
      if (striker != null) _piece(canvas, p(striker!), 3);
    }
  }

  void _piece(Canvas canvas, Offset o, int c) {
    final r = (c == 3 ? _strikerR : _coinR) * inner;
    canvas.drawCircle(o + const Offset(1.2, 2), r, Paint()..color = Colors.black38);
    final base = switch (c) {
      0 => const Color(0xFFF7F1E3),
      1 => const Color(0xFF2A2522),
      2 => const Color(0xFFD62839),
      _ => const Color(0xFF2E86DE),
    };
    canvas.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
                  colors: [Color.lerp(base, Colors.white, 0.45)!, base, Color.lerp(base, Colors.black, 0.35)!],
                  stops: const [0, 0.6, 1],
                  center: const Alignment(-0.35, -0.4))
              .createShader(Rect.fromCircle(center: o, radius: r)));
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.12
      ..color = c == 1 ? Colors.white24 : Colors.black26;
    canvas.drawCircle(o, r * 0.62, ring);
    if (c == 3) {
      canvas.drawCircle(o, r * 0.35, Paint()..color = Colors.white70);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
