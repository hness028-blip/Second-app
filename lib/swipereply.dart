import 'package:flutter/material.dart';

/// Swipe a message left or right (about 45 px) = reply. Works on raw finger moves, so tab pages /
/// lists that also listen for side swipes can't swallow it. The line slides a little and a reply arrow shows.
class SwipeReply extends StatefulWidget {
  final Widget child;
  final VoidCallback? onReply;
  const SwipeReply({super.key, required this.child, this.onReply});
  @override
  State<SwipeReply> createState() => _SwipeReplyState();
}

class _SwipeReplyState extends State<SwipeReply> {
  Offset? _start;
  double _dx = 0;
  bool _fired = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        _start = e.position;
        _fired = false;
      },
      onPointerMove: (e) {
        final s = _start;
        if (s == null) return;
        final d = e.position - s;
        if (d.dy.abs() > 30 && d.dx.abs() < d.dy.abs()) {
          // scrolling up / down: not a reply
          _start = null;
          if (_dx != 0) setState(() => _dx = 0);
          return;
        }
        setState(() => _dx = d.dx.clamp(-60.0, 60.0));
        if (!_fired && d.dx.abs() > 45 && d.dx.abs() > d.dy.abs() * 1.5) {
          _fired = true;
          widget.onReply!();
        }
      },
      onPointerUp: (_) => setState(() {
        _start = null;
        _dx = 0;
      }),
      onPointerCancel: (_) => setState(() {
        _start = null;
        _dx = 0;
      }),
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
        if (_dx.abs() > 8)
          Positioned(
            left: _dx > 0 ? 2 : null,
            right: _dx < 0 ? 2 : null,
            child: Opacity(
              opacity: (_dx.abs() / 45).clamp(0.0, 1.0),
              child: const Icon(Icons.reply_rounded, color: Color(0xFFFFD54F), size: 22),
            ),
          ),
        AnimatedContainer(
          duration: Duration(milliseconds: _start == null ? 180 : 0),
          transform: Matrix4.translationValues(_dx * 0.6, 0, 0),
          child: widget.child,
        ),
      ]),
    );
  }
}
