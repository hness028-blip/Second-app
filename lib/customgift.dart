// Custom gifts (owner 23 Dec): from ID level 20 a person makes a gift with their own picture and their own name for
// 20,000 gold. It then sits in the gift panel > Custom for everybody. cgifts/<key>: name, pic, price, uid, sid, by, at.
// One name = one gift in the whole app.
// The maker changes or deletes the own gift (owner 1 Jan) on the page behind the Custom Gift banner or with the three dots in
// the gift panel; changing is free. The app owner can do it with everybody's gifts.
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'words.dart';
import 'cloud.dart';
import 'cropper.dart' show cropPicture;
import 'flavor.dart';
import 'gifpic.dart';
import 'movingpic.dart';
import 'me.dart' show fmt, toast;
import 'picguard.dart' show pictureIsClean;
import 'state.dart';
import 'ui.dart';

const kCustomGiftLevel = 20;
const kCustomGiftCost = 20000 * kCoinX;
const _prices = [99, 520, 999, 1999, 4999, 9999]; // base prices (Gift multiplies by kCoinX); under the worldwide price

class CustomGifts {
  static final list = <Map<String, dynamic>>[]; // mine first, then the newest ones
  static DateTime _at = DateTime(2000);
  static final _asked = <String, Future<bool>>{};

  static String clean(String s) => s.replaceAll(RegExp(r'[^\p{L}\p{M}\p{N} ]', unicode: true), '').replaceAll(RegExp(r'\s+'), ' ').trim();
  static String keyOf(String name) => clean(name).toLowerCase().replaceAll(' ', '_');

  static bool _add(Map<String, dynamic> d, String key) {
    final name = (d['name'] ?? '').toString();
    if (name.isEmpty || d['off'] == true) return false;
    try {
      kCustomGiftPic[key] = base64Decode((d['pic'] ?? '').toString());
    } catch (_) {
      return false;
    }
    kCustomGift[name] = Gift(name, 'cg/$key', ((d['price'] as num?) ?? 99).toInt(), 'Custom');
    return true;
  }

  static Future<void> load({bool force = false}) async {
    if (!force && DateTime.now().difference(_at).inMinutes < 5) return;
    final col = Cloud.db.collection('cgifts');
    final u = Cloud.user?.uid ?? '';
    final got = <String, Map<String, dynamic>>{};
    final mine = await col.where('uid', isEqualTo: u).limit(20).get().timeout(const Duration(seconds: 12));
    for (final d in mine.docs) {
      got[d.id] = d.data();
    }
    final all = await col.orderBy('at', descending: true).limit(40).get().timeout(const Duration(seconds: 12));
    for (final d in all.docs) {
      got.putIfAbsent(d.id, () => d.data());
    }
    list.clear();
    got.forEach((k, d) {
      if (_add(d, k)) list.add({...d, 'key': k}..remove('pic'));
    });
    _at = DateTime.now();
  }

  /// somebody sent a custom gift this phone has not seen yet
  static Future<bool> fetch(String name) {
    if (kCustomGift.containsKey(name)) return Future.value(true);
    return _asked[name] ??= () async {
      try {
        final k = keyOf(name);
        final s = await Cloud.db.collection('cgifts').doc(k).get().timeout(const Duration(seconds: 10));
        return s.data() != null && _add(s.data()!, k);
      } catch (_) {
        _asked.remove(name); // asked again next time
        return false;
      }
    }();
  }

  static bool isMine(Map<String, dynamic> d) => (d['uid'] ?? '') == (Cloud.user?.uid ?? '-');
  static bool mayEdit(Map<String, dynamic> d) => isMine(d) || Me.isOwner;

  /// this phone shows a new or changed gift at once; [old] = its key before the change
  static void put(Map<String, dynamic> d, String key, {String? old}) {
    final i = old == null ? -1 : list.indexWhere((e) => e['key'] == old);
    if (old != null) _forget(old);
    if (_add(d, key)) list.insert(i < 0 ? 0 : i, {...d, 'key': key}..remove('pic'));
  }

