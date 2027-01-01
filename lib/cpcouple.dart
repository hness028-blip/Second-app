// The Couple Heart (owner 1 Jan): the crystal hearts are the design of every Love CP; the neon heart with the hugging
// couple is an extra one, bought on its own for 50,000. One of the two partners having it on is enough: both see it.
import 'package:flutter/material.dart';

import 'cpfx.dart';
import 'flavor.dart';
import 'me.dart' show fmt, toast;
import 'state.dart';
import 'ui.dart';

const kCoupleHeartPrice = 50000 * kCoinX;

class CoupleHeart {
  static const _key = 'card_coupleheart', _opt = 'cpCouple';

  /// bought once, mine for good (a count like the cards, so it never runs out)
  static bool get mine => Me.cards(_key) > 0;
  static bool get on => mine && Me.opts[_opt] == true;

  static void use(bool v) {
    v ? Me.opts[_opt] = true : Me.opts.remove(_opt);
    Me.save();
  }

  /// false = not enough coins. Never takes the coins twice.
  static bool buy() {
    if (mine) return true;
    if (!Me.spend(kCoupleHeartPrice, what: 'Couple Heart for Love CP')) return false;
    Me.bag[_key] = 1;
    use(true);
    return true;
  }
}

/// Its card on the CP page and in Store > Cards: the real moving design, the price, then Use / In use.
class CoupleHeartCard extends StatefulWidget {
  const CoupleHeartCard({super.key});
  @override
  State<CoupleHeartCard> createState() => _CoupleHeartCardState();
}

class _CoupleHeartCardState extends State<CoupleHeartCard> {
  Future<void> _tap() async {
    if (CoupleHeart.mine) {
      CoupleHeart.use(!CoupleHeart.on);
      setState(() {});
      toast(context, CoupleHeart.on ? 'Couple Heart is on for your Love CP' : 'Crystal hearts are back on your Love CP');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Buy the Couple Heart?'),
        content: Text('${fmt(kCoupleHeartPrice)} coins. It is yours for good and shows between you and your Love CP.', style: const TextStyle(color: kSub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Buy')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final done = CoupleHeart.buy();
    setState(() {});
    toast(context, done ? 'Couple Heart is yours and on for your Love CP' : 'Not enough gold - open Wallet');
  }

  String get _label => CoupleHeart.on ? 'In use' : CoupleHeart.mine ? 'Use' : fmt(kCoupleHeartPrice);

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => showCpDemo(context, type: 'Couple', couple: true, name: Me.name, pic: Me.thumb,
            button: CoupleHeart.on ? 'Take off' : CoupleHeart.mine ? 'Use' : 'Buy ${fmt(kCoupleHeartPrice)}', make: _tap),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0x99FF4F8B), Color(0xFF1A1424)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            border: Border.all(color: const Color(0xFFFFB3C7), width: 1.2),
          ),
          child: Row(children: [
            SizedBox(width: 150, height: 92, child: FittedBox(child: CpDemo(type: 'Couple', couple: true, name: Me.name, pic: Me.thumb))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Couple Heart', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
                const SizedBox(height: 2),
                const Text('Extra design for your Love CP, instead of the crystal hearts', style: TextStyle(color: kSub, fontSize: 11)),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 34,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kGold, padding: EdgeInsets.zero),
                    onPressed: _tap,
                    child: Text(_label, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      );
}
