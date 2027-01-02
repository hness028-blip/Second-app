// The owner opens a user's big profile and finds that person's settings there, the way the own Me page has them (owner
// 2 Jan). Every setting has its own Save button; "Saved" comes only when the server has it (ownedit.dart).
// Not here on purpose: private chats, passwords and PINs.

import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'bubbles.dart' show VipBubble, kBubbleSkins;
import 'cloud.dart';
import 'codeentry.dart' show codeEntryIcon;
import 'cropper.dart';
import 'editprofile.dart' show kCountries;
import 'famcontrol.dart' show FamCut, famNamed, ownerFamSheet;
import 'flavor.dart';
import 'flowfx.dart';
import 'guard.dart' show Guard;
import 'ledger.dart' show Ledger, ReceiptsPage;
import 'liveroom.dart' show LiveRoomPage;
import 'me.dart';
import 'mega.dart' show NameColorPreview;
import 'movdp.dart' show MoveDp;
import 'owner.dart' show kChain, kStaffRoles;
import 'ownedit.dart';
import 'ownerpro.dart' show logMod;
import 'ownerplus.dart' show kFeatureLevel, rolesCan;
import 'cplevelui.dart' show ownerCpLevel;
import 'cplist.dart' show cpLoad, cpSorted;
import 'ownertools.dart' show kStopItems, ownerEndCp, ownerStopSheet;
import 'postframe.dart' show postFramesOf;
import 'powers.dart' show tickPower;
import 'salary.dart' show MicTimePage;
import 'salarypanel.dart' show SalaryPanelPage, centerName, centersOf;
import 'salarysend.dart' show kSellerPosts;
import 'social.dart' show showUserCard;
import 'state.dart';
import 'storeframes.dart';
import 'ui.dart';
import 'userinfo.dart' show showUserInfo;

const _ok = Color(0xFF3DDC97), _bad = Color(0xFFFF6B6B);

/// One setting with its own Save button. Save = something was changed; Saved = the server has it; else the reason in red.
class SaveBox extends StatefulWidget {
  final String title, sub, button;
  final Widget child;
  final bool changed;
  final Future<String> Function() save; // '' = the server has it
  const SaveBox({super.key, required this.title, required this.child, required this.changed, required this.save, this.sub = '', this.button = 'Save'});
  @override
  State<SaveBox> createState() => _SaveBoxState();
}

class _SaveBoxState extends State<SaveBox> {
  bool busy = false, saved = false;
  String err = '';

  Future<void> _go() async {
    setState(() {
      busy = true;
      saved = false;
      err = '';
    });
    String e;
    try {
      e = await widget.save();
    } catch (_) {
      e = 'No answer from the server - try again';
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      err = e;
      saved = e.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = saved && !widget.changed && !busy;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: widget.changed ? kGold : Colors.white12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kGold,
              foregroundColor: Colors.black,
              disabledBackgroundColor: done ? _ok.withValues(alpha: .18) : Colors.white10,
              disabledForegroundColor: done ? _ok : kSub,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: busy || !widget.changed ? null : _go,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (done) const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.check_circle_rounded, size: 16)),
              Text(busy ? 'Saving...' : done ? 'Saved' : widget.button, style: const TextStyle(fontWeight: FontWeight.w900)),
            ]),
          ),
        ]),
        if (widget.sub.isNotEmpty) Text(widget.sub, style: const TextStyle(color: kSub, fontSize: 12)),
        const SizedBox(height: 8),
        Material(type: MaterialType.transparency, child: widget.child),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Not saved: $err', style: const TextStyle(color: _bad, fontWeight: FontWeight.w700))),
      ]),
    );
  }
}

/// a page about one person: their name on top, and a line while something still waits for their phone
class _TheirPage extends StatefulWidget {
  final String title;
  final Their t;
  final Widget child;
  const _TheirPage(this.title, this.t, this.child);
  @override
  State<_TheirPage> createState() => _TheirPageState();
}

class _TheirPageState extends State<_TheirPage> {
  Their get t => widget.t;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = OwnEdit.listen(t, () {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
            Text('${t.name}  -  ID ${t.shownId}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kGold, fontSize: 12, fontWeight: FontWeight.w700)),
          ]),
        ),
        body: Column(children: [
          if (t.wait.isNotEmpty)
            Container(
              width: double.infinity,
              color: const Color(0xFF2A2308),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: const Text('Saved. Name, picture and frame show to everybody now. This line goes when their own phone has it too: in a few seconds if their app is open.', style: TextStyle(color: kGold, fontSize: 12)),
            ),
          Expanded(child: widget.child),
        ]),
      );
}

// ------------------------------------------------------------------ on the big profile

/// Owner only: everything of this person, one tile for each thing. Stands on their big profile.
class OwnerUserPanel extends StatefulWidget {
  final Map<String, dynamic> d;
  const OwnerUserPanel({super.key, required this.d});
  @override
  State<OwnerUserPanel> createState() => _OwnerUserPanelState();
}