  /// what a change makes of the stored gift: maker and day stay
  static Map<String, dynamic> changed(Map<String, dynamic> was, {required String name, required int price, Uint8List? art}) =>
      {...was, 'name': name, 'price': price, if (art != null) 'pic': base64Encode(art)};

  /// '' = saved, else why not. A new name moves the gift to its new key in one step, so no name is ever lost or doubled.
  static Future<String> edit(String key, {required String name, required int price, Uint8List? art}) async {
    final col = Cloud.db.collection('cgifts');
    final from = col.doc(key), k2 = keyOf(name), to = col.doc(k2);
    Map<String, dynamic>? now;
    final why = await Cloud.db.runTransaction<String>((t) async {
      final was = (await t.get(from)).data();
      if (was == null) return 'This gift is already deleted';
      if (!mayEdit(was)) return 'Only its maker can change this gift';
      if (k2 != key && (await t.get(to)).exists) return 'This name is taken - try another one';
      now = changed(was, name: name, price: price, art: art);
      t.set(to, now!);
      if (k2 != key) t.delete(from);
      return '';
    }).timeout(const Duration(seconds: 20));
    if (why.isEmpty) put(now!, k2, old: key);
    return why;
  }

  static Future<void> remove(String key) async {
    await Cloud.db.collection('cgifts').doc(key).delete().timeout(const Duration(seconds: 20));
    _forget(key);
  }

  static void _forget(String key) {
    final n = list.where((e) => e['key'] == key).map((e) => (e['name'] ?? '').toString()).toList();
    list.removeWhere((e) => e['key'] == key);
    for (final x in n) {
      kCustomGift.remove(x);
      _asked.remove(x);
    }
  }
}

/// asks first, then deletes; true = it is gone
Future<bool> deleteGift(BuildContext context, Map<String, dynamic> d) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: Text('Delete "${d['name']}"?'),
      content: Text('Made by ${d['by'] ?? ''} (ID ${d['sid'] ?? ''}). It leaves the gift panel for everybody. The $kCoinName paid for it do not come back.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
      ],
    ),
  );
  if (yes != true) return false;
  try {
    await CustomGifts.remove(d['key'].toString());
    if (context.mounted) toast(context, 'Deleted');
    return true;
  } catch (_) {
    if (context.mounted) toast(context, 'Not deleted - try again');
    return false;
  }
}

Future<bool> editGift(BuildContext context, Map<String, dynamic> d) async =>
    await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => MakeGiftPage(edit: d))) == true;

/// the Custom tab of the gift panel
class CustomGiftGrid extends StatefulWidget {
  final Gift? sel;
  final void Function(Gift? g) pick; // null = the picked gift is gone
  const CustomGiftGrid({super.key, required this.sel, required this.pick});
  @override
  State<CustomGiftGrid> createState() => _CustomGiftGridState();
}

