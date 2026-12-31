// The room's bottom bar and the game button that hangs under the Rocket on the right side (AFFI Voice Chat).
import 'package:flutter/material.dart';

/// From the bottom of the room screen: music disc, game button, Rocket (owner 31 Dec: the game button
/// left the bar and stands right under the Rocket, the Rocket went up a little, the music disc is below).
const double kSideMusic = 68, kSideGames = 116, kSideRocket = 170;

/// One round button of the bar.
Widget roomBtn(String name, VoidCallback f, {double size = 34}) => GestureDetector(
      onTap: f,
      child: Image.asset('assets/$name.png', width: size, height: size, gaplessPlayback: true),
    );

/// The game remote: every game of the app, friends' games first, then the ones with coins.
class RoomGamesButton extends StatelessWidget {
  final VoidCallback onTap;
  const RoomGamesButton({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) => roomBtn('rbtn_games', onTap, size: 46);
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
        height: 62, // a little smaller (owner 23 Dec)
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          Positioned.fill(top: 8, child: Image.asset('assets/room_bar.png', fit: BoxFit.fill, gaplessPlayback: true)),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 13, 6, 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              // evenly spread on both sides, the gift box exactly in the middle
              Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  roomBtn('rbtn_chat', onChat),
                  pm,
                  roomBtn('rbtn_emoji', onEmoji),
                ]),
              ),
              // big gift box in the middle (sits up in the bar's hump)
              Transform.translate(
                offset: const Offset(0, -10),
                child: roomBtn('room_gift_btn', onGift, size: 54),
              ),
              Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  roomBtn('rbtn_menu', onMenu),
                  roomBtn(micOn ? 'rbtn_mic' : 'rbtn_micoff', onMic),
                ]),
              ),
            ]),
          ),
        ]),
      );
}

/// The small glowing Rocket tile; [child] is the moving rocket.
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
              border: Border.all(color: const Color(0xFFFFD36A), width: 1.4),
              boxShadow: const [BoxShadow(color: Color(0x66FFB300), blurRadius: 10)],
            ),
            child: child,
          ),
          const SizedBox(height: 2),
          const Text('Rocket', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      );
}
