// AFFI Ludo: the buttons at the bottom of a voice room - mic first on the left, gift last on the right, every one its own colour.
import 'package:flutter/material.dart';

import '../dm.dart' show InboxPage, dmUnread;
import 'art.dart';

class LudoRoomBar extends StatelessWidget {
  const LudoRoomBar({super.key, required this.micOn, required this.onSeat, required this.mic, required this.chat, required this.emoji, required this.games, required this.menu, required this.gift});
  final bool micOn, onSeat;
  final VoidCallback mic, chat, emoji, games, menu, gift;

  Widget _b(IconData i, Color a, Color b, VoidCallback f, {double z = 38, int n = 0}) => GestureDetector(
        onTap: f,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: z,
            height: z,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(z * .34),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(a, Colors.white, .2)!, a, b]),
              border: Border.all(color: Color.lerp(a, Colors.white, .6)!, width: 1.6),
              boxShadow: [BoxShadow(color: Color.lerp(b, Colors.black, .45)!, offset: const Offset(0, 3))],
            ),
            child: Icon(i, color: Colors.white, size: z * .6, shadows: const [Shadow(color: Color(0x88000000), blurRadius: 2, offset: Offset(0, 1))]),
          ),
          if (n > 0)
            Positioned(
              right: -5,
              top: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: const Color(0xFFFF3B4E), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.2)),
                child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        padding: const EdgeInsets.fromLTRB(8, 7, 6, 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xE64A5BE8), Color(0xE62A1C8C)]),
          border: Border.all(color: const Color(0xFF9DB4FF), width: 1.6),
          boxShadow: const [BoxShadow(color: Color(0x77000000), blurRadius: 10, offset: Offset(0, 4))],
        ),
        child: Row(children: [
          micOn
              ? _b(Icons.mic_rounded, const Color(0xFF43D45C), const Color(0xFF16892F), mic, z: 44)
              : onSeat
                  ? _b(Icons.mic_off_rounded, const Color(0xFFFF6464), const Color(0xFFC01F2E), mic, z: 44)
                  : _b(Icons.mic_none_rounded, const Color(0xFF43D45C), const Color(0xFF16892F), mic, z: 44),
          const SizedBox(width: 7),
          Expanded(
            child: GestureDetector(
              onTap: chat,
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(color: const Color(0x66070B2E), borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0x55FFFFFF))),
                child: const Text('Say hi...', maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700, fontSize: 13)),
              ),
            ),
          ),
          const SizedBox(width: 7),
          _b(Icons.emoji_emotions_rounded, const Color(0xFFFFB92E), const Color(0xFFDB7A06), emoji),
          const SizedBox(width: 6),
          _b(Icons.casino_rounded, const Color(0xFFB067FF), const Color(0xFF6A1FD0), games),
          const SizedBox(width: 6),
          StreamBuilder<int>(stream: dmUnread(), builder: (_, s) => _b(Icons.mail_rounded, const Color(0xFF35B6FF), const Color(0xFF0E6BD6), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxPage())), n: s.data ?? 0)),
          const SizedBox(width: 6),
          _b(Icons.apps_rounded, const Color(0xFFFF7DB5), const Color(0xFFCB2B75), menu),
          const SizedBox(width: 5),
          GestureDetector(onTap: gift, child: pic3d('wrapped_gift', 50)),
        ]),
      );
}