class _OwnerUserPanelState extends State<OwnerUserPanel> {
  Their? t;
  String err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => err = '');
    try {
      final x = await Their.load(widget.d);
      if (!x.found) {
        err = 'This ID has no account on the server';
      } else {
        t = x;
      }
    } catch (_) {
      err = 'Settings not loaded - tap to try again';
    }
    if (mounted) setState(() {});
  }

  Future<void> _go(Widget p) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => p));
    if (mounted) setState(() {});
  }

  Widget _tile(IconData ic, String title, String value, Color c, VoidCallback f) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(colors: [c.withValues(alpha: .34), c.withValues(alpha: .12)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            border: Border.all(color: c.withValues(alpha: .7)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(ic, color: Colors.white, size: 23),
            const SizedBox(height: 2),
            FittedBox(child: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5))),
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFFFE9A8), fontSize: 11)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final x = t;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: const Color(0xFF10203F), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE0B354), width: 1.4)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.admin_panel_settings_rounded, color: Color(0xFFFFD45E), size: 20),
          const SizedBox(width: 6),
          const Expanded(child: Text('All settings of this ID (only you see this)', style: TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w900))),
          if (x != null) GestureDetector(onTap: _load, child: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 20)),
        ]),
        const SizedBox(height: 8),
        if (x == null)
          GestureDetector(
            onTap: err.isEmpty ? null : _load,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: err.isEmpty ? const LinearProgressIndicator(minHeight: 2) : Text(err, style: const TextStyle(color: Color(0xFFFFD45E))),
            ),
          )
        else
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 7,
            crossAxisSpacing: 7,
            childAspectRatio: .96,
            children: [
              _tile(Icons.edit_rounded, 'Edit profile', 'name, picture', const Color(0xFFE0B354), () => _go(UserEditPage(x))),
              _tile(Icons.shopping_bag_rounded, 'Bag', '${[for (final k in x.bag.keys) if (x.has(k) || Their.int_(x.bag[k]) < 1000000000 && Their.int_(x.bag[k]) > 0) k].length} things', const Color(0xFF7B3CFF), () => _go(UserBagPage(x))),
              _tile(Icons.filter_frames_rounded, 'Frame', x.worn('frame') == 'none' ? 'off' : x.worn('frame').isEmpty ? 'automatic' : 'on', const Color(0xFFD8337A), () => _go(UserBagPage(x, tab: 1))),
              _tile(Icons.card_giftcard_rounded, 'Gifts', 'got and sent', const Color(0xFFFF7A3D), () => _go(UserGiftsPage(x))),
              _tile(Icons.account_balance_wallet_rounded, 'Wallet', fmt(x.n('gold')), const Color(0xFFC98A1E), () => _go(UserWalletPage(x))),
              _tile(Icons.workspace_premium_rounded, 'VIP / SVIP', x.svip > 0 ? 'SVIP${x.svip}' : x.vip > 0 ? 'VIP${x.vip}' : 'none', const Color(0xFFB05CFF), () => _go(UserVipPage(x))),
              if (!kVibe) _tile(Icons.track_changes_rounded, 'Target', 'and salary', const Color(0xFF2E9E6B), () => _go(SalaryPanelPage(id: x.sid))),
              _tile(Icons.verified_rounded, 'Powers', x.roles.isEmpty ? 'none' : x.roles.first, const Color(0xFFB8860B), () => _go(UserPowersPage(x))),
              _tile(Icons.list_alt_rounded, 'Their options', 'what they can do', const Color(0xFF1FA3B8), () => _go(UserOptionsPage(x))),
              _tile(Icons.settings_rounded, 'Settings', 'on / off', const Color(0xFF5B86D6), () => _go(UserSwitchesPage(x))),
              _tile(Icons.favorite_rounded, 'CP', '${cpLoad(x.w['cpl'], x.w['cps']).length}', const Color(0xFFE0395C), () => _go(UserCpPage(x))),
              _tile(Icons.shield_rounded, 'Family', FamCut.shown(x.s('family')).isEmpty ? 'none' : FamCut.shown(x.s('family')), const Color(0xFF1E8B5E), () async {
                final fam = FamCut.shown(x.s('family')), up = '${x.pub['famUp'] ?? ''}';
                if (fam.isEmpty) return toast(context, '${x.name} is in no family');
                final f = await famNamed(fam, maker: up.isEmpty ? x.sid : up);
                if (context.mounted) await ownerFamSheet(context, f);
              }),
              _tile(Icons.timer_rounded, 'Mic time', 'days, hours', const Color(0xFF4C7DF0), () => _go(MicTimePage(uid: x.uid, title: 'Mic time - ${x.name}'))),
              _tile(Icons.receipt_long_rounded, 'Receipts', 'coins, games', const Color(0xFF1F8A5B), () => _go(ReceiptsPage(of: x.sid))),
              _tile(Icons.block_rounded, 'Stop / warn', 'ID, mic, chat', const Color(0xFFD03A3A), () => ownerStopSheet(context, x.uid, x.name)),
              _tile(Icons.badge_rounded, 'Their card', 'how it looks', const Color(0xFF3FA9F5), () => showUserCard(context, x.card)),
              _tile(Icons.info_rounded, 'User info', 'phone, city', const Color(0xFF0D6EC8), () => showUserInfo(context, {...x.pub, 'uid': x.uid, 'sid': x.sid, 'name': x.name})),
              _tile(Icons.history_rounded, 'My changes', 'the record', const Color(0xFF8A93A8), () => _go(UserLogPage(x))),
            ],
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ edit profile

class UserEditPage extends StatefulWidget {
  final Their t;
  const UserEditPage(this.t, {super.key});
  @override
  State<UserEditPage> createState() => _UserEditPageState();
}

class _UserEditPageState extends State<UserEditPage> {
  Their get t => widget.t;
  late final name = TextEditingController(text: t.name), bio = TextEditingController(text: t.s('bio'));
  late String font = t.s('nf'), gender = t.s('gender'), country = t.s('country'), birthday = t.s('birthday');
  late String pic = t.pic;
  bool close = true, cardOff = false, coverOff = false;

  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<String> _done(Future<String> f) async {
    final e = await f;
    if (e.isEmpty && mounted) setState(() {});
    return e;
  }

  Future<String> _one(String k, Object? v, String what) => _done(OwnEdit.save(t, {k: v}, what));

