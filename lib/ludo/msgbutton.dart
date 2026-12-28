// AFFI Ludo: the way to the private messages, with the number of new ones on it.
import 'package:flutter/material.dart';

import '../dm.dart' show InboxPage, dmUnread;
import 'art.dart';

class MsgButton extends StatefulWidget {
  const MsgButton({super.key, this.preview});
  final int? preview; // only for the test pictures
  @override
  State<MsgButton> createState() => _MsgButtonState();
}

class _MsgButtonState extends State<MsgButton> {
  late final Stream<int> s = widget.preview != null ? Stream.value(widget.preview!) : dmUnread();
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Messages',
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 40),
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxPage())),
        icon: StreamBuilder<int>(
          stream: s,
          builder: (_, d) {
            final n = d.data ?? 0;
            return Stack(clipBehavior: Clip.none, children: [
              pic3d('envelope', 30),
              if (n > 0)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 18),
                    height: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFFFF2D55), borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1.5)),
                    child: Text(n > 99 ? '99+' : '$n', style: const TextStyle(color: Colors.white, fontSize: 10, height: 1, fontWeight: FontWeight.w900)),
                  ),
                ),
            ]);
          },
        ),
      );
}
