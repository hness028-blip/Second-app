// AFFI Ludo, owner only: give any dice, table, token, crown ... to an ID, and put a bonus on diamond packs for a feast.
// Both are kept in the app settings on the server (owner password), so no new build is needed.
import 'package:flutter/material.dart';

import '../guard.dart' show Guard;
import '../me.dart' show kPacks;
import '../ownerplus.dart' show AppCfg;
import 'art.dart';
import 'dice.dart';
import 'home.dart';
import 'skins.dart';

/// the bonus that runs right now for a pack: (diamonds more, name, until), or null
(int, String, DateTime)? packBonus(int gold) {
  final b = AppCfg.c['dbonus'];
  if (b is! Map) return null;
  final now = DateTime.now().add(Guard.skew).millisecondsSinceEpoch, till = (b['till'] as num?)?.toInt() ?? 0;
  if (now < ((b['from'] as num?)?.toInt() ?? 0) || now >= till) return null;
  final packs = b['packs'];
  if (packs is List && packs.isNotEmpty && !packs.contains(gold)) return null;
  final n = (b['n'] as num?)?.toInt() ?? 0, more = b['pct'] == true ? gold * n ~/ 100 : n;
  return more <= 0 ? null : (more, '${b['name'] ?? 'Bonus'}', DateTime.fromMillisecondsSinceEpoch(till).subtract(Guard.skew));
}

class OwnerLudoPage extends StatefulWidget {
  const OwnerLudoPage({super.key, required this.pass});
  final String pass;
  @override
  State<OwnerLudoPage> createState() => _OwnerLudoPageState();
}

class _OwnerLudoPageState extends State<OwnerLudoPage> {
  final id = TextEditingController(), words = TextEditingController(), bName = TextEditingController(text: 'Eid Mubarak'), bNum = TextEditingController(text: '20');
  String shelf = 'dice', days = '0', tab = 'give', bDays = '3', kind = 'pct';
  late Skin1 item = kDice[1];
  final packs = <int>{};
  bool busy = false;

  List get _gifts => (AppCfg.c['lgive'] as List?) ?? const [];