  Future<void> _pick() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 92);
    if (x == null || !mounted) return;
    final c = await cropPicture(context, await x.readAsBytes(), aspect: 1, outWidth: 512, circle: true);
    if (c == null) return;
    final small = await MoveDp.light(await makeThumb(c));
    if (!mounted) return;
    if (small.isEmpty) return toast(context, 'This picture cannot be used');
    setState(() => pic = small);
  }

  Widget _chips(List<String> l, String now, void Function(String) pick) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final g in l) ChoiceChip(label: Text(g), selected: now == g, selectedColor: kGold.withValues(alpha: .35), onSelected: (_) => setState(() => pick(g))),
      ]);

  @override
  Widget build(BuildContext context) => _TheirPage(
        'Edit profile',
        t,
        ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
          SaveBox(
            title: 'Picture',
            changed: pic != t.pic,
            save: () => _one('pic', pic, pic.isEmpty ? 'removed the picture of' : 'changed the picture of'),
            child: Row(children: [
              Avatar(t.name, pic: pic, size: 76),
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(spacing: 8, children: [
                  OutlinedButton(onPressed: _pick, child: const Text('Other picture')),
                  if (pic.isNotEmpty) OutlinedButton(onPressed: () => setState(() => pic = ''), child: const Text('Remove', style: TextStyle(color: _bad))),
                  if (pic != t.pic) TextButton(onPressed: () => setState(() => pic = t.pic), child: const Text('Back')),
                ]),
              ),
            ]),
          ),
          SaveBox(
            title: 'Name',
            changed: name.text.trim() != t.name,
            save: () => _done(OwnEdit.rename(t, name.text, closeOld: close)),
            child: Column(children: [
              TextField(controller: name, maxLength: 20, onChanged: (_) => setState(() {}), decoration: const InputDecoration(filled: true, isDense: true)),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: close,
                onChanged: (v) => setState(() => close = v ?? true),
                title: const Text('Nobody can take the old name again'),
              ),
            ]),
          ),
          SaveBox(
            title: 'Name style',
            changed: font != t.s('nf'),
            save: () => _one('nf', font, 'changed the name style of'),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              for (final f in const ['', 'Royal', 'GreatVibes', 'Pacifico', 'Lobster', 'Audiowide', 'Bungee', 'Righteous', 'Monoton', 'Anton'])
                ChoiceChip(
                  label: Text(t.name, style: TextStyle(fontFamily: f.isEmpty ? null : f, fontSize: 16)),
                  selected: font == f,
                  selectedColor: kGold.withValues(alpha: .35),
                  onSelected: (_) => setState(() => font = f),
                ),
            ]),
          ),
          SaveBox(
            title: 'About me',
            changed: bio.text.trim() != t.s('bio'),
            save: () => _one('bio', bio.text.trim(), 'changed "About me" of'),
            child: TextField(controller: bio, maxLength: 80, maxLines: 2, onChanged: (_) => setState(() {}), decoration: const InputDecoration(filled: true, isDense: true)),
          ),
          SaveBox(
            title: 'Gender',
            changed: gender != t.s('gender'),
            save: () => _one('gender', gender, 'changed the gender to $gender of'),
            child: _chips(const ['Male', 'Female', 'Other'], gender, (g) => gender = g),
          ),
          SaveBox(
            title: 'Country',
            changed: country != t.s('country'),
            save: () => _one('country', country, 'changed the country to $country of'),
            child: DropdownButton<String>(
              value: kCountries.contains(country) ? country : null,
              isExpanded: true,
              dropdownColor: kCard,
              items: [for (final c in kCountries) DropdownMenuItem(value: c, child: Text(c))],
              onChanged: (v) => setState(() => country = v ?? ''),
            ),
          ),
          SaveBox(
            title: 'Birthday',
            changed: birthday != t.s('birthday'),
            save: () => _one('birthday', birthday, 'changed the birthday to $birthday of'),
            child: OutlinedButton(
              onPressed: () async {
                final now = DateTime.now();
                final last = DateTime(now.year - 18, now.month, now.day), first = DateTime(now.year - 90);
                var at = DateTime.tryParse(birthday) ?? DateTime(now.year - 20);
                if (at.isAfter(last)) at = last;
                if (at.isBefore(first)) at = first;
                final d = await showDatePicker(context: context, initialDate: at, firstDate: first, lastDate: last);
                if (d != null && mounted) setState(() => birthday = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
              },
              child: Text(birthday.isEmpty ? 'Pick a date' : birthday),
            ),
          ),
          if (t.s('cardVid').isNotEmpty || cardOff)
            SaveBox(
              title: 'Own video on the card',
              changed: cardOff && t.s('cardVid').isNotEmpty,
              save: () => _one('card', '', 'removed the card video of'),
              child: SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Take it off'), value: cardOff, onChanged: t.s('cardVid').isEmpty ? null : (v) => setState(() => cardOff = v)),
            ),
          if (t.s('cover').isNotEmpty || coverOff)
            SaveBox(
              title: 'Background pictures',
              sub: 'They are only on their own phone, nobody else sees them',
              changed: coverOff && t.s('cover').isNotEmpty,
              save: () => _one('cover', '', 'removed the background pictures of'),
              child: SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Remove them'), value: coverOff, onChanged: t.s('cover').isEmpty ? null : (v) => setState(() => coverOff = v)),
            ),
        ]),
      );
}

// ------------------------------------------------------------------ bag

final _kBubbleItems = [
  for (final b in kBubbleSkins) Item('bub_${b.id}', b.name, b.id, b.price),
];

/// what a bag key is called
String thingName(String key) {
  for (final l in [kCars, kFrames, kSeats, kWaves, kBadges, kPlates, kNameColorItems, _kBubbleItems]) {
    for (final it in l) {
      if (it.key == key) return it.name;
    }
  }
  return pulseFrameItem(key)?.name ?? key;
}

class UserBagPage extends StatefulWidget {
  final Their t;
  final int tab;
  const UserBagPage(this.t, {super.key, this.tab = 0});
  @override
  State<UserBagPage> createState() => _UserBagPageState();
}

class _UserBagPageState extends State<UserBagPage> {
  static const tabs = ['Car', 'Frame', 'Seat Frame', 'Mic Wave', 'Badge', 'Nameplate', 'Cards', 'Name Colour', 'Bubble'];
  static const slots = ['car', 'frame', 'seat', 'wave', 'badge', 'plate', '', 'ncolor', 'bubble'];
  late int tab = widget.tab;
  bool all = false; // also what they do not have, to give it
  Their get t => widget.t;

