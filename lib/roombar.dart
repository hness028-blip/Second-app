// The room's bottom bar and the buttons on the right side above it (AFFI Voice Chat).
// Calm look (owner 1 Jan 2027): no solid bar, soft see-through round buttons with thin light icons of our own;
// only the four dots (soft colours) and the gift are coloured.
import 'dart:math';

import 'package:flutter/material.dart';

/// From the bottom of the room screen: music disc, game button, Rocket (owner 31 Dec: the game button
/// left the bar and stands right under the Rocket, the Rocket went up a little, the music disc is below).
const double kSideMusic = 68, kSideGames = 116, kSideRocket = 170;

enum RoomIcon { chat, pm, emoji, menu, mic, micOff, games, sofa, lock }

/// A thin line icon, drawn on a 24 x 24 field.
class RoomLineIcon extends CustomPainter {
  final RoomIcon icon;
  const RoomLineIcon(this.icon);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFF4F4F8);
    final dot = Paint()..color = const Color(0xFFF4F4F8);
    RRect box(double l, double t, double r, double b, double c) => RRect.fromLTRBR(l, t, r, b, Radius.circular(c));
    switch (icon) {
      case RoomIcon.chat:
        canvas.drawPath(
            Path()
              ..moveTo(5.2, 20.6)
              ..lineTo(5.6, 17.4)
              ..arcToPoint(const Offset(8.9, 19.5), radius: const Radius.circular(8.6), largeArc: true)
              ..close(),
            line);
        for (final x in [8.4, 12.0, 15.6]) {
          canvas.drawCircle(Offset(x, 11.6), 1.15, dot);
        }
      case RoomIcon.pm:
        canvas.drawRRect(box(3, 5, 21, 19, 3), line);
        canvas.drawPath(
            Path()
              ..moveTo(5.6, 8.6)
              ..lineTo(10.6, 12.8)
              ..quadraticBezierTo(12, 13.9, 13.4, 12.8)
              ..lineTo(18.4, 8.6),
            line);
      case RoomIcon.emoji:
        canvas.drawCircle(const Offset(12, 12), 9, line);
        canvas.drawCircle(const Offset(8.9, 10), 1.2, dot);
        canvas.drawCircle(const Offset(15.1, 10), 1.2, dot);
        canvas.drawArc(Rect.fromCircle(center: const Offset(12, 11.6), radius: 4.6), pi * .16, pi * .68, false, line);
      case RoomIcon.menu:
        final soft = [const Color(0xFF9ADCF8), const Color(0xFFB9B4FF), const Color(0xFFA8EBCF), const Color(0xFFF6BEE0)];
        for (var i = 0; i < 4; i++) {
          final x = i.isEven ? 3.4 : 13.4, y = i < 2 ? 3.4 : 13.4;
          canvas.drawRRect(
              box(x, y, x + 7.2, y + 7.2, 2.4),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..color = soft[i]);
        }
      case RoomIcon.mic:
      case RoomIcon.micOff:
        canvas.drawRRect(box(8.7, 2.8, 15.3, 14.2, 3.3), line);
        canvas.drawArc(Rect.fromCircle(center: const Offset(12, 11), radius: 6.9), 0, pi, false, line);
        canvas.drawLine(const Offset(12, 17.9), const Offset(12, 21), line);
        canvas.drawLine(const Offset(8.8, 21), const Offset(15.2, 21), line);
        if (icon == RoomIcon.micOff) {
          canvas.drawLine(const Offset(4, 3.6), const Offset(20, 20.4), line..color = const Color(0xFFFF9A9A));
        }
      case RoomIcon.games:
        canvas.drawPath(
            Path()
              ..moveTo(7.6, 6.4)
              ..lineTo(16.4, 6.4)
              ..cubicTo(19.6, 6.4, 20.8, 9.2, 21.5, 14)
              ..cubicTo(22, 17.8, 18.9, 19.4, 16.9, 16.8)
              ..lineTo(15.7, 15.2)
              ..lineTo(8.3, 15.2)
              ..lineTo(7.1, 16.8)
              ..cubicTo(5.1, 19.4, 2, 17.8, 2.5, 14)
              ..cubicTo(3.2, 9.2, 4.4, 6.4, 7.6, 6.4)
              ..close(),
            line);
        canvas.drawLine(const Offset(8.4, 9), const Offset(8.4, 12.4), line);
        canvas.drawLine(const Offset(6.7, 10.7), const Offset(10.1, 10.7), line);
        canvas.drawCircle(const Offset(14.4, 11.7), 1.1, dot);
        canvas.drawCircle(const Offset(16.9, 9.6), 1.1, dot);
      case RoomIcon.sofa:
        canvas.drawRRect(box(5.6, 5.6, 18.4, 14, 3.4), dot);
        final edge = Paint()..color = const Color(0xFF3C3C46);
        canvas.drawRRect(box(1.9, 9.9, 7.3, 18, 2.7), edge);
        canvas.drawRRect(box(16.7, 9.9, 22.1, 18, 2.7), edge);
        canvas.drawRRect(box(2.6, 10.6, 6.6, 18, 2), dot);
        canvas.drawRRect(box(17.4, 10.6, 21.4, 18, 2), dot);
        canvas.drawRRect(box(4, 14.7, 20, 18.4, 1.6), dot);
      case RoomIcon.lock:
        canvas.drawArc(const Rect.fromLTRB(8, 3.6, 16, 12.4), pi, pi, false, line..strokeWidth = 2);
        canvas.drawRRect(box(5.2, 9.4, 18.8, 19.6, 2.6), dot);
        canvas.drawRRect(box(11.2, 12.8, 12.8, 16.2, .8), Paint()..color = const Color(0xFF3C3C46));
    }
  }

  @override
  bool shouldRepaint(RoomLineIcon old) => old.icon != icon;
}

