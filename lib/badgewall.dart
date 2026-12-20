// Me > Badges: my badge wall (not a shop). Shows every badge by kind - VIP, SVIP, free with VIP,
// gem badges - with what is unlocked, and lets me wear one. Buying stays in the Store.
import 'package:flutter/material.dart';

import 'me.dart' show kBadges, kVipBadges, badgeArt, StorePage, toast;
import 'state.dart';
import 'ui.dart';

class BadgesPage extends StatefulWidget {
  const BadgesPage({super.key});
  @override
  State<BadgesPage> createState() => _BadgesPageState();
}

class _BadgesPageState extends State<BadgesPage> {
  int tab = 0;
  static const tabs = ['My badges', 'VIP', 'SVIP', 'Free with VIP', 'Gem badges'];

  Future<void> _wear(String key) async {
    Me.badge = Me.badge == key ? '' : key;
    await Me.save();
    if (!mounted) return;
    toast(context, Me.badge.isEmpty ? 'Badge taken off' : 'Badge on - people see it on your card');
    setState(() {});
  }

  /// one badge tile: picture, name, and what it needs
  Widget tile(String pic, String name, String need, bool open, {String? key, bool asset = false}) {
    final worn = key != null && Me.badge == key;
    return GestureDetector(
      onTap: () {
        if (key == null) return;
        if (open) {
          _wear(key);
        } else {
          toast(context, need);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(colors: [Color(0xFF2A1F45), Color(0xFF120E20)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: worn ? kGold : (open ? const Color(0x667B3CFF) : Colors.white10), width: worn ? 2 : 1),
        ),
        child: Column(children: [
          Expanded(
            child: Opacity(
              opacity: open ? 1 : 0.35,
              child: Center(child: asset ? Image.asset('assets/$pic.png', fit: BoxFit.contain) : badgeArt(pic, size: 80)),
            ),
          ),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
          Text(worn ? 'Wearing' : (open ? (key != null ? 'Tap to wear' : 'Unlocked') : need),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: worn ? kGold : (open ? const Color(0xFF8BE9B4) : kSub), fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }

  Widget grid(List<Widget> kids) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
        children: kids,
      );

  List<Widget> _vipFree() => [
        for (final b in kVipBadges)
          tile(b[2] as String, b[1] as String, (b[4] as int) > 0 ? 'Needs SVIP${b[4]}' : 'Needs VIP${b[3]}',
              Me.vipNow >= (b[3] as int) && Me.svipNow >= (b[4] as int) && ((b[3] as int) > 0 || Me.svipNow > 0),
              key: b[0] as String),
      ];

  List<Widget> _gems({bool onlyMine = false}) => [
        for (final it in kBadges)
          if (!onlyMine || Me.owned(it.key) || Me.isOwner)
            tile(it.pic, it.name, 'Buy in Store', Me.owned(it.key) || Me.isOwner, key: it.key),
      ];

  @override
  Widget build(BuildContext context) {
    Widget body;
    switch (tab) {
      case 1:
        body = grid([
          for (var l = 1; l <= 8; l++) tile('badge_vip$l', 'VIP$l', 'Needs VIP$l', Me.vipNow >= l, asset: true),
        ]);
      case 2:
        body = grid([
          for (var l = 1; l <= 8; l++) tile('badge_svip$l', 'SVIP$l', 'Needs SVIP$l', Me.svipNow >= l, asset: true),
        ]);
      case 3:
        body = grid(_vipFree());
      case 4:
        body = grid(_gems());
      default:
        final mine = [
          if (Me.vipNow > 0) tile('badge_vip${Me.vipNow}', 'VIP${Me.vipNow}', '', true, asset: true),
          if (Me.svipNow > 0) tile('badge_svip${Me.svipNow}', 'SVIP${Me.svipNow}', '', true, asset: true),
          ..._vipFree().whereIndexed((i) {
            final b = kVipBadges[i];
            return Me.vipNow >= (b[3] as int) && Me.svipNow >= (b[4] as int) && ((b[3] as int) > 0 || Me.svipNow > 0);
          }),
          ..._gems(onlyMine: true),
        ];
        body = mine.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(30),
                child: Text('No badges yet. Get VIP, or buy one in the Store.', textAlign: TextAlign.center, style: TextStyle(color: kSub)),
              )
            : grid(mine);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Badges'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StorePage())).then((_) => setState(() {})),
            icon: const Icon(Icons.storefront_rounded, size: 18),
            label: const Text('Store'),
          ),
        ],
      ),
      body: ListView(children: [
        SizedBox(
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), children: [
            for (var i = 0; i < tabs.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(tabs[i], style: const TextStyle(fontSize: 12)),
                  selected: tab == i,
                  onSelected: (_) => setState(() => tab = i),
                ),
              ),
          ]),
        ),
        body,
      ]),
    );
  }
}

extension _Idx<T> on List<T> {
  Iterable<T> whereIndexed(bool Function(int i) f) sync* {
    for (var i = 0; i < length; i++) {
      if (f(i)) yield this[i];
    }
  }
}