  /// (thing, comes free with VIP or a post)
  List<(Item, bool)> _things() {
    final slot = slots[tab];
    final l = switch (slot) {
      'car' => kCars,
      'frame' => [...kFrames, if (!kVibe) ...kStoreFrames],
      'seat' => kSeats,
      'wave' => kWaves,
      'badge' => kBadges,
      'plate' => kPlates,
      'ncolor' => kNameColorItems,
      _ => _kBubbleItems,
    };
    bool free(Item it) => slot == 'bubble' && [for (final b in kBubbleSkins) if (b.id == it.pic) b].any((b) =>
        b.price == 0 && (b.vip == 0 || t.vip >= b.vip || t.svip > 0) && (b.svip == 0 || t.svip >= b.svip));
    final known = {for (final it in l) it.key};
    return [
      if (slot == 'frame') ...[
        if (t.svip > 0) (pulseFrameItem('frame_pulse_svip${t.svip}')!, true),
        if (t.vip > 0) (pulseFrameItem('frame_pulse_vipx${t.vip}')!, true),
        for (final (r, k) in postFramesOf(t.roles)) (Item(k, '$r Frame (post)', k, 0), true),
        for (final k in t.bag.keys)
          if (!known.contains(k) && t.has(k) && k != 'frame_pulse_svip${t.svip}' && k != 'frame_pulse_vipx${t.vip}' && pulseFrameItem(k) != null) (pulseFrameItem(k)!, false),
      ],
      if (slot == 'badge')
        for (final b in kVipBadges)
          if (t.vip >= (b[3] as int) && t.svip >= (b[4] as int)) (Item(b[0] as String, b[1] as String, b[2] as String, 0), true),
      for (final it in l)
        if (free(it)) (it, true) else if (t.has(it.key)) (it, false),
      if (all)
        for (final it in l)
          if (!free(it) && !t.has(it.key)) (it, false),
    ];
  }

  String _wornKey(Item it) => slots[tab] == 'bubble' ? it.pic : it.key;

  Widget _pic(Item it, double size) {
    final slot = slots[tab];
    if (slot == 'badge') return badgeArt(it.pic, size: size);
    if (slot == 'wave') return WaveRing(on: true, size: size * .6, wave: it.key, color: kTeal, child: Avatar(t.name, pic: t.pic, size: size * .6, ring: false));
    if (slot == 'bubble') return VipBubble(tier: 0, skin: it.pic, child: const Text('Hello~', style: TextStyle(fontSize: 13, color: Colors.white)));
    if (slot == 'ncolor') return NameColorPreview(it.key, t.name, size: 15);
    if (it.key.startsWith('frame_pulse_')) return ShelfFrame(it.pic, size: size);
    if (slot == 'frame') return FlowFrame(pic: 'assets/${it.pic}.png', size: size);
    if (it.pic.startsWith('code_')) return codeEntryIcon(it.pic.substring(5), size: size);
    return pic('assets/${it.pic}.png', size);
  }