/// The soft see-through circle with its icon.
class SoftRound extends StatelessWidget {
  final RoomIcon icon;
  final double size;
  const SoftRound(this.icon, {super.key, this.size = 42});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x80383840)),
        child: CustomPaint(size: Size.square(size * .53), painter: RoomLineIcon(icon)),
      );
}

/// One round button of the room.
Widget roomBtn(RoomIcon icon, VoidCallback f, {double size = 42}) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: f,
      child: SoftRound(icon, size: size),
    );

/// An empty mic seat in the same calm look.
class SoftSeat extends StatelessWidget {
  final double size;
  final bool locked;
  const SoftSeat({super.key, required this.size, this.locked = false});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x66202026),
          border: Border.all(color: const Color(0x4DFFFFFF), width: 1.6),
        ),
        child: CustomPaint(size: Size.square(size * .54), painter: RoomLineIcon(locked ? RoomIcon.lock : RoomIcon.sofa)),
      );
}

/// The game remote: every game of the app, friends' games first, then the ones with coins.
class RoomGamesButton extends StatelessWidget {
  final VoidCallback onTap;
  const RoomGamesButton({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => roomBtn(RoomIcon.games, onTap, size: 46);
}

class RoomGiftButton extends StatelessWidget {
  final VoidCallback onTap;
  const RoomGiftButton({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8E5BFF), Color(0xFF4A1FA8)]),
            border: Border.all(color: const Color(0xFFFFD98A), width: 1.5),
          ),
          child: Image.asset('assets/room_gift_btn.png', width: 36, height: 36, gaplessPlayback: true),
        ),
      );
}

class RoomBar extends StatelessWidget {
  final VoidCallback onChat, onEmoji, onGift, onMenu, onMic;
  final Widget pm; // private messages, with the red count
  final bool micOn;
  const RoomBar({
    super.key,
    required this.onChat,
    required this.pm,
    required this.onEmoji,
    required this.onGift,
    required this.onMenu,
    required this.onMic,
    required this.micOn,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 62,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          // six buttons, the same space between all of them
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            roomBtn(RoomIcon.chat, onChat),
            pm,
            roomBtn(RoomIcon.emoji, onEmoji),
            RoomGiftButton(onTap: onGift),
            roomBtn(RoomIcon.menu, onMenu),
            roomBtn(micOn ? RoomIcon.mic : RoomIcon.micOff, onMic),
          ]),
        ),
      );
}

/// The small Rocket tile; [child] is the moving rocket.
class RoomRocketTile extends StatelessWidget {
  final VoidCallback onTap;
  final Widget child;
  const RoomRocketTile({super.key, required this.onTap, required this.child});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x59FFFFFF), width: 1.2),
            ),
            child: child,
          ),
          const SizedBox(height: 2),
          const Text('Rocket', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      );
}