class _CustomGiftGridState extends State<CustomGiftGrid> {
  bool busy = true, failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([bool force = false]) async {
    try {
      await CustomGifts.load(force: force);
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _menu(Map<String, dynamic> d) async {
    if (!CustomGifts.mayEdit(d)) {
      toast(context, 'Made by ${d['by'] ?? ''} (ID ${d['sid'] ?? ''})');
      return;
    }
    final act = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(backgroundColor: kCard, title: Text(d['name'].toString()), children: [
        SimpleDialogOption(
            onPressed: () => Navigator.pop(c, 'edit'),
            child: const Row(children: [Icon(Icons.edit_rounded, color: kGold), SizedBox(width: 12), Text('Edit')])),
        SimpleDialogOption(
            onPressed: () => Navigator.pop(c, 'delete'),
            child: const Row(children: [Icon(Icons.delete_rounded, color: Colors.redAccent), SizedBox(width: 12), Text('Delete')])),
      ]),
    );
    if (act == null || !mounted) return;
    final was = widget.sel?.name == d['name'];
    final i = CustomGifts.list.indexWhere((e) => e['key'] == d['key']);
    final ok = act == 'edit' ? await editGift(context, d) : await deleteGift(context, d);
    if (!mounted) return;
    setState(() {});
    // the picked gift follows the change, so an old price or a deleted gift is never sent
    if (ok && was) widget.pick(act == 'edit' && i >= 0 && i < CustomGifts.list.length ? kCustomGift[CustomGifts.list[i]['name']] : null);
  }

  @override
  Widget build(BuildContext context) {
    Widget box(Widget child, {bool on = false, VoidCallback? tap, VoidCallback? hold}) => GestureDetector(
          onTap: tap,
          onLongPress: hold,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: on ? const Color(0x33FFD45E) : const Color(0xFF231E2C),
              border: Border.all(color: on ? const Color(0xFFFFD45E) : Colors.transparent, width: 1.5),
            ),
            padding: const EdgeInsets.all(4),
            child: child,
          ),
        );
    return GridView.count(crossAxisCount: 4, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.82, children: [
      box(
        const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add_circle_rounded, size: 40, color: kGold),
          SizedBox(height: 4),
          Text('Make mine', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
          Text('Level $kCustomGiftLevel+', style: TextStyle(fontSize: 10, color: kGold)),
        ]),
        tap: () async {
          final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const MakeGiftPage()));
          if (ok == true && mounted) setState(() {}); // put() already has it in the list
        },
      ),
      if (busy) const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      if (!busy && failed)
        box(const Center(child: Text('No answer - tap to try again', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: kSub))), tap: () => _load(true)),
      for (final d in CustomGifts.list)
        if (kCustomGift[d['name']] != null)
          box(
            Stack(children: [
              Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  pic(kCustomGift[d['name']]!.path, 50),
                  const SizedBox(height: 2),
                  Text(d['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                  Text('${kCustomGift[d['name']]!.price}', style: const TextStyle(fontSize: 10, color: kGold)),
                ]),
              ),
              if (CustomGifts.mayEdit(d))
                Positioned(
                  top: 0,
                  right: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _menu(d),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.topRight,
                      child: Container(
                        decoration: const BoxDecoration(color: Color(0xCC000000), shape: BoxShape.circle),
                        padding: const EdgeInsets.all(2),
                        child: const Icon(Icons.more_vert_rounded, size: 16, color: Colors.white),
                      ),
                    ),
                  ),
                ),
            ]),
            on: widget.sel?.name == d['name'],
            tap: () => widget.pick(kCustomGift[d['name']]!),
            hold: () => _menu(d),
          ),
    ]);
  }
}

class MakeGiftPage extends StatefulWidget {
  final Map<String, dynamic>? edit; // a gift from CustomGifts.list to change; null = make a new one
  const MakeGiftPage({super.key, this.edit});
  @override
  State<MakeGiftPage> createState() => _MakeGiftPageState();
}

class _MakeGiftPageState extends State<MakeGiftPage> {
  late final Map<String, dynamic>? was = widget.edit;
  late final name = TextEditingController(text: (was?['name'] ?? CustomGifts.clean(Me.name).characters.take(16)).toString());
  late Uint8List? art = was == null ? null : kCustomGiftPic[was!['key']];
  late final Uint8List? _art0 = art;
  late int price = ((was?['price'] as num?) ?? 520).toInt();
  bool loading = true, failed = false; // the list of my gifts
  bool busy = false;
  String note = '';

  int get _lv => Me.isOwner ? 100 : levelOf(Me.wealth);

  @override
  void initState() {
    super.initState();
    _art0; // the picture as it is now, kept before a new one is picked
    if (was == null) _load();
  }

