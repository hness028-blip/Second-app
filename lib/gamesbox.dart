// Games box under the Treasure Rocket: one tap shows every game of the room
// (Ludo, Carrom, Domino, Colour Cards, Chess, Snake) as glossy 3D cards.
import 'dart:math';

import 'package:flutter/material.dart';

import 'cards.dart' show openCards;
import 'carrom.dart' show openCarrom;
import 'chess.dart' show openChess;
import 'domino.dart' show openDomino;
import 'gamekit.dart' show GameDocRef;
import 'ludo.dart' show openLudo;
import 'snake.dart' show openSnake;
import 'wheelgames.dart';

/// the small moving tile on the room screen (same size as the rocket tile)
class GamesTile extends StatefulWidget {
  final VoidCallback onTap;
  const GamesTile({super.key, required this.onTap});
  @override
  State<GamesTile> createState() => _GamesTileState();
}

class _GamesTileState extends State<GamesTile> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  static const icons = [Icons.casino_rounded, Icons.adjust_rounded, Icons.view_agenda_rounded, Icons.style_rounded, Icons.extension_rounded];
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 43,
            height: 70,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFD36A), width: 1.4),
              gradient: const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3B1E8F), Color(0xFF120A33)]),
              boxShadow: const [BoxShadow(color: Color(0x667B3CFF), blurRadius: 10)],
            ),
            // his moving 3D game board (Ludo) in the tile
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Center(child: Image.asset('assets/game_ludo.webp', width: 40, height: 40, fit: BoxFit.contain, gaplessPlayback: true)),
            ),
          ),
          const SizedBox(height: 2),
          const Text('Games', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      );
}

void openGamesBox(BuildContext context, GameDocRef room, {required bool roomOwner}) {
  final games = <(String, Widget, List<Color>, VoidCallback)>[
    ('Bounty Football', WheelSign(kFootball.items[0], size: 58, shield: true), const [Color(0xFF3FBF63), Color(0xFF0E4A1D)], () => openWheel(context, kFootball)),
    ('Luxury Car', WheelSign(kLuxuryCar.items[9], size: 58), const [Color(0xFFB06BFF), Color(0xFF3B1180)], () => openWheel(context, kLuxuryCar)),
    ('Speed Racing', WheelSign(kSpeedRacing.items[5], size: 58), const [Color(0xFFFF7A9A), Color(0xFF7A1230)], () => openWheel(context, kSpeedRacing)),
    ('Ludo', Image.asset('assets/game_ludo.webp', width: 74, height: 74, fit: BoxFit.contain, gaplessPlayback: true), const [Color(0xFFFF6FB0), Color(0xFFB0145A)],
        () => openLudo(context, room, roomOwner: roomOwner)),
    ('Carrom', Image.asset('assets/game_carrom.webp', width: 74, height: 74, fit: BoxFit.contain, gaplessPlayback: true), const [Color(0xFFFFD45E), Color(0xFFB0700A)],
        () => openCarrom(context, room, roomOwner: roomOwner)),
    ('Chess', Image.asset('assets/game_chess.webp', width: 74, height: 74, fit: BoxFit.contain, gaplessPlayback: true), const [Color(0xFF9AA3B5), Color(0xFF2A2F3D)],
        () => openChess(context, room, roomOwner: roomOwner)),
    ('Snake', Image.asset('assets/game_snake.webp', width: 74, height: 74, fit: BoxFit.contain, gaplessPlayback: true), const [Color(0xFF3DDC97), Color(0xFF0F6B3A)],
        () => openSnake(context)),
    ('Domino', const Icon(Icons.view_agenda_rounded, size: 40, color: Colors.white), const [Color(0xFF4FA3FF), Color(0xFF1B4FB0)],
        () => openDomino(context, room, roomOwner: roomOwner)),
    ('Colour Cards', const Icon(Icons.style_rounded, size: 40, color: Colors.white), const [Color(0xFFFF8A3D), Color(0xFFB0300F)],
        () => openCards(context, room, roomOwner: roomOwner)),
  ];
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xF0151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Games', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFC65C))),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final g in games)
                GestureDetector(
                  onTap: () {
                    Navigator.pop(c);
                    g.$4();
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      // glossy 3D card: light top-left, dark bottom-right, gold rim, soft shadow
                      gradient: RadialGradient(
                          center: const Alignment(-0.5, -0.6),
                          radius: 1.2,
                          colors: [Color.lerp(g.$3.first, Colors.white, 0.35)!, g.$3.first, g.$3.last]),
                      border: Border.all(color: const Color(0xFFFFD36A), width: 1.5),
                      boxShadow: [BoxShadow(color: g.$3.last.withValues(alpha: 0.6), blurRadius: 12, offset: const Offset(0, 5))],
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      DefaultTextStyle.merge(
                        style: const TextStyle(shadows: [Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(1, 2))]),
                        child: g.$2,
                      ),
                      const SizedBox(height: 6),
                      Text(g.$1, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white)),
                    ]),
                  ),
                ),
            ],
          ),
        ]),
      ),
    ),
  );
}

/// Room music tile (owner 20 Dec): sits where the Games tile was (games stay in the bottom bar + menu).
/// A spinning gold record with a music note; tap = room music (phone songs, link, YouTube).
class MusicTile extends StatefulWidget {
  final VoidCallback onTap;
  const MusicTile({super.key, required this.onTap});
  @override
  State<MusicTile> createState() => _MusicTileState();
}

class _MusicTileState extends State<MusicTile> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 4000))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 43,
            height: 70,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFFD36A), width: 1.4),
              gradient: const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8F1E5A), Color(0xFF2A0A1E)]),
              boxShadow: const [BoxShadow(color: Color(0x66FF3C9B), blurRadius: 10)],
            ),
            child: Center(
              child: RotationTransition(
                turns: a,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(colors: [Color(0xFF111111), Color(0xFF444444), Color(0xFF111111), Color(0xFF555555), Color(0xFF111111)]),
                    border: Border.fromBorderSide(BorderSide(color: Color(0xFFFFD36A), width: 1.2)),
                  ),
                  child: const Icon(Icons.music_note_rounded, size: 18, color: Color(0xFFFFD36A),
                      shadows: [Shadow(color: Color(0xFFFF4FA3), blurRadius: 8)]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          const Text('Music', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      );
}

/// A floating button anyone can drag anywhere on the room screen (owner 20 Dec: the Music button floats).
/// Must be a direct child of the room Stack (it builds a Positioned). Remembers where it was left.
class DragFloat extends StatefulWidget {
  final Widget child;
  final double startRight, startBottom, w, h;
  const DragFloat({super.key, required this.child, this.startRight = 8, this.startBottom = 68, this.w = 46, this.h = 90});
  static Offset? _saved;
  @override
  State<DragFloat> createState() => _DragFloatState();
}

class _DragFloatState extends State<DragFloat> {
  // kept as distance from the RIGHT and BOTTOM edge: its home is low on the right next to the Rocket,
  // and after reopening the app it is always back there (it used to land on the mics and hide one)
  Offset? rb;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final sw = mq.size.width;
    final sh = mq.size.height;
    rb ??= DragFloat._saved ?? Offset(widget.startRight, widget.startBottom);
    return Positioned(
      right: rb!.dx,
      bottom: rb!.dy,
      child: GestureDetector(
        onPanUpdate: (d) => setState(() {
          rb = Offset((rb!.dx - d.delta.dx).clamp(0.0, sw - widget.w), (rb!.dy - d.delta.dy).clamp(0.0, sh * 0.55));
          DragFloat._saved = rb;
        }),
        child: widget.child,
      ),
    );
  }
}
