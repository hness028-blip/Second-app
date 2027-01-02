// One setting of the owner = one Save button (Affi, 1 Jan 2027: whatever is set somewhere gets its own Save, and "Saved"
// means it is done). Nothing is sent while a line or a switch is being moved: the new choice stays where it was put, Save
// sends it, and "Saved" comes only after the server answered with that very value. If it did not, the choice stays on the
// screen with the reason in red, ready to be saved again.
import 'package:flutter/material.dart';

import 'ui.dart';

const kNoAnswer = 'No answer from the server. Check the internet and press Save again.';

class Setting<T> extends StatefulWidget {
  /// what the server has now
  final T value;

  /// sends the new value; null = the server has it, else the reason why not
  final Future<String?> Function(T v) save;

  /// the line, switch or chips; [set] only changes what is shown
  final Widget Function(BuildContext c, T v, ValueChanged<T> set) builder;

  /// in long lists the button comes only once the switch was touched
  final bool quiet;

  /// said after a save; another word for what is kept on the phone only
  final String savedText;
  const Setting({super.key, required this.value, required this.save, required this.builder, this.quiet = false, this.savedText = 'The server has it'});
  @override
  State<Setting<T>> createState() => _SettingState<T>();
}

class _SettingState<T> extends State<Setting<T>> with AutomaticKeepAliveClientMixin {
  T? draft;
  bool moved = false, busy = false, done = false;
  String err = '';

  // a choice that is not saved yet must survive scrolling
  @override
  bool get wantKeepAlive => moved || busy || done || err.isNotEmpty;

  T get _v => moved ? draft as T : widget.value;

  void _set(T v) {
    if (busy) return;
    setState(() {
      moved = '$v' != '${widget.value}';
      draft = v;
      done = false;
      err = '';
    });
    updateKeepAlive();
  }

  Future<void> _save() async {
    if (busy) return;
    final v = _v;
    setState(() {
      busy = true;
      done = false;
      err = '';
    });
    updateKeepAlive();
    String? no;
    try {
      no = await widget.save(v);
    } catch (_) {
      no = kNoAnswer;
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      done = no == null;
      err = no ?? '';
      if (no == null) moved = false;
    });
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final can = !busy && (moved || err.isNotEmpty);
    final show = !widget.quiet || moved || busy || done || err.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      widget.builder(context, _v, _set),
      if (show)
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 4),
          child: Row(children: [
            Expanded(
              child: Text(
                busy ? 'Saving...' : (err.isNotEmpty ? 'Not saved: $err' : (done ? widget.savedText : (moved ? 'Not saved yet' : ''))),
                style: TextStyle(color: err.isNotEmpty ? const Color(0xFFFF6B6B) : (done ? const Color(0xFF4CD964) : kSub), fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(92, 38),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                disabledBackgroundColor: done ? const Color(0xFF1F7A3D) : null,
                disabledForegroundColor: done ? Colors.white : null,
              ),
              onPressed: can ? _save : null,
              icon: busy
                  ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(done && !moved ? Icons.check_rounded : Icons.save_rounded, size: 18),
              label: Text(busy ? 'Saving' : (done && !moved ? 'Saved' : 'Save'), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
    ]);
  }
}

/// a line from [min] to [max] with - and + for the exact number
class PercentLine extends StatelessWidget {
  final String title, sub;
  final int value, min, max;
  final ValueChanged<int> set;
  const PercentLine({super.key, required this.title, required this.sub, required this.value, required this.set, this.min = 10, this.max = 100});
  @override
  Widget build(BuildContext context) {
    final v = value.clamp(min, max);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(title, style: const TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.w800))),
        Text('$v%', style: const TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.w900)),
      ]),
      Row(children: [
        IconButton(tooltip: 'One less', onPressed: v > min ? () => set(v - 1) : null, icon: const Icon(Icons.remove_circle_outline, color: kGold)),
        Expanded(
          child: Slider(
            value: v.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            activeColor: kGold,
            label: '$v%',
            onChanged: (x) => set(x.round()),
          ),
        ),
        IconButton(tooltip: 'One more', onPressed: v < max ? () => set(v + 1) : null, icon: const Icon(Icons.add_circle_outline, color: kGold)),
      ]),
      Text(sub, style: const TextStyle(color: kSub, fontSize: 12.5)),
    ]);
  }
}
