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
