// AFFI Ludo: my profile with the games I won, and the settings.
import 'package:flutter/material.dart';

import '../cloud.dart';
import '../editprofile.dart' show EditProfilePage;
import '../fx.dart' show svipBadge, vipBadge;
import '../main.dart' show LoginPage;
import '../me.dart' show MeTab, SettingsPage;
import '../owner.dart' show Owner;
import '../state.dart';
import 'art.dart';
import 'home.dart';
import 'play.dart' show HowTo, LudoDialog;
import 'shop.dart';
import 'skins.dart';
import 'wallet.dart';

class LudoProfile extends StatefulWidget {
  const LudoProfile({super.key});
  @override
  State<LudoProfile> createState() => _LudoProfileState();
}

class _LudoProfileState extends State<LudoProfile> {
  Future<void> _go(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final g = LM.stat('g'), w = LM.stat('w');
    Widget st(String t, String v) => Container(
          decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [FittedBox(child: Text(v, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 21))), FittedBox(child: Text(t, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w700)))]),
        );
    return Page3(
      'Profile',
      ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
        Panel3(
          child: Column(children: [
            const SizedBox(height: 16),
            Face(Me.name, Me.thumb, size: 104, crown: LM.worn('crown'), ring: lGold),
            const SizedBox(height: 10),
            GT(Me.name, size: 25),
            Text('ID ${Me.shownId}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [if (Me.vipNow > 0) vipBadge(Me.vipNow), if (Me.svipNow > 0) ...[const SizedBox(width: 6), svipBadge(Me.svipNow)]]),
            const SizedBox(height: 10),
            Row(children: [
              LevelStar(LM.level, size: 46),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(LM.title, style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 17)), const SizedBox(height: 4), ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: LM.levelPart, minHeight: 13, color: const Color(0xFF69F0AE), backgroundColor: const Color(0x88000000)))])),
            ]),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              Row(children: [coinIcon(28), const SizedBox(width: 6), GT(short(LM.coins), size: 21)]),
              Row(children: [gemIcon(28), const SizedBox(width: 6), GT(short(LM.diamonds), size: 21)]),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        Panel3(
          pad: const EdgeInsets.all(12),
          child: GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.7, children: [
            st('Games', '$g'), st('Wins', '$w'), st('Win rate', g == 0 ? '-' : '${w * 100 ~/ g}%'), //
            st('2 player wins', '${LM.stat('w2')}'), st('4 player wins', '${LM.stat('w4')}'), st('Team wins', '${LM.stat('wt')}'), //
            st('With friends', '${LM.stat('wp')}'), st('Tokens killed', '${LM.stat('kills')}'), st('Best row', '${LM.stat('best')}'), //
            st('Biggest win', short(LM.stat('big'))), st('Week points', '${LM.weekPoints}'), st('Dice', '${kDice.where((d) => LM.has('dice', d.id)).length}/${kDice.length}'),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 14, children: [
          Btn3(onTap: () => _go(const EditProfilePage()), child: const GT.white('Edit', edge: Color(0xFF14480A))),
          Btn3(a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), onTap: () => _go(const StylePage(shelf: 'crown')), child: const GT.white('Crowns', edge: Color(0xFF7A1E00))),
          Btn3(a: const Color(0xFF9C8BFF), b: const Color(0xFF4A22C4), onTap: () => _go(const StylePage()), child: const GT.white('My style')),
          Btn3(a: const Color(0xFF7B9BFF), b: const Color(0xFF2B3F9E), onTap: () => _go(Scaffold(appBar: AppBar(title: const Text('Me')), body: const MeTab())), child: GT.white(Me.isOwner ? 'Owner control' : 'More')),
        ]),
      ]),
    );
  }
}

class SettingsBox extends StatefulWidget {
  const SettingsBox({super.key});
  @override
  State<SettingsBox> createState() => _SettingsBoxState();
}

class _SettingsBoxState extends State<SettingsBox> {
  Future<void> _out() async {
    final guest = Cloud.user?.isAnonymous ?? true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => LudoDialog(
        title: 'Log out?',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(guest ? 'This is a guest ID. After logging out it is gone for ever: coins, diamonds and everything on it.' : 'Log in again any time with your Gmail.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Btn3(a: const Color(0xFFFF6B6B), b: const Color(0xFFC62828), onTap: () => Navigator.pop(c, true), child: const Center(child: GT.white('Log out', size: 17, edge: Color(0xFF5C0A0A))))),
            const SizedBox(width: 12),
            Expanded(child: Btn3(onTap: () => Navigator.pop(c), child: const Center(child: GT.white('Stay', size: 17, edge: Color(0xFF14480A))))),
          ]),
        ]),
      ),
    );
    if (yes != true || !mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    try {
      await Owner.setPass('');
      await Cloud.logoutFully().timeout(const Duration(seconds: 12));
    } catch (_) {
      await Me.reset();
    }
    nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (r) => false);
  }

  Widget _sw(String t, String k, IconData i) => SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        secondary: Icon(i, color: Colors.white),
        title: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        value: LM.opt(k),
        activeThumbColor: lGold,
        onChanged: (v) => setState(() => LM.setOpt(k, v)),
      );
  @override
  Widget build(BuildContext context) => LudoDialog(
        title: 'Settings',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _sw('Sounds', 'sound', Icons.volume_up_rounded),
          _sw('Shake', 'vib', Icons.vibration_rounded),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn3(a: const Color(0xFF7B9BFF), b: const Color(0xFF2B3F9E), onTap: () => showDialog(context: context, builder: (_) => const HowTo('ludo', 'classic')), child: const Center(child: GT.white('Rules')))),
            const SizedBox(width: 10),
            Expanded(child: Btn3(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())), child: const Center(child: GT.white('Account', edge: Color(0xFF14480A))))),
          ]),
          const SizedBox(height: 14),
          Btn3(a: const Color(0xFFFF7A7A), b: const Color(0xFFC62828), pad: const EdgeInsets.symmetric(horizontal: 34, vertical: 10), onTap: _out, child: const GT.white('Log out', size: 18, edge: Color(0xFF5C0A0A))),
          const SizedBox(height: 12),
          const Text('For players 18+. Coins and diamonds have no money value and cannot be cashed out. Winning here does not mean winning at real-money games.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11.5)),
        ]),
      );
}