  @override
  void initState() {
    super.initState();
    AppCfg.pull().then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<bool> _save(Map<String, dynamic> part) async {
    setState(() => busy = true);
    var why = '';
    try {
      final r = await Guard.post('/ban/setconfig', {'pass': widget.pass, 'config': part});
      if (r['ok'] == true && r['config'] is Map) {
        AppCfg.c = Map<String, dynamic>.from(r['config'] as Map);
        if (!part.keys.every(AppCfg.c.containsKey)) why = 'The server did not keep it';
      } else {
        why = '${r['error'] ?? 'Not saved'}';
      }
    } catch (_) {
      why = 'No connection - not saved';
    }
    if (mounted) {
      setState(() => busy = false);
      ludoSay(context, why.isEmpty ? 'Saved' : why);
    }
    return why.isEmpty;
  }

  Future<void> _give({bool back = false, Map? old}) async {
    final to = old == null ? id.text.trim() : '${old['to']}';
    if (to.isEmpty) return ludoSay(context, 'Write the ID first');
    final now = DateTime.now().add(Guard.skew).millisecondsSinceEpoch;
    final x = {
      'k': '$now', 'to': to, 's': old?['s'] ?? shelf, 'i': old?['i'] ?? item.id, 'n': old?['n'] ?? item.name, 'at': now, //
      't': days == '0' ? 0 : now + int.parse(days) * 86400000, 'w': words.text.trim(), if (back) 'back': true,
    };
    // newest first; 150 are enough, a phone that was away longer than that is rare
    await _save({'lgive': [x, ..._gifts].take(150).toList()});
  }

  Widget _field(TextEditingController c, String h, {bool num = false}) => TextField(
        controller: c,
        keyboardType: num ? TextInputType.number : TextInputType.text,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        decoration: InputDecoration(hintText: h, hintStyle: const TextStyle(color: Colors.white38), isDense: true, filled: true, fillColor: const Color(0x66000000), border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
      );

  @override
  Widget build(BuildContext context) {
    final b = AppCfg.c['dbonus'];
    return Page3(
      'Owner: Ludo',
      ListView(padding: const EdgeInsets.all(14), children: [
        Pick3(const [('give', 'Give items'), ('bonus', 'Diamond bonus')], tab, (v) => setState(() => tab = v)),
        const SizedBox(height: 14),
        if (tab == 'give') ...[
          Panel3(
            child: Column(children: [
              _field(id, 'ID of the player', num: true),
              const SizedBox(height: 10),
              Pick3([for (final e in kShelfNames.entries) (e.key, e.value)], shelf, (v) => setState(() {
                    shelf = v;
                    item = kShelves[v]!.length > 1 ? kShelves[v]![1] : kShelves[v]!.first;
                  })),
              const SizedBox(height: 10),
              SizedBox(
                height: 104,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final x in kShelves[shelf]!)
                    GestureDetector(
                      onTap: () => setState(() => item = x),
                      child: Container(
                        width: 86,
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: x.id == item.id ? const Color(0xAAFFB300) : const Color(0x55000000), border: Border.all(color: x.id == item.id ? Colors.white : Colors.white24, width: 2)),
                        child: Column(children: [
                          Expanded(child: shelf == 'dice' ? DieCube(x, size: 58) : shelf == 'crown' ? CrownPic(x, size: 54) : Container(margin: const EdgeInsets.all(8), decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), gradient: LinearGradient(colors: [x.a, x.b])))),
                          FittedBox(child: Text(x.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12))),
                        ]),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              Pick3(const [('0', 'For ever'), ('7', '7 days'), ('30', '30 days')], days, (v) => setState(() => days = v)),
              const SizedBox(height: 10),
              _field(words, 'Your words to the player (optional)'),
              const SizedBox(height: 14),
              Btn3(onTap: busy ? null : _give, pad: const EdgeInsets.symmetric(horizontal: 44, vertical: 11), child: GT.white('Give ${item.name}', size: 19, edge: const Color(0xFF14480A))),
              const SizedBox(height: 6),
              const Text('He gets it when he opens the app the next time', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 14),
          for (final x in _gifts.take(40))
            if (x is Map)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: const Color(0xAA1E1450), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  Expanded(child: Text('ID ${x['to']}   ${x['n']} (${kShelfNames[x['s']] ?? ''})${x['back'] == true ? '   taken back' : ''}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                  if (x['back'] != true) TextButton(onPressed: busy ? null : () => _give(back: true, old: x), child: const Text('Take back')),
                ]),
              ),
        ] else
          Panel3(
            child: Column(children: [
              const Text('Which packs (none marked = all)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                for (final p in kPacks)
                  FilterChip(label: Text('${short((p[0] as num).toInt())}  \$${p[1]}'), selected: packs.contains((p[0] as num).toInt()), onSelected: (v) => setState(() => v ? packs.add((p[0] as num).toInt()) : packs.remove((p[0] as num).toInt()))),
              ]),
              const SizedBox(height: 12),
              Pick3(const [('pct', 'Percent more'), ('n', 'Diamonds more')], kind, (v) => setState(() => kind = v)),
              const SizedBox(height: 10),
              _field(bNum, kind == 'pct' ? 'For example 20' : 'For example 5000', num: true),
              const SizedBox(height: 10),
              _field(bName, 'Name on the pack: Eid Mubarak'),
              const SizedBox(height: 10),
              Pick3(const [('1', '1 day'), ('3', '3 days'), ('7', '7 days'), ('30', '30 days')], bDays, (v) => setState(() => bDays = v)),
              const SizedBox(height: 16),
              Btn3(
                pad: const EdgeInsets.symmetric(horizontal: 44, vertical: 11),
                onTap: busy
                    ? null
                    : () {
                        final n = int.tryParse(bNum.text.trim()) ?? 0;
                        if (n <= 0 || (kind == 'pct' && n > 300)) return ludoSay(context, 'Write a right number');
                        final now = DateTime.now().add(Guard.skew).millisecondsSinceEpoch;
                        _save({'dbonus': {'packs': packs.toList(), 'pct': kind == 'pct', 'n': n, 'name': bName.text.trim(), 'from': now, 'till': now + int.parse(bDays) * 86400000}});
                      },
                child: const GT.white('Start the bonus', size: 19, edge: Color(0xFF14480A)),
              ),
              if (b is Map && ((b['till'] as num?) ?? 0) > DateTime.now().millisecondsSinceEpoch) ...[
                const SizedBox(height: 14),
                Text('Runs now: ${b['name']}  +${b['n']}${b['pct'] == true ? '%' : ''}  until ${DateTime.fromMillisecondsSinceEpoch((b['till'] as num).toInt()).toString().substring(0, 16)}', textAlign: TextAlign.center, style: const TextStyle(color: lGold, fontWeight: FontWeight.w800)),
                TextButton(onPressed: busy ? null : () => _save({'dbonus': {'till': 0}}), child: const Text('Stop it now')),
              ],
            ]),
          ),
      ]),
    );
  }
}
