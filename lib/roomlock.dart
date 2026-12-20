// Room lock: the room owner picks a 4-digit PIN, a password (letters/numbers) or a pattern (3x3 dots).
import 'dart:math';
import 'package:flutter/material.dart';
import 'ui.dart';

/// Owner picks how to lock. Returns {'lockType': 'pin'|'pass'|'pattern', 'pin': value} or null.
Future<Map<String, String>?> pickRoomLock(BuildContext context) async {
  final type = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: kCard,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(14), child: Text('Lock the room with', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
        ListTile(leading: const Icon(Icons.pin_rounded, color: kGold), title: const Text('PIN (4 numbers)'), onTap: () => Navigator.pop(c, 'pin')),
        ListTile(leading: const Icon(Icons.password_rounded, color: kGold), title: const Text('Password (letters and numbers)'), onTap: () => Navigator.pop(c, 'pass')),
        ListTile(leading: const Icon(Icons.pattern_rounded, color: kGold), title: const Text('Pattern (draw on dots)'), onTap: () => Navigator.pop(c, 'pattern')),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (type == null || !context.mounted) return null;
  String? v;
  if (type == 'pattern') {
    final a = await _patternDialog(context, 'Draw the room pattern');
    if (a == null || !context.mounted) return null;
    final b = await _patternDialog(context, 'Draw it again to confirm');
    if (b == null) return null;
    if (a != b) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Patterns did not match')));
      return null;
    }
    v = a;
  } else {
    v = await _textDialog(context, type == 'pin' ? 'Room PIN (4 numbers)' : 'Room password', type == 'pin');
    if (v == null) return null;
    if (type == 'pin' && !RegExp(r'^\d{4}$').hasMatch(v)) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN must be 4 numbers')));
      return null;
    }
    if (type == 'pass' && v.length < 3) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password: at least 3 letters/numbers')));
      return null;
    }
  }
  return {'lockType': type, 'pin': v};
}

/// Someone entering a locked room: ask in the room's own way. Returns what they gave (or null).
Future<String?> askRoomUnlock(BuildContext context, String type) {
  if (type == 'pattern') return _patternDialog(context, 'This room is locked - draw the pattern');
  return _textDialog(context, 'This room is locked', type != 'pass', hint: type == 'pass' ? 'Room password' : 'Room PIN');
}

Future<String?> _textDialog(BuildContext context, String title, bool numbers, {String hint = ''}) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: Text(title),
      content: TextField(
        controller: ctl,
        autofocus: true,
        obscureText: true,
        maxLength: numbers ? 4 : 20,
        keyboardType: numbers ? TextInputType.number : TextInputType.visiblePassword,
        decoration: InputDecoration(hintText: hint.isEmpty ? (numbers ? '4 numbers' : 'Password') : hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}

Future<String?> _patternDialog(BuildContext context, String title) => showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text(title, style: const TextStyle(fontSize: 16)),
        content: SizedBox(width: 260, height: 260, child: PatternPad(onDone: (p) => Navigator.pop(c, p))),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel'))],
      ),
    );

/// 3x3 dots: drag over them to draw; returns e.g. "0-1-2-5-8" (at least 4 dots)
class PatternPad extends StatefulWidget {
  final ValueChanged<String> onDone;
  const PatternPad({super.key, required this.onDone});
  @override
  State<PatternPad> createState() => _PatternPadState();
}

class _PatternPadState extends State<PatternPad> {
  final sel = <int>[];
  Offset? finger;
  Size sz = const Size(260, 260);

  Offset _c(int i) => Offset((i % 3 + 0.5) * sz.width / 3, (i ~/ 3 + 0.5) * sz.height / 3);

  void _hit(Offset p) {
    for (var i = 0; i < 9; i++) {
      if (!sel.contains(i) && (p - _c(i)).distance < min(sz.width, sz.height) / 8) {
        setState(() => sel.add(i));
      }
    }
    setState(() => finger = p);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        sz = Size(b.maxWidth, b.maxHeight);
        return GestureDetector(
          onPanStart: (d) {
            sel.clear();
            _hit(d.localPosition);
          },
          onPanUpdate: (d) => _hit(d.localPosition),
          onPanEnd: (_) {
            final done = List<int>.from(sel);
            setState(() {
              finger = null;
            });
            if (done.length >= 4) {
              widget.onDone(done.join('-'));
            } else {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('Join at least 4 dots')));
              setState(() => sel.clear());
            }
          },
          child: CustomPaint(size: sz, painter: _PatPaint(sel, finger, _c)),
        );
      });
}

class _PatPaint extends CustomPainter {
  final List<int> sel;
  final Offset? finger;
  final Offset Function(int) c;
  _PatPaint(this.sel, this.finger, this.c);
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xFFFFC93C)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (var k = 1; k < sel.length; k++) {
      canvas.drawLine(c(sel[k - 1]), c(sel[k]), line);
    }
    if (finger != null && sel.isNotEmpty) canvas.drawLine(c(sel.last), finger!, line..color = const Color(0x99FFC93C));
    for (var i = 0; i < 9; i++) {
      final on = sel.contains(i);
      canvas.drawCircle(c(i), on ? 14 : 10, Paint()..color = on ? const Color(0xFFFFC93C) : Colors.white38);
      if (on) canvas.drawCircle(c(i), 22, Paint()..color = const Color(0x33FFC93C));
    }
  }

  @override
  bool shouldRepaint(covariant _PatPaint o) => true;
}