  Future<void> _open(Item it, bool free) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: kBg,
      isScrollControlled: true,
      builder: (_) => _ThingSheet(t: t, item: it, slot: slots[tab], wornKey: _wornKey(it), free: free, pic: _pic(it, 120)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cards = [for (final c in kCards) (c[0] as String, c[1] as String, c[2] as String), ('card_coupleheart', 'Couple Heart', 'assets/cp_love_beat.webp')];
    final l = tab == 6 ? const <(Item, bool)>[] : _things();
    final worn = tab == 6 ? '' : t.worn(slots[tab]);
    return _TheirPage(
      'Bag',
      t,
      Column(children: [
        TabsBar(tabs, tab, (i) => setState(() => tab = i)),
        if (tab != 6)
          SwitchListTile(dense: true, title: const Text('Show everything, to give them something new'), value: all, onChanged: (v) => setState(() => all = v)),
        if (tab != 6 && worn.isNotEmpty && worn != 'none')
          SaveBox(
            key: ValueKey('off$tab$worn'),
            title: 'In use: ${thingName(slots[tab] == 'bubble' ? 'bub_$worn' : worn)}',
            button: 'Take off',
            changed: true,
            save: () async {
              final e = await OwnEdit.save(t, {'wear.${slots[tab]}': ''}, 'took off "${thingName(slots[tab] == 'bubble' ? 'bub_$worn' : worn)}" of');
              if (mounted && e.isEmpty) setState(() {});
              return e;
            },
            child: const Text('It stays in their bag', style: TextStyle(color: kSub, fontSize: 12)),
          ),
        Expanded(
          child: tab == 6
              ? ListView(children: [
                  for (final c in cards) _CountBox(key: ValueKey(c.$1), t: t, k: c.$1, name: c.$2, pic: c.$3, most: c.$1 == 'card_coupleheart' ? 1 : 99),
                ])
              : l.isEmpty
                  ? Center(child: Text('${t.name} has nothing here', style: const TextStyle(color: kSub)))
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .74),
                      itemCount: l.length,
                      itemBuilder: (_, i) {
                        final (it, free) = l[i];
                        final on = worn == _wornKey(it), days = t.days(it.key);
                        return GestureDetector(
                          onTap: () => _open(it, free),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: on ? kGold : Colors.white12, width: on ? 2 : 1)),
                            child: Column(children: [
                              Expanded(child: Center(child: _pic(it, 80))),
                              Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                              Text(free ? (slots[tab] == 'bubble' ? 'free' : 'free with VIP / post') : days > 0 ? (days > 2000 ? 'for good' : '$days days left') : t.has(it.key) ? 'free with VIP' : 'not theirs',
                                  style: TextStyle(fontSize: 11, color: free || t.has(it.key) ? kTeal : kSub)),
                              if (on) const Text('IN USE', style: TextStyle(fontSize: 10, color: kGold, fontWeight: FontWeight.w900)),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

/// one thing of the bag: how long it is theirs, and in use or not - each with its own Save
class _ThingSheet extends StatefulWidget {
  final Their t;
  final Item item;
  final String slot, wornKey;
  final bool free;
  final Widget pic;
  const _ThingSheet({required this.t, required this.item, required this.slot, required this.wornKey, required this.free, required this.pic});
  @override
  State<_ThingSheet> createState() => _ThingSheetState();
}

class _ThingSheetState extends State<_ThingSheet> {
  Their get t => widget.t;
  int? days; // picked; null = as it is
  late bool on = t.worn(widget.slot) == widget.wornKey;

  @override
  Widget build(BuildContext context) {
    final it = widget.item, k = it.key, was = t.worn(widget.slot) == widget.wornKey, theirs = widget.free || t.has(k);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 14),
          SizedBox(height: 124, child: Center(child: widget.pic)),
          Padding(padding: const EdgeInsets.all(10), child: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17))),
          if (!widget.free)
            SaveBox(
              title: 'How long it is theirs',
              sub: t.days(k) > 2000 ? 'Now: for good' : t.days(k) > 0 ? 'Now: ${t.days(k)} days left' : t.has(k) ? 'Now: free with their VIP' : 'Now: they do not have it',
              changed: days != null,
              save: () async {
                final d = days!;
                final gone = d == 0 && was;
                final e = await OwnEdit.save(t, {'bag.$k': d == 0 ? 0 : nowSec() + d * kDay, if (gone) 'wear.${widget.slot}': ''}, d == 0 ? 'took "${it.name}" from' : 'gave "${it.name}" for $d days to');
                if (e.isEmpty && mounted) {
                  setState(() {
                    days = null;
                    if (gone) on = false;
                  });
                }
                return e;
              },
              child: Wrap(spacing: 6, children: [
                for (final d in [if (t.days(k) > 0) 0, 7, 15, 30, 90, 365, 3650])
                  ChoiceChip(label: Text(d == 0 ? 'Take it away' : d == 3650 ? 'For good' : '$d days'), selected: days == d, selectedColor: kGold.withValues(alpha: .35), onSelected: (v) => setState(() => days = v ? d : null)),
              ]),
            ),
          SaveBox(
            title: 'In use',
            sub: theirs ? '' : 'First give it to them above and press Save',
            changed: on != was && theirs,
            save: () async {
              final e = await OwnEdit.save(t, {'wear.${widget.slot}': on ? widget.wornKey : ''}, on ? 'put on "${it.name}" for' : 'took off "${it.name}" of');
              if (e.isEmpty && mounted) setState(() {});
              return e;
            },
            child: SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(on ? 'They wear it' : 'Not in use'), value: on, onChanged: theirs ? (v) => setState(() => on = v) : null),
          ),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }
}

/// CP cards: how many they have
class _CountBox extends StatefulWidget {
  final Their t;
  final String k, name, pic;
  final int most;
  const _CountBox({super.key, required this.t, required this.k, required this.name, required this.pic, required this.most});
  @override
  State<_CountBox> createState() => _CountBoxState();
}

class _CountBoxState extends State<_CountBox> {
  int get now => Their.int_(widget.t.bag[widget.k]) < 1000000000 ? Their.int_(widget.t.bag[widget.k]) : 0;
  late int n = now;
  @override
  Widget build(BuildContext context) => SaveBox(
        title: widget.name,
        changed: n != now,
        save: () async {
          final e = await OwnEdit.save(widget.t, {'bag.${widget.k}': n}, 'set "${widget.name}" to $n (was $now) for');
          if (e.isEmpty && mounted) setState(() {});
          return e;
        },
        child: Row(children: [
          Image.asset(widget.pic, width: 44, height: 44, gaplessPlayback: true, errorBuilder: (_, __, ___) => const Icon(Icons.style_rounded, color: kGold)),
          const Spacer(),
          IconButton(onPressed: n > 0 ? () => setState(() => n--) : null, icon: const Icon(Icons.remove_circle_outline_rounded)),
          SizedBox(width: 34, child: Text('$n', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          IconButton(onPressed: n < widget.most ? () => setState(() => n++) : null, icon: const Icon(Icons.add_circle_outline_rounded)),
        ]),
      );
}

// ------------------------------------------------------------------ gifts

/// one line of the gift receipts: what, how many for each person, and the price of one
(String, int, int)? giftOf(String text) {
  final m = RegExp(r'^Gift (.+) x(\d+), (\d+) each').firstMatch(text);
  return m == null ? null : (m.group(1)!, int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// gift -> (how many, price of one), from the receipts; [got] = what came to [sid], else what [sid] sent
Map<String, (int, int)> giftSum(List<Map<String, dynamic>> l, String sid, {required bool got}) {
  final m = <String, (int, int)>{};
  for (final d in l) {
    if (d['kind'] != 'Gift') continue;
    final who = [for (final x in (d['who'] as List?) ?? const []) '$x'], mine = '${d['sid']}' == sid, text = '${d['text'] ?? ''}';
    final g = giftOf(text);
    if (g == null || !who.contains(sid)) continue;
    // a gift to oneself counts as got too ('who' holds every ID only once, so the line of names says it)
    if (got && mine && !text.contains('(ID $sid)')) continue;
    if (!got && !mine) continue;
    final to = who.length - 1 + (text.contains('(ID $sid)') ? 1 : 0); // everybody in 'who' but the sender
    final n = got ? g.$2 : g.$2 * (to < 1 ? 1 : to);
    m[g.$1] = ((m[g.$1]?.$1 ?? 0) + n, g.$3);
  }
  return m;
}

/// the gifts this person really got and sent, out of the receipts
class TheirGifts extends StatefulWidget {
  final String sid;
  const TheirGifts({super.key, required this.sid});
  @override
  State<TheirGifts> createState() => _TheirGiftsState();
}

class _TheirGiftsState extends State<TheirGifts> {
  List<Map<String, dynamic>>? l;
  String err = '';
  int max = 300;
  bool got = true, end = false, busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final r = await Ledger.all.where('who', arrayContains: widget.sid).limit(max).get().timeout(const Duration(seconds: 20));
      l = [for (final d in r.docs) d.data()];
      end = r.docs.length < max;
    } catch (_) {
      err = 'Not loaded - tap to try again';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final sum = giftSum(l ?? const [], widget.sid, got: got).entries.toList()..sort((a, b) => (b.value.$1 * b.value.$2).compareTo(a.value.$1 * a.value.$2));
    final path = {for (final g in kGifts) g.name: g.path};
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final v in const [true, false])
          Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(v ? 'Got' : 'Sent'), selected: got == v, onSelected: (_) => setState(() => got = v))),
      ]),
      if (busy) const LinearProgressIndicator(minHeight: 2),
      if (err.isNotEmpty) TextButton(onPressed: _load, child: Text(err)),
      if (!busy && err.isEmpty && sum.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No gifts in the receipts yet', style: TextStyle(color: kSub))),
      if (sum.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('${sum.fold(0, (a, e) => a + e.value.$1)} gifts, worth ${fmt(sum.fold(0, (a, e) => a + e.value.$1 * e.value.$2))} coins', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
        ),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: .74,
        children: [
          for (final e in sum)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(12)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                path[e.key] == null ? const Icon(Icons.card_giftcard_rounded, color: kGold, size: 40) : pic(path[e.key]!, 40),
                Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: kText)),
                Text('x${e.value.$1}', style: const TextStyle(fontSize: 12, color: kGold, fontWeight: FontWeight.w900)),
                Text(fmt(e.value.$2), style: const TextStyle(fontSize: 10, color: kSub)),
              ]),
            ),
        ],
      ),
      if (!busy && !end && l != null)
        TextButton(
            onPressed: () {
              max += 300;
              _load();
            },
            child: const Text('Count older ones too')),
    ]);
  }
}

