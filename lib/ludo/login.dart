// AFFI Ludo: first picture and the login.
import 'package:flutter/material.dart';

import 'art.dart';

class LudoSplash extends StatelessWidget {
  const LudoSplash(this.a, {super.key});
  final Animation<double> a;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: ThemeBg(
          'home',
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: Image.asset('assets/ludo/name.webp', width: MediaQuery.of(context).size.width * .8)),
            const SizedBox(height: 46),
            SizedBox(width: 190, child: AnimatedBuilder(animation: a, builder: (_, __) => ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: a.value, minHeight: 14, color: lGold, backgroundColor: const Color(0x88000000))))),
          ]),
        ),
      );
}

class LudoLogin extends StatelessWidget {
  const LudoLogin({super.key, required this.busy, required this.google, required this.guest, required this.owner});
  final bool busy;
  final VoidCallback google, guest, owner;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: ThemeBg(
          'home',
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Column(children: [
                const Spacer(),
                // the owner's door: hold the logo
                GestureDetector(onLongPress: owner, child: Image.asset('assets/ludo/name.webp', width: MediaQuery.of(context).size.width * .78)),
                const Spacer(),
                if (busy) const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(color: lGold)),
                Btn3(a: Colors.white, b: const Color(0xFFDCE4F5), edge: Colors.white, r: 26, onTap: busy ? null : google, child: const Center(child: Text('G   Continue with Google', style: TextStyle(fontFamily: kFont, color: Color(0xFF1F3B8F), fontSize: 19)))),
                const SizedBox(height: 18),
                Btn3(r: 26, onTap: busy ? null : guest, child: const Center(child: GT.white('Play as guest', size: 21, edge: Color(0xFF14480A)))),
                const SizedBox(height: 12),
                const Text('A guest ID lives only on this phone: deleting the app loses it', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 12)),
                const Spacer(),
                const Text('18+ only. By entering you accept the Terms and Privacy Policy. Coins and diamonds have no money value.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11)),
                const SizedBox(height: 14),
              ]),
            ),
          ),
        ),
      );
}
