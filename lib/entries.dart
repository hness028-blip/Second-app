// My entries: pick the entry effect (car / ride) that plays when I come into a room, turn it off,
// and choose whether my name strip shows and whether I see other people's entries.
import 'package:flutter/material.dart';

import 'me.dart' show kCars, toast;
import 'sheetfx.dart' show kFxCars;
import 'state.dart';
import 'ui.dart';

/// the entry that comes FREE with VIP / SVIP (used when nothing else is picked)
String? vipEntry(int vip, int svip) {
  if (svip >= 7) return 'fx_chariot_gold';
  if (svip >= 4) return 'svga:car_real';
  if (svip >= 1) return 'fx_chariot_sapphire';
  if (vip >= 8) return 'fx_car_gold';
  if (vip >= 6) return 'fx_car_sapphire';
  if (vip >= 4) return 'fx_car_silver';
  return null;
}

class EntriesPage extends StatefulWidget {
  const EntriesPage({super.key});
  @override
  State<EntriesPage> createState() => _EntriesPageState();
}

class _EntriesPageState extends State<EntriesPage> {
  Future<void> _set(String car) async {
    setState(() => Me.car = car);
    await Me.save();
    if (mounted) toast(context, car == 'none' ? 'Entry effect OFF' : (car.isEmpty ? 'VIP entry ON (automatic)' : 'Entry effect set'));
  }

  Future<void> _opt(String k, bool v) async {
    setState(() => Me.opts[k] = v);
    await Me.save();
  }

  @override
  Widget build(BuildContext context) {
    // every entry this person owns: store cars + all rides / chariots / yachts / dragons (owner: all of them)
    final names = {for (final it in kCars) it.key: it.name, 'car1': 'Classic Car', 'car2': 'Ruby Car', 'car3': 'Gift Car', 'car4': 'Pink Car', 'car_jet': 'Private Jet', 'car_yacht': 'Big Yacht'};
    String nice(String k) => names[k] ??
        k.replaceAll(RegExp(r'^(x|s)?(car|ride|chariot|yacht)_?'), '').replaceAll('_', ' ').trim().split(' ')
            .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
    final keys = <String>{...names.keys, ...kFxCars.keys};
    final owned = [
      for (final k in keys)
        if (Me.owned(k)) (key: k, name: '${nice(k)}${k.contains('ride') ? ' ride' : (k.contains('chariot') ? ' chariot' : (k.contains('yacht') ? ' yacht' : ''))}'),
    ];
    final auto = vipEntry(Me.vipNow, Me.svipNow);
    Widget pick(String key, String title, String sub, IconData ic) {
      final on = Me.car == key;
      return ListTile(
        leading: Icon(ic, color: on ? kGold : Colors.white54),
        title: Text(title, style: TextStyle(fontWeight: on ? FontWeight.w900 : FontWeight.w500)),
        subtitle: Text(sub, style: const TextStyle(color: kSub, fontSize: 12)),
        trailing: on ? const Text('In use', style: TextStyle(color: kGold, fontWeight: FontWeight.w900)) : TextButton(onPressed: () => _set(key), child: const Text('Use')),
        onTap: () => _set(key),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My entries')),
      body: ListView(children: [
        SwitchListTile(
          value: Me.opts['entryStrip'] != false,
          onChanged: (v) => _opt('entryStrip', v),
          title: const Text('Show my name strip when I enter a room'),
        ),
        SwitchListTile(
          value: Me.opts['seeEntries'] != false,
          onChanged: (v) => _opt('seeEntries', v),
          title: const Text('Show other people\'s entries to me'),
          subtitle: const Text('Turn off to hide everyone\'s cars and strips (only on your phone)', style: TextStyle(color: kSub, fontSize: 12)),
        ),
        const Divider(),
        const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text('ENTRY EFFECT', style: TextStyle(color: kSub, fontWeight: FontWeight.w900))),
        pick('', 'Automatic (comes with my VIP / SVIP)', auto == null ? 'Unlocks at VIP4 or SVIP1' : 'Your VIP / SVIP entry plays by itself', Icons.auto_awesome_rounded),
        pick('none', 'Off - no entry effect', 'Nothing plays when you come in', Icons.block_rounded),
        for (final it in owned) pick(it.key, it.name, (kFxCars.containsKey(it.key) || it.key.contains('~')) ? 'Your own entry' : 'Your own entry (banner)', Icons.directions_car_rounded),
        if (owned.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('Buy more entries in Store > Car - they show here to use or turn off.', style: TextStyle(color: kSub))),
      ]),
    );
  }
}