class UserGiftsPage extends StatelessWidget {
  final Their t;
  const UserGiftsPage(this.t, {super.key});
  @override
  Widget build(BuildContext context) => _TheirPage('Gifts', t, ListView(padding: const EdgeInsets.all(12), children: [TheirGifts(sid: t.sid)]));
}

// ------------------------------------------------------------------ wallet, VIP, powers (the server keeps these itself)

Widget _line(String a, String b) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 7, 18, 7),
      child: Row(children: [
        Expanded(child: Text(a, style: const TextStyle(color: kSub))),
        const SizedBox(width: 10),
        Expanded(child: Text(b, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900))),
      ]),
    );

Widget _head(String t) => Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 6), child: Text(t, style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)));

/// an order to the server with the owner's password; '' = done. [what] goes into the record
Future<String> _order(Their t, String path, Map<String, dynamic> body, String what) async {
  final pw = await OwnEdit.pass();
  if (pw.isEmpty) return 'Open Owner Panel once and put your password';
  final r = await Guard.post(path, {'pass': pw, 'id': t.sid, ...body});
  if (r['ok'] != true) return '${r['error'] ?? 'no answer from the server'}';
  logMod(what, {'name': t.name, 'sid': t.sid, 'uid': t.uid});
  return '';
}

class UserWalletPage extends StatefulWidget {
  final Their t;
  const UserWalletPage(this.t, {super.key});
  @override
  State<UserWalletPage> createState() => _UserWalletPageState();
}

class _UserWalletPageState extends State<UserWalletPage> {
  final amt = TextEditingController();
  bool give = true;
  Their get t => widget.t;

  @override
  void dispose() {
    amt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(amt.text.replaceAll(',', '').trim()) ?? 0;
    return _TheirPage(
      'Wallet',
      t,
      ListView(padding: const EdgeInsets.only(top: 8, bottom: 30), children: [
        _line('Coins', '${t.n('gold')}'),
        _line('Diamonds', '${t.diamonds}'),
        _line('Beans', '${t.n('beans')}'),
        _line('Bought in total', '${t.bought}'),
        _line('Sent (wealth)', '${t.sent}   Lv ${levelOf(t.sent)}'),
        _line('Received (charm)', '${t.received}   Lv ${levelOf(t.received)}'),
        const Padding(padding: EdgeInsets.fromLTRB(18, 0, 18, 12), child: Text('As their phone saved it last', style: TextStyle(color: kSub, fontSize: 12))),
        SaveBox(
          title: give ? 'Give coins' : 'Take coins back',
          sub: 'They are in the account about a minute after their app is open',
          changed: n > 0,
          save: () async {
            final e = await _order(t, '/ban/gold', {'gold': give ? n : -n}, give ? 'gave $n coins to' : 'took $n coins back from');
            if (e.isEmpty) {
              amt.clear(); // never the same coins twice by a second tap
              if (mounted) setState(() {});
            }
            return e;
          },
          child: Column(children: [
            Row(children: [
              ChoiceChip(label: const Text('Give'), selected: give, onSelected: (_) => setState(() => give = true)),
              const SizedBox(width: 8),
              ChoiceChip(label: const Text('Take back'), selected: !give, onSelected: (_) => setState(() => give = false)),
            ]),
            const SizedBox(height: 6),
            TextField(controller: amt, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(filled: true, isDense: true, hintText: 'How many coins')),
          ]),
        ),
        ListTile(
          leading: const Icon(Icons.receipt_long_rounded, color: kGold),
          title: const Text('Where the coins came from and went'),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReceiptsPage(of: t.sid))),
        ),
      ]),
    );
  }
}

class UserVipPage extends StatefulWidget {
  final Their t;
  const UserVipPage(this.t, {super.key});
  @override
  State<UserVipPage> createState() => _UserVipPageState();
}

class _UserVipPageState extends State<UserVipPage> {
  Their get t => widget.t;
  String pick = ''; // 'v3', 's5', '0' = take away
  int days = 30;

  @override
  Widget build(BuildContext context) => _TheirPage(
        'VIP / SVIP',
        t,
        ListView(padding: const EdgeInsets.only(top: 8, bottom: 30), children: [
          _line('VIP now', t.vip > 0 ? 'VIP${t.vip}' : 'none'),
          _line('SVIP now', t.svip > 0 ? 'SVIP${t.svip}' : 'none'),
          const SizedBox(height: 8),
          SaveBox(
            title: 'Give VIP or SVIP',
            sub: 'What they bought or played for themselves stays with them',
            changed: pick.isNotEmpty,
            save: () async {
              final lv = int.parse(pick.substring(pick.length - 1)), v = pick[0] == 'v' ? lv : 0, s = pick[0] == 's' ? lv : 0;
              final e = await _order(t, '/ban/vip', {'vip': v, 'svip': s, 'days': days}, pick == '0' ? 'took the given VIP / SVIP from' : 'gave ${v > 0 ? 'VIP$v' : 'SVIP$s'} for $days days to');
              if (e.isEmpty) {
                final until = nowSec() + days * kDay;
                if (pick == '0') {
                  t.w.addAll({'vipUntil': 0, 'svipUntil': 0});
                } else {
                  t.w.addAll(v > 0 ? {'vip': v, 'vipUntil': until} : {'svip': s, 'svipUntil': until});
                }
                if (mounted) setState(() => pick = '');
              }
              return e;
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, children: [
                for (final k in [for (var i = 1; i <= 8; i++) 'v$i', for (var i = 1; i <= 8; i++) 's$i', '0'])
                  ChoiceChip(
                    label: Text(k == '0' ? 'Take away what you gave' : '${k[0] == 'v' ? 'VIP' : 'SVIP'}${k[1]}'),
                    selected: pick == k,
                    selectedColor: kGold.withValues(alpha: .35),
                    onSelected: (v) => setState(() => pick = v ? k : ''),
                  ),
              ]),
              const SizedBox(height: 6),
              Wrap(spacing: 6, children: [
                for (final d in const [7, 15, 30, 90, 365]) ChoiceChip(label: Text('$d days'), selected: days == d, onSelected: (_) => setState(() => days = d)),
              ]),
            ]),
          ),
        ]),
      );
}

