// Games box under the Treasure Rocket: one tap shows every game of the room
// (Ludo, Carrom, Domino, Colour Cards, Chess, Snake) as glossy 3D cards.
import 'dart:math';

import 'package:flutter/material.dart';

import 'cards.dart' show openCards;
import 'carrom.dart' show openCarrom;
import 'chess.dart' show openChess;
import 'domino.dart' show openDomino;
import 'flavor.dart';
import 'gamekit.dart' show GameDocRef;
import 'ludo.dart' show openLudo;
import 'ownerplus.dart' show AppCfg;
import 'snake.dart' show openSnake;
import 'wheelgames.dart';
import 'lightloop.dart';

/// the small moving tile on the room screen (same size as the rocket tile)
class GamesTile extends StatefulWidget {
  final VoidCallback onTap;
  const GamesTile({super.key, required this.onTap});
  @override
  State<GamesTile> createState() => _GamesTileState();
}

class _GamesTileState extends State<GamesTile> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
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
    for (final g in kWheelGames)
      if (AppCfg.gameOn(wheelName(g))) (wheelName(g), WheelIcon(g, size: 62), g.icon, () => openWheel(context, g)),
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
    isScrollControlled: true,
    backgroundColor: const Color(0xF0151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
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

/// Room bottom bar > game remote (owner 23 Dec): EVERY game of the app in one place - games with friends on top,
/// the games played with coins under them. They are not in the 4-dot menu any more.
void openAllGames(BuildContext context, GameDocRef room, {required bool roomOwner}) {
  Widget pic(String n) => Image.asset('assets/game_$n.webp', width: 70, height: 70, fit: BoxFit.contain, gaplessPlayback: true);
  Widget card(IconData i, List<Color> c) => Container(
        width: 62,
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(c[0], Colors.white, 0.3)!, c[0], c[1]]),
          border: Border.all(color: const Color(0xFFFFD36A), width: 1.4),
        ),
        child: Icon(i, size: 36, color: Colors.white, shadows: const [Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(1, 2))]),
      );
  final friends = <(String, Widget, VoidCallback)>[
    ('Ludo', pic('ludo'), () => openLudo(context, room, roomOwner: roomOwner)),
    ('Carrom', pic('carrom'), () => openCarrom(context, room, roomOwner: roomOwner)),
    ('Chess', pic('chess'), () => openChess(context, room, roomOwner: roomOwner)),
    ('Domino', card(Icons.view_agenda_rounded, const [Color(0xFF4FA3FF), Color(0xFF1B4FB0)]), () => openDomino(context, room, roomOwner: roomOwner)),
    ('Colour Cards', card(Icons.style_rounded, const [Color(0xFFFF8A3D), Color(0xFFB0300F)]), () => openCards(context, room, roomOwner: roomOwner)),
    ('Snake', pic('snake'), () => openSnake(context)),
  ];
  final coins = <(String, Widget, VoidCallback)>[
    for (final g in kWheelGames)
      if (AppCfg.gameOn(wheelName(g))) (wheelName(g), WheelIcon(g, size: 70), () => openWheel(context, g)),
  ];
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF0151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) {
      Widget head(String t) => Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Align(alignment: Alignment.centerLeft, child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFFFC65C)))),
          );
      Widget grid(List<(String, Widget, VoidCallback)> l) => GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            mainAxisSpacing: 10,
            crossAxisSpacing: 8,
            childAspectRatio: 0.78,
            children: [
              for (final g in l)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Navigator.pop(c);
                    g.$3();
                  },
                  child: Column(children: [
                    Expanded(child: FittedBox(child: g.$2)),
                    const SizedBox(height: 4),
                    Text(g.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ]),
                ),
            ],
          );
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              head('Play with friends'),
              grid(friends),
              if (coins.isNotEmpty) head('Coin games'),
              if (coins.isNotEmpty) grid(coins),
              const SizedBox(height: 14),
            ]),
          ),
        ),
      );
    },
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
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 4000))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: widget.onTap,
        // only the round record, no box around it (owner 23 Dec)
        child: RotationTransition(
          turns: a,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const SweepGradient(colors: [Color(0xFF111111), Color(0xFF444444), Color(0xFF111111), Color(0xFF555555), Color(0xFF111111)]),
              border: Border.all(color: kVibe ? const Color(0xFFFFD36A) : const Color(0x80FFFFFF), width: kVibe ? 1.4 : 1.2),
              boxShadow: kVibe ? const [BoxShadow(color: Color(0x66FF3C9B), blurRadius: 10)] : null,
            ),
            child: Icon(Icons.music_note_rounded,
                size: 20, color: kVibe ? const Color(0xFFFFD36A) : const Color(0xFFF4F4F8), shadows: kVibe ? const [Shadow(color: Color(0xFFFF4FA3), blurRadius: 8)] : null),
          ),
        ),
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
