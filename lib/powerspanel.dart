// Settings > Powers (owner 2 Jan): everybody who has a post or a power finds everything of it on ONE page - only what belongs
// to the own tags, nothing else - and gives or takes away the posts below the own one right there.
import 'package:flutter/material.dart';

import 'banpower.dart';
import 'me.dart' show Center2, myRoles, roleTag;
import 'official.dart' show ComplaintsPage, isOfficial;
import 'owner.dart' show MyTeamPage, kChain;
import 'ownerplus.dart' show ResellerPage, rolesCan;
import 'posts.dart' show PostRequestsPage;
import 'salarypanel.dart' show SalaryPanelPage;
import 'salarysend.dart' show SalaryInPage, kSellerPosts;
import 'state.dart';
import 'ui.dart';

/// what stands on the page of somebody with these posts
enum Pw { ban, approve, complaints, team, centers, host, seller, salaries }

/// [ban], [approve]: lent by the owner (banpower.dart), no tag brings them
Set<Pw> powersOf(List<String> roles, {bool ban = false, bool approve = false}) => {
      if (ban) Pw.ban,
      if (approve) Pw.approve,
      if (isOfficial(roles)) Pw.complaints,
      if (roles.any(kChain.containsKey)) Pw.team,
      if (roles.isNotEmpty) Pw.centers, // which ones: Center2.of
      if (roles.contains('Host') || roles.contains('Super Host')) Pw.host,
      if (rolesCan(roles, 'resell')) Pw.seller,
      if (roles.any(kSellerPosts.contains)) Pw.salaries,
    };

/// does this person get the page at all?
bool get havePowers => !Me.isOwner && (myRoles().isNotEmpty || BanPower.mine || BanPower.approves);

class PowersPage extends StatelessWidget {
  const PowersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final roles = myRoles(), has = powersOf(roles, ban: BanPower.mine, approve: BanPower.approves);
    void go(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 20, 2, 8), child: Text(t, style: const TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1)));
    Widget tile(IconData i, Color c, String t, String sub, Widget p) => Card(
          color: kCard2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.withValues(alpha: 0.7))),
          child: ListTile(
            leading: CircleAvatar(backgroundColor: c, child: Icon(i, color: Colors.white)),
            title: Text(t, style: const TextStyle(color: kText, fontWeight: FontWeight.w900)),
            subtitle: Text(sub, style: const TextStyle(color: kSub, fontSize: 12.5)),
            trailing: const Icon(Icons.chevron_right_rounded, color: kSub),
            onTap: () => go(p),
          ),
        );
    final rooms = [
      if (rolesCan(roles, 'kick')) 'Kick smaller powers out of any room',
      if (rolesCan(roles, 'mute')) 'Turn off the mic of smaller powers in any room',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Powers', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 6, 14, 30), children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(colors: [Color(0xFF3A2208), Color(0xFF12081F)]),
            border: Border.all(color: kGold),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${Me.name}  -  ID ${Me.shownId}', style: const TextStyle(color: kText, fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            if (roles.isNotEmpty) Wrap(spacing: 6, runSpacing: 6, children: [for (final r in roles) roleTag(r)]),
            const SizedBox(height: 8),
            const Text('Everything your tags allow is on this page. $kSmallPower', style: TextStyle(color: kSub, fontSize: 12.5)),
          ]),
        ),
        head('MY POWERS'),
        if (has.contains(Pw.ban))
          tile(Icons.gavel_rounded, const Color(0xFFB71C1C), 'Ban / unban IDs', 'Look at the proof, then ban, unban, block or unblock an ID', const BanPage()),
        if (has.contains(Pw.approve))
          tile(Icons.how_to_reg_rounded, const Color(0xFF0F8A8A), 'Approve requests', 'Say yes or no to what the app owner gave you', const PostRequestsPage()),
        if (has.contains(Pw.complaints)) tile(Icons.inbox_rounded, const Color(0xFF2476E0), 'Complaints', 'What people wrote - answer, mark solved', const ComplaintsPage()),
        if (has.contains(Pw.centers))
          for (final c in Center2.of(roles)) tile(c.$1, const Color(0xFF7B3CFF), c.$2, 'My team, targets and my part', c.$3),
        if (has.contains(Pw.seller)) tile(Icons.point_of_sale_rounded, const Color(0xFFD9780E), 'Coin Seller', 'Send coins from my reseller stock', const ResellerPage()),
        if (has.contains(Pw.salaries)) tile(Icons.payments_rounded, const Color(0xFF1F8A5B), 'Salaries sent to me', 'Pay the hosts', const SalaryInPage()),
        if (has.contains(Pw.host)) tile(Icons.mic_rounded, const Color(0xFFD8337A), 'Host center', 'My target and salary', const SalaryPanelPage()),
        if (rooms.isNotEmpty) ...[
          head('IN EVERY ROOM'),
          for (final r in rooms)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
              child: Row(children: [
                const Icon(Icons.check_circle_rounded, color: Color(0xFF4CD964), size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text(r, style: const TextStyle(color: kText))),
              ]),
            ),
        ],
        if (has.contains(Pw.team)) ...[
          head('POSTS I CAN GIVE'),
          const MyTeamPage(embed: true),
        ],
      ]),
    );
  }
}
