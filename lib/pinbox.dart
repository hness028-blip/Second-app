// The one place where a reseller's PIN is saved (owner 1 Jan 2027: "nothing shows if the PIN was set or not, there is no
// button"). Saved shows only when the server answered with the same PIN; the PIN itself is never shown again.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui.dart';

const _kOk = Color(0xFF3DDC97), _kBad = Color(0xFFFF6B6B);

/// '' = good. Numbers only: the phone opens the number keyboard where a reseller types the PIN, and the server cuts
/// everything after 12 characters (a longer PIN was saved cut off and then never fitted).
String pinProblem(String pin) => RegExp(r'^\d{4,12}$').hasMatch(pin) ? '' : 'PIN must be 4 to 12 numbers';

/// did the server really take this PIN? '' = yes, else the reason in plain words
String pinAnswer(Map r, String pin) {
  if (r['ok'] != true) return '${r['error'] ?? 'no answer from the server'}';
  final s = r['reseller'];
  return s is Map && '${s['pin']}' == pin ? '' : 'the server did not confirm this PIN';
}

/// what happened with the PIN: a clear green or red line
class PinResult extends StatelessWidget {
  final bool ok;
  final String text;
  const PinResult({super.key, required this.ok, required this.text});

  @override
  Widget build(BuildContext context) {
    final c = ok ? _kOk : _kBad;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.withValues(alpha: .14), borderRadius: BorderRadius.circular(14), border: Border.all(color: c)),
      child: Row(children: [
        Icon(ok ? Icons.check_circle_rounded : Icons.error_rounded, color: c),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w800))),
      ]),
    );
  }
}

class ResellerPinBox extends StatefulWidget {
  /// the field with the reseller's ID on the same page
  final TextEditingController rid;

  /// does this ID have a PIN? null = not known (not a reseller yet, or the list is not loaded)
  final bool? Function(String id) hasPin;

  /// sends it to the server and gives back its answer
  final Future<Map> Function(String id, String pin) save;
  final void Function(String id)? onSaved;
  const ResellerPinBox({super.key, required this.rid, required this.hasPin, required this.save, this.onSaved});
  @override
  State<ResellerPinBox> createState() => _ResellerPinBoxState();
}

class _ResellerPinBoxState extends State<ResellerPinBox> {
  final pin = TextEditingController();
  final done = <String>{}; // saved just now: the server's list can need a minute to show it
  bool busy = false, ok = false;
  String msg = '', msgFor = '';

  @override
  void dispose() {
    pin.dispose();
    super.dispose();
  }

  void _say(bool good, String id, String text) => setState(() {
        ok = good;
        msgFor = id;
        msg = text;
      });

  Future<void> _save() async {
    if (busy) return;
    final id = widget.rid.text.trim(), p = pin.text.trim();
    if (id.isEmpty) return _say(false, id, 'PIN not saved: type the reseller ID first');
    final bad = pinProblem(p);
    if (bad.isNotEmpty) return _say(false, id, 'PIN not saved: $bad');
    FocusScope.of(context).unfocus(); // the keyboard must not cover the answer
    setState(() {
      busy = true;
      msg = '';
    });
    String why;
    try {
      why = pinAnswer(await widget.save(id, p), p);
    } catch (_) {
      why = 'no answer from the server. Check the internet and press Save PIN again';
    }
    if (!mounted) return;
    busy = false;
    if (why.isEmpty) {
      done.add(id);
      pin.clear();
      _say(true, id, 'PIN saved for reseller $id. It can take 1 minute until it works on their phone.');
      widget.onSaved?.call(id);
    } else {
      _say(false, id, 'PIN not saved for reseller $id: $why');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.rid,
        builder: (_, __) {
          final id = widget.rid.text.trim();
          final has = done.contains(id) ? true : widget.hasPin(id);
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(has == true ? Icons.lock_rounded : Icons.lock_open_rounded, size: 18, color: has == true ? _kOk : kSub),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(
                        id.isEmpty
                            ? 'Reseller PIN: type the reseller ID first'
                            : has == null
                                ? 'ID $id: no PIN seen yet'
                                : has
                                    ? 'ID $id: PIN is set'
                                    : 'ID $id: no PIN yet',
                        style: TextStyle(color: has == true ? _kOk : kSub, fontWeight: FontWeight.w800))),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: pin,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
                style: const TextStyle(color: kText),
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                    hintText: has == true ? 'New PIN (4 to 12 numbers)' : 'PIN (4 to 12 numbers)', hintStyle: const TextStyle(color: kSub), isDense: true),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: busy ? null : _save,
                  icon: busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.save_rounded),
                  label: Text(busy ? 'Saving...' : (has == true ? 'Change PIN' : 'Save PIN')),
                ),
              ),
              if (msg.isNotEmpty && msgFor == id) PinResult(ok: ok, text: msg),
            ]),
          );
        },
      );
}