class UserPowersPage extends StatefulWidget {
  final Their t;
  const UserPowersPage(this.t, {super.key});
  @override
  State<UserPowersPage> createState() => _UserPowersPageState();
}

class _UserPowersPageState extends State<UserPowersPage> {
  Their get t => widget.t;
  Set<String>? now; // the server's own list
  final sel = <String>{};
  String err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => err = '');
    try {
      final r = await Guard.post('/ban/staff', {'pass': await OwnEdit.pass()}).timeout(const Duration(seconds: 12));
      if (r['ok'] != true) throw '${r['error'] ?? 'no answer'}';
      now = '${((r['staff'] as Map?) ?? const {})[t.sid] ?? ''}'.split(', ').where((e) => e.isNotEmpty).toSet();
      sel
        ..clear()
        ..addAll(now!);
    } catch (e) {
      err = 'Not loaded: ${e is String ? e : 'no answer from the server'}. Tap to try again';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final n = now;
    return _TheirPage(
      'Powers',
      t,
      ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
        if (n == null) err.isEmpty ? const LinearProgressIndicator(minHeight: 2) : TextButton(onPressed: _load, child: Text(err)),
        if (n != null)
          SaveBox(
            title: 'Powers of this ID',
            sub: n.isEmpty ? 'Now: none' : 'Now: ${n.join(', ')}',
            changed: !(sel.length == n.length && sel.containsAll(n)),
            save: () async {
              final l = sel.toList(), e = await _order(t, '/ban/role', {'roles': l}, l.isEmpty ? 'took all powers from' : 'set the powers ${l.join(', ')} for');
              if (e.isEmpty) {
                now = l.toSet();
                t.pub['roles'] = l;
                // the public card changes at once, also when that person's app is closed
                Cloud.db.collection('pub').doc(t.sid).set({'roles': l}, SetOptions(merge: true)).catchError((_) {});
                if (mounted) setState(() {});
              }
              return e;
            },
            child: Wrap(spacing: 8, children: [
              for (final r in kStaffRoles) FilterChip(label: Text(r), selected: sel.contains(r), selectedColor: kGold.withValues(alpha: .35), onSelected: (v) => setState(() => tickPower(sel, r, v))),
            ]),
          ),
      ]),
    );
  }
}

// ------------------------------------------------------------------ their options

const _kCan = {
  'host': 'Host tools, diamonds from gifts',
  'team': 'My team page',
  'resell': 'Sell coins from the reseller stock',
  'kick': 'Kick smaller posts out of any room',
  'mute': 'Turn off the mic of smaller posts in any room',
  'enterLocked': 'Go into locked rooms without the PIN',
  'closeRoom': 'Close any room',
  'devices': 'See the phones of users',
};

/// the lines this person has on the Me page because of the posts (everybody else has only the ordinary ones)
List<String> menuOf(List<String> roles) => [
      if (roles.contains('Host') || roles.contains('Super Host')) 'Host center (my target)',
      if (!kVibe && roles.isNotEmpty) 'Powers, and in it:',
      for (final c in centersOf(roles, mine: false)) centerName(c),
      roles.any(kChain.containsKey) ? 'My team' : 'Host, Agency, BD: apply',
      if (rolesCan(roles, 'resell')) 'Coin Seller',
      if (!kVibe && roles.any(kSellerPosts.contains)) 'Salaries sent to me (pay the hosts)',
    ];

const _kPlainMenu = 'Level, Receipts, Messages, Edit profile, Bag, My frame, Salary account, Invite friends, Room theme, Medals, Family, CP, My entries, '
    'Salary & target, Mic time, Rewards, Tasks, Leaderboard, Official, Help, Settings, Wallet, Badges, Store, VIP';

class UserOptionsPage extends StatefulWidget {
  final Their t;
  const UserOptionsPage(this.t, {super.key});
  @override
  State<UserOptionsPage> createState() => _UserOptionsPageState();
}

class _UserOptionsPageState extends State<UserOptionsPage> {
  Their get t => widget.t;
  Map<String, dynamic>? stops;
  List<(String, String, String)>? rooms; // id, title, what they are there
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = Cloud.db.collection('rooms');
    try {
      final r = await Future.wait([
        db.where('ownerId', isEqualTo: t.uid).limit(3).get(),
        db.where('sups', arrayContains: t.uid).limit(30).get(),
        db.where('admins', arrayContains: t.uid).limit(30).get(),
      ]).timeout(const Duration(seconds: 15));
      rooms = [
        for (final (i, what) in const ['Owner', 'Supervisor', 'Admin'].indexed)
          for (final d in r[i].docs) (d.id, '${d.data()['title'] ?? ''}', what),
      ];
      stops = (await Cloud.db.collection('restrict').doc(t.uid).get().timeout(const Duration(seconds: 15))).data() ?? {};
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final gif = t.vip >= 6 || t.svip >= 1;
    Widget yes(String s, [bool on = true]) => ListTile(dense: true, visualDensity: VisualDensity.compact, leading: Icon(on ? Icons.check_circle_rounded : Icons.lock_rounded, color: on ? _ok : Colors.white30, size: 20), title: Text(s, style: TextStyle(color: on ? kText : kSub)));
    bool stopped(String k) {
      final v = stops?[k];
      return v is num && (v < 0 || v > now);
    }

    return _TheirPage(
      'Their options',
      t,
      ListView(padding: const EdgeInsets.only(bottom: 30), children: [
        _head('POSTS'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: t.roles.isEmpty ? const Text('No post, an ordinary user', style: TextStyle(color: kSub)) : Wrap(spacing: 6, runSpacing: 6, children: [for (final r in t.roles) roleTag(r)]),
        ),
        _head('WHAT THE POST ALLOWS'),
        for (final f in kFeatureLevel.keys) yes(_kCan[f] ?? f, rolesCan(t.roles, f)),
        _head('EXTRA LINES ON THEIR ME PAGE'),
        for (final m in menuOf(t.roles)) yes(m),
        _head('LINES EVERYBODY HAS'),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: Text(_kPlainMenu, style: TextStyle(color: kSub))),
        _head('FROM VIP / SVIP (${t.svip > 0 ? 'SVIP${t.svip}' : t.vip > 0 ? 'VIP${t.vip}' : 'none'})'),
        yes('Moving picture (GIF)', gif),
        yes('Own video on the profile card', t.svip > 0),
        yes('Free VIP frame', t.vip > 0),
        yes('Free SVIP frame', t.svip > 0),
        yes('Free mic waves: ${t.vip}', t.vip > 0),
        _head('ROOMS'),
        if (rooms == null) Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Text(failed ? 'Not loaded' : 'Loading...', style: const TextStyle(color: kSub))),
        if (rooms?.isEmpty ?? false) const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: Text('No room', style: TextStyle(color: kSub))),
        for (final r in rooms ?? const <(String, String, String)>[])
          ListTile(
            dense: true,
            leading: const Icon(Icons.meeting_room_rounded, color: kGold),
            title: Text(r.$2.isEmpty ? r.$1 : r.$2),
            subtitle: Text(r.$3, style: const TextStyle(color: kSub)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: r.$1))),
          ),
        _head('STOPPED BY YOU'),
        if (stops != null && !kStopItems.any((x) => stopped(x[0] as String))) const Padding(padding: EdgeInsets.symmetric(horizontal: 18), child: Text('Nothing', style: TextStyle(color: kSub))),
        for (final x in kStopItems)
          if (stopped(x[0] as String)) ListTile(dense: true, leading: Icon(x[2] as IconData, color: _bad), title: Text(x[1] as String)),
      ]),
    );
  }
}

