// Level nameplates (his own animated designs, green keyed out, animated WebP).
// Wealth (sending) level -> dark set (crystal, dragons, skulls, demon, scorpion, cobra, claw, swords).
// Charm (receiving) level -> flower set (crown, fairy, lotus, flamingo, wings, mermaid, bat wing, moon, swan, rose).
// One plate per 10 levels: Lv10-19 = 1 ... Lv100 = 10. Below Lv10: no plate.
import 'package:flutter/material.dart';

int lvPlateTier(int lv) => lv < 10 ? 0 : (lv ~/ 10).clamp(1, 10);

String lvPlateAsset(int tier, {bool charm = false}) =>
    'assets/plate_${charm ? 'receive' : 'send'}_${tier.clamp(1, 10)}.webp';

/// The moving plate with the name in its dark middle. [tier] 1..10.
Widget lvPlateTierView(int tier, String name, {bool charm = false, double height = 44, bool showName = true}) => SizedBox(
      height: height,
      width: height * 2,
      child: Stack(children: [
        Positioned.fill(
            child: Image.asset(lvPlateAsset(tier, charm: charm),
                fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium)),
        if (showName)
          Align(
            alignment: const Alignment(0.24, 0),
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 0.34,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name.isEmpty ? 'Name' : name,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: charm ? const Color(0xFFFFE3F4) : const Color(0xFFFFE6A8),
                        shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
              ),
            ),
          ),
      ]),
    );

/// Plate for a level, or nothing below Lv10.
Widget levelPlate(int lv, String name, {bool charm = false, double height = 44}) {
  final t = lvPlateTier(lv);
  if (t == 0) return const SizedBox.shrink();
  return lvPlateTierView(t, name, charm: charm, height: height);
}

/// All 10 plates of one set; reached ones lit, the rest faded with the level they open at.
Widget lvPlatesGallery(int lv, String name, {bool charm = false}) {
  final cur = lvPlateTier(lv);
  return Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
    for (var t = 1; t <= 10; t++)
      Column(mainAxisSize: MainAxisSize.min, children: [
        Opacity(opacity: t <= cur ? 1 : 0.35, child: lvPlateTierView(t, name, charm: charm, height: 52)),
        Text(t == 10 ? 'Lv.100' : 'Lv.${t * 10}-${t * 10 + 9}',
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: t == cur ? const Color(0xFFF5C04A) : Colors.white60)),
      ]),
  ]);
}
