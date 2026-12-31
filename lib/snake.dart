// Snake: quick solo game inside the room (swipe to turn). Glossy 3D-looking snake and fruit,
// speeds up as it grows; best score is kept on the phone.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ui.dart';

void openSnake(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      enableDrag: false, // a swipe down turns the snake, it must not pull the sheet away
      backgroundColor: const Color(0xFF0E1A12),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SizedBox(height: MediaQuery.of(context).size.height * 0.9, child: const SnakeGame()),
    );

class SnakeGame extends StatefulWidget {
  const SnakeGame({super.key});
  @override
  State<SnakeGame> createState() => _SnakeGameState();
}

class _SnakeGameState extends State<SnakeGame> {
  static const n = 18; // grid size
  final rnd = Random();
  List<Point<int>> body = [];
  Point<int> dir = const Point(1, 0), nextDir = const Point(1, 0);
  Point<int> food = const Point(10, 10);
  Timer? t;
  int score = 0, best = 0;
  bool over = false, running = false;
  Offset _swipe = Offset.zero;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => best = p.getInt('snakeBest') ?? 0);
    });
    _reset();
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  void _reset() {
    body = [const Point(6, 9), const Point(5, 9), const Point(4, 9)];
    dir = const Point(1, 0);
    nextDir = dir;
    score = 0;
    over = false;
    _food();
  }

  void _food() {
    while (true) {
      final f = Point(rnd.nextInt(n), rnd.nextInt(n));
      if (!body.contains(f)) {
        food = f;
        return;
      }
    }
  }

  void _play() {
    if (over) _reset();
    running = true;
    _schedule();
    setState(() {});
  }

  void _schedule() {
    t?.cancel();
    final ms = max(70, 190 - score * 4);
    t = Timer.periodic(Duration(milliseconds: ms), (_) => _step());
  }

  void _step() {
    if (!mounted || !running) return;
    dir = nextDir;
    final h = body.first;
    final nh = Point(h.x + dir.x, h.y + dir.y);
    if (nh.x < 0 || nh.y < 0 || nh.x >= n || nh.y >= n || body.sublist(0, body.length - 1).contains(nh)) {
      t?.cancel();
      running = false;
      over = true;
      if (score > best) {
        best = score;
        SharedPreferences.getInstance().then((p) => p.setInt('snakeBest', best));
      }
      setState(() {});
      return;
    }
    body.insert(0, nh);
    if (nh == food) {
      score++;
      _food();
      _schedule();
    } else {
      body.removeLast();
    }
    setState(() {});
  }

  void _turn(Point<int> d) {
    if (d.x == -dir.x && d.y == -dir.y) return; // no turning back into itself
    nextDir = d;
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width - 24;
    final cell = w / n;
    return Column(children: [
      const SizedBox(height: 10),
      Row(children: [
        SizedBox(width: 48, child: IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.keyboard_arrow_down_rounded, color: kSub), tooltip: 'Close')),
        const Expanded(child: Center(child: Text('Snake', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF7CFF8A))))),
        const SizedBox(width: 48),
      ]),
      Text('Score $score   ·   Best $best', style: const TextStyle(color: kText, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      GestureDetector(
        onPanStart: (_) => _swipe = Offset.zero,
        onPanUpdate: (d) {
          // added up: fast screens report tiny steps, and a slow swipe did nothing
          final v = _swipe += d.delta;
          if (v.distance < 10) return;
          _swipe = Offset.zero;
          if (v.dx.abs() > v.dy.abs()) {
            _turn(Point(v.dx > 0 ? 1 : -1, 0));
          } else {
            _turn(Point(0, v.dy > 0 ? 1 : -1));
          }
        },
        onTap: running ? null : _play,
        child: Container(
          width: w,
          height: w,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const RadialGradient(colors: [Color(0xFF1E3A24), Color(0xFF0B160E)]),
            border: Border.all(color: const Color(0xFF3DDC97), width: 1.5),
            boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Stack(children: [
            // fruit: a shiny red apple that pulses
            Positioned(
              left: food.x * cell,
              top: food.y * cell,
              child: _ball(cell, const [Color(0xFFFF9A9A), Color(0xFFE02424), Color(0xFF6B0A0A)]),
            ),
            for (var i = body.length - 1; i >= 0; i--)
              Positioned(
                left: body[i].x * cell,
                top: body[i].y * cell,
                child: _ball(
                    cell * (i == 0 ? 1.08 : 1.0 - min(0.25, i * 0.01)),
                    i == 0
                        ? const [Color(0xFFD6FFB0), Color(0xFF3DBE3D), Color(0xFF0F4A12)]
                        : const [Color(0xFFB4F5A0), Color(0xFF2E9E3A), Color(0xFF0D3A12)]),
              ),
            if (!running)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(16)),
                  child: Text(over ? 'Game over - tap to play again' : 'Tap to start\nswipe to turn',
                      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                ),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 14),
      // arrow buttons too
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _arrow(Icons.keyboard_arrow_left_rounded, const Point(-1, 0)),
        Column(children: [
          _arrow(Icons.keyboard_arrow_up_rounded, const Point(0, -1)),
          _arrow(Icons.keyboard_arrow_down_rounded, const Point(0, 1)),
        ]),
        _arrow(Icons.keyboard_arrow_right_rounded, const Point(1, 0)),
      ]),
    ]);
  }

  Widget _arrow(IconData ic, Point<int> d) => Padding(
        padding: const EdgeInsets.all(4),
        child: InkWell(
          onTap: () {
            if (!running) _play();
            _turn(d);
          },
          borderRadius: BorderRadius.circular(30),
          child: Container(
            width: 58,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(colors: [Color(0xFF2E9E3A), Color(0xFF14501C)]),
            ),
            child: Icon(ic, size: 34),
          ),
        ),
      );

  /// a glossy ball (light from the top-left) = 3D look
  Widget _ball(double s, List<Color> c) => Container(
        width: s,
        height: s,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(center: const Alignment(-0.4, -0.45), radius: 0.9, colors: c, stops: const [0.0, 0.55, 1.0]),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 3, offset: Offset(1, 2))],
        ),
      );
}