// ------------------------------------------------------------------ their switches

/// key, title, what it does, how it stands when they never touched it
const kTheirSwitches = [
  ('bgAudio', 'Audio play outside', 'Room voice keeps playing in the background', true),
  ('dmFriends', 'Messages', 'Only people they follow can message them', true),
  ('showLevels', 'Show my levels', 'Others can see their Wealth and Charm', true),
  ('hideSvip', 'Hide SVIP badge', 'Nobody sees their SVIP', false),
  ('entryStrip', 'Name strip at the entry', 'Their name strip shows when they come into a room', true),
  ('seeEntries', 'See entries of others', 'Entry effects of other people play on their phone', true),
  ('famOnRoom', 'Family on the room', 'The family stands on their room card', false),
];

class UserSwitchesPage extends StatefulWidget {
  final Their t;
  const UserSwitchesPage(this.t, {super.key});
  @override
  State<UserSwitchesPage> createState() => _UserSwitchesPageState();
}

class _UserSwitchesPageState extends State<UserSwitchesPage> {
  final picked = <String, bool>{};
  Their get t => widget.t;

  @override
  Widget build(BuildContext context) => _TheirPage(
        'Settings',
        t,
        ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
          for (final (k, title, sub, def) in kTheirSwitches)
            Builder(builder: (_) {
              final now = t.opts[k] is bool ? t.opts[k] as bool : def, v = picked[k] ?? now;
              return SaveBox(
                key: ValueKey(k),
                title: title,
                sub: sub,
                changed: v != now,
                save: () async {
                  final e = await OwnEdit.save(t, {'opt.$k': v}, 'turned ${v ? 'on' : 'off'} "$title" for');
                  if (e.isEmpty && mounted) setState(() => picked.remove(k));
                  return e;
                },
                child: Align(alignment: Alignment.centerLeft, child: Switch(value: v, activeThumbColor: kGold, onChanged: (x) => setState(() => picked[k] = x))),
              );
            }),
        ]),
      );
}

// ------------------------------------------------------------------ CP and the record

class UserCpPage extends StatefulWidget {
  final Their t;
  const UserCpPage(this.t, {super.key});
  @override
  State<UserCpPage> createState() => _UserCpPageState();
}

class _UserCpPageState extends State<UserCpPage> {
  @override
  Widget build(BuildContext context) {
    final t = widget.t, cps = cpSorted(cpLoad(t.w['cpl'], t.w['cps']));
    return _TheirPage(
      'CP',
      t,
      ListView(children: [
        if (cps.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('No CP', style: TextStyle(color: kSub)))),
        for (final e in cps) ListTile(leading: const Icon(Icons.favorite_rounded, color: Color(0xFFE0395C)), title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(e.type, style: const TextStyle(color: kSub)),
            trailing: kVibe ? null : TextButton(onPressed: () => ownerCpLevel(context, t.uid, t.name, e), child: const Text('Level & colour'))),
        if (cps.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(icon: const Icon(Icons.heart_broken_rounded, color: _bad), label: const Text('End a CP'), onPressed: () => ownerEndCp(context, t.uid, t.name)),
          ),
      ]),
    );
  }
}

/// what the owner (and the staff) changed on this person, newest first
class UserLogPage extends StatelessWidget {
  final Their t;
  const UserLogPage(this.t, {super.key});
  @override
  Widget build(BuildContext context) => _TheirPage(
        'The record',
        t,
        FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
          future: Cloud.db.collection('modlog').where('targetUid', isEqualTo: t.uid).limit(300).get().timeout(const Duration(seconds: 15)),
          builder: (_, s) {
            if (s.hasError) return const Center(child: Text('Not loaded - go back and open it again', style: TextStyle(color: kSub)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            int ms(Map d) => d['at'] is Timestamp ? (d['at'] as Timestamp).millisecondsSinceEpoch : DateTime.now().millisecondsSinceEpoch;
            final l = [for (final d in s.data!.docs) d.data()]..sort((a, b) => ms(b).compareTo(ms(a)));
            if (l.isEmpty) return const Center(child: Text('Nothing yet', style: TextStyle(color: kSub)));
            String two(int n) => n.toString().padLeft(2, '0');
            return ListView(children: [
              for (final d in l)
                Builder(builder: (_) {
                  final at = DateTime.fromMillisecondsSinceEpoch(ms(d));
                  return ListTile(
                    dense: true,
                    title: Text('${d['by']}: ${d['action']} ${d['target']}'),
                    subtitle: Text('${at.day}/${at.month}/${at.year}  ${two(at.hour)}:${two(at.minute)}', style: const TextStyle(color: kSub)),
                  );
                }),
            ]);
          },
        ),
      );
}