  Future<void> _load() async {
    try {
      await CustomGifts.load();
      failed = false;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _photo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 92);
    if (x == null || !mounted) return;
    final cut = await cropPicture(context, await x.readAsBytes(), aspect: 1, outWidth: 320);
    if (cut == null) return;
    final j = await compute(photoJpeg, (cut, 300, 60 * 1024));
    if (mounted) setState(() => j == null ? note = 'This picture could not be used - try another one' : art = j);
  }

  Future<void> _gif() async {
    if (!Me.canGif) {
      toast(context, 'A moving (GIF) gift opens at VIP6 or any SVIP');
      return;
    }
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['gif'], withData: true);
    final data = r?.files.single.bytes;
    if (data == null || !mounted) return;
    if (data.length > 40 * 1024 * 1024) {
      toast(context, 'GIF too big (max 40 MB)');
      return;
    }
    setState(() => note = 'Making it small...');
    final g = await movingSquare(data, 110 * 1024);
    if (mounted) {
      setState(() {
        note = g == null ? 'This GIF is too long - try a shorter one' : '';
        if (g != null) art = g;
      });
    }
  }

  Future<void> _make() async {
    final n = CustomGifts.clean(name.text);
    final renamed = was == null || n != was!['name'];
    if (was == null && _lv < kCustomGiftLevel) return setState(() => note = 'Your ID level is $_lv - this opens at level $kCustomGiftLevel');
    if (art == null) return setState(() => note = 'Pick a picture first');
    if (n.characters.length < 2) return setState(() => note = 'Write a name (letters and numbers)');
    if (renamed && !Me.isOwner && Words.hasMine(n)) return setState(() => note = 'This name belongs to the owner - choose another');
    if (renamed && Words.hasOfficial(n)) Words.tell(n, where: 'Name of an own gift', what: 'the word "official"');
    if (kGifts.any((g) => g.name.toLowerCase() == n.toLowerCase())) return setState(() => note = 'A gift with this name is already in the app');
    if (was == null && !Me.isOwner && Me.goldNow < kCustomGiftCost) return setState(() => note = 'Not enough $kCoinName (needs ${fmt(kCustomGiftCost)})');
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final newArt = was == null || !identical(art, _art0);
      final stills = newArt ? await gifStills(art!) : const <Uint8List>[]; // a moving picture is checked by two of its frames
      for (final p in !newArt ? const <Uint8List>[] : stills.isEmpty ? [art!] : stills) {
        if (!mounted) return;
        if (!await pictureIsClean(context, p, where: 'custom gift')) {
          if (mounted) setState(() => busy = false);
          return;
        }
      }
      if (was != null) {
        final why = await CustomGifts.edit(was!['key'].toString(), name: n, price: price, art: newArt ? art : null);
        if (!mounted) return;
        if (why.isNotEmpty) {
          setState(() {
            busy = false;
            note = why;
          });
          return;
        }
        toast(context, 'Saved');
        Navigator.pop(context, true);
        return;
      }
      final key = CustomGifts.keyOf(n);
      final ref = Cloud.db.collection('cgifts').doc(key);
      final d = {'name': n, 'pic': base64Encode(art!), 'price': price, 'uid': Cloud.user?.uid ?? '', 'sid': Me.shownId, 'by': Me.name};
      final ok = await Cloud.db.runTransaction<bool>((t) async {
        if ((await t.get(ref)).exists) return false;
        t.set(ref, {...d, 'at': FieldValue.serverTimestamp()});
        return true;
      }).timeout(const Duration(seconds: 20));
      if (!ok) {
        if (mounted) setState(() { busy = false; note = 'This name is taken - try another one'; });
        return;
      }
      Me.spend(kCustomGiftCost, what: 'Own gift "$n" made'); // paid only after the gift is really saved
      CustomGifts.put(d, key);
      if (!mounted) return;
      toast(context, 'Your gift "$n" is ready - gift panel > Custom');
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() { busy = false; note = was == null ? 'No answer from the server - nothing was taken. Try again.' : 'No answer from the server - try again.'; });
    }
  }

  Widget _row(Map<String, dynamic> d) {
    final g = kCustomGift[d['name']];
    if (g == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        pic(g.path, 50),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('${fmt(g.price)} $kCoinName', style: const TextStyle(color: kGold, fontSize: 12)),
            if (!CustomGifts.isMine(d))
              Text('${d['by'] ?? ''} (ID ${d['sid'] ?? ''})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kSub, fontSize: 11)),
          ]),
        ),
        IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_rounded, color: kGold),
            onPressed: () async {
              await editGift(context, d);
              if (mounted) setState(() {});
            }),
        IconButton(
            tooltip: 'Delete',
            icon: const Icon(Icons.delete_rounded, color: Colors.redAccent),
            onPressed: () async {
              await deleteGift(context, d);
              if (mounted) setState(() {});
            }),
      ]),
    );
  }

  List<Widget> _gifts() {
    const head = TextStyle(fontWeight: FontWeight.w900, fontSize: 16);
    final mine = CustomGifts.list.where(CustomGifts.isMine).toList();
    final others = Me.isOwner ? CustomGifts.list.where((d) => !CustomGifts.isMine(d)).toList() : const <Map<String, dynamic>>[];
    return [
      if (loading) const Padding(padding: EdgeInsets.only(bottom: 12), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      if (!loading && failed) TextButton(onPressed: _load, child: const Text('My gifts: no answer - tap to try again')),
      if (mine.isNotEmpty) ...[const Text('My gifts', style: head), const SizedBox(height: 8), for (final d in mine) _row(d), const SizedBox(height: 12)],
      if (others.isNotEmpty) ...[
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          shape: const Border(),
          title: Text("Everybody's gifts (${others.length})", style: head),
          children: [for (final d in others) _row(d)],
        ),
        const SizedBox(height: 12),
      ],
      if (mine.isNotEmpty || others.isNotEmpty) ...[const Text('Make a new one', style: head), const SizedBox(height: 6)],
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(was == null ? 'Make my own gift' : 'Edit gift')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          if (was == null) ..._gifts(),
          if (was != null)
            const Text('Changing the picture, the name or the price is free.', style: TextStyle(color: kSub))
          else
          Text('For ID level $kCustomGiftLevel and up. It costs ${fmt(kCustomGiftCost)} $kCoinName once, then everybody can send it. You are level $_lv.', style: const TextStyle(color: kSub)),
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 150,
              height: 150,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), color: kCard2, border: Border.all(color: kGold, width: 2)),
              child: art == null ? const Icon(Icons.card_giftcard_rounded, size: 70, color: kGold) : Image.memory(art!, fit: BoxFit.cover, gaplessPlayback: true),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: OutlinedButton.icon(onPressed: busy ? null : _photo, icon: const Icon(Icons.photo_rounded), label: const Text('Photo'))),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(onPressed: busy ? null : _gif, icon: Icon(Me.canGif ? Icons.gif_box_rounded : Icons.lock_rounded), label: const Text('GIF'))),
          ]),
          const SizedBox(height: 14),
          TextField(controller: name, maxLength: 16, decoration: const InputDecoration(labelText: 'Name of the gift', filled: true)),
          const Text('Price to send it', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in {..._prices, price}) ChoiceChip(label: Text(fmt(p * kCoinX)), selected: price == p, onSelected: (_) => setState(() => price = p)),
          ]),
          const SizedBox(height: 18),
          FilledButton(onPressed: busy ? null : _make, child: Text(was != null ? (busy ? 'Saving...' : 'Save') : busy ? 'Making it...' : 'Make it for ${fmt(kCustomGiftCost)} $kCoinName')),
          if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(note, style: const TextStyle(color: kGold, fontWeight: FontWeight.w700))),
        ]),
      );
}
