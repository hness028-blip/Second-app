// Edit my whole profile in one place: background pictures, profile picture, name, gender, country,
// birthday and about me (nobody but the owner can be "SHUT UP"; the owner's name stays SHUT UP).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'words.dart';
import 'cloud.dart';
import 'guard.dart' show Guard;
import 'netfix.dart' show NetFix;
import 'me.dart' show MyAvatar, toast;
import 'procard.dart' show CardVideo, CardVideoPage;
import 'social.dart' show picOptions, myCovers, myPublic, publishNow;
import 'state.dart';
import 'ownername.dart';
import 'ownold.dart' show Old;
import 'ui.dart';

const kCountries = [
  'Pakistan', 'India', 'Bangladesh', 'Afghanistan', 'Nepal', 'Sri Lanka', 'United Arab Emirates', 'Saudi Arabia',
  'Qatar', 'Kuwait', 'Oman', 'Bahrain', 'Iraq', 'Iran', 'Turkey', 'Egypt', 'Jordan', 'Lebanon', 'Syria', 'Yemen',
  'Morocco', 'Algeria', 'Tunisia', 'Libya', 'Sudan', 'Nigeria', 'Kenya', 'South Africa', 'United Kingdom', 'Ireland',
  'Germany', 'France', 'Italy', 'Spain', 'Portugal', 'Netherlands', 'Belgium', 'Sweden', 'Norway', 'Denmark', 'Finland',
  'Poland', 'Greece', 'Russia', 'Ukraine', 'Canada', 'United States', 'Mexico', 'Brazil', 'Argentina', 'Colombia',
  'Australia', 'New Zealand', 'China', 'Japan', 'South Korea', 'Malaysia', 'Indonesia', 'Philippines', 'Thailand',
  'Vietnam', 'Singapore', 'Other',
];

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final name = TextEditingController(text: Me.name);
  late final bio = TextEditingController(text: Me.bio);
  final phone = TextEditingController(); // optional; only the app team sees it
  String _phoneWas = '';
  late String gender = Me.gender;
  late String country = Me.country;
  late String birthday = Me.birthday;
  late String font = Me.nameFont;
  String err = '', nameSays = '';
  bool saving = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      _phoneWas = p.getString('myPhone_${Me.uid}') ?? '';
      phone.text = _phoneWas;
    });
  }

  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = name.text.trim();
    if (!Me.isOwner) {
      if (n.length < 2) return setState(() => err = 'Name must have at least 2 letters');
    }
    setState(() {
      saving = true;
      err = nameSays = '';
    });
    var cut = n.length > 20 ? n.substring(0, 20) : n;
    var nameLeft = ''; // why the new name could not be taken; everything else is saved all the same (owner 26 Dec)
    if (!Me.isOwner && cut != Me.name) {
      var e = await Names.take(cut, old: Me.name, ask: true);
      if (e.startsWith('Could not check')) {
        await NetFix.renew(); // the line hangs on a weak net: open it anew and ask once more
        e = await Names.take(cut, old: Me.name, ask: true);
      }
      if (!mounted) return;
      if (e.isNotEmpty) {
        nameLeft = e;
        cut = Me.name;
      }
    }
    if (Me.isOwner) {
      Me.ownerName = n.length > 20 ? n.substring(0, 20) : n; // the owner can change his name too
    } else {
      Me.name = cut;
    }
    final b = bio.text.trim();
    final bio0 = b.length > 80 ? b.substring(0, 80) : b;
    Me.bio = bio0 == Me.bio ? bio0 : Words.open(bio0, where: 'About me (profile)');
    Me.gender = gender;
    Me.country = country;
    Me.birthday = birthday;
    Me.nameFont = font;
    await Me.save();
    final no = phone.text.trim();
    if (no != _phoneWas) {
      try {
        final r = await Guard.post('/ban/myphone', {'dev': Guard.dev, 'id': Me.uid, 'sid': Me.shownId, 'phone': no}).timeout(const Duration(seconds: 12));
        if (r['ok'] == true) {
          _phoneWas = no;
          await (await SharedPreferences.getInstance()).setString('myPhone_${Me.uid}', no);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Phone number not saved: ${r['error'] ?? 'error'}')));
        }
      } catch (_) {}
    }
    // never "Saving..." without end: without an answer the phone sends it by itself as soon as the net is back
    try {
      await Cloud.saveProfile().timeout(const Duration(seconds: 6));
    } catch (_) {}
    try {
      await publishNow().timeout(const Duration(seconds: 6)); // the new name is seen by everybody at once
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      saving = false;
      nameSays = nameLeft;
      if (nameLeft.isNotEmpty) err = Old.isAsk(nameLeft) ? '$nameLeft Everything else is saved.' : 'Everything else is saved. Name: $nameLeft';
    });
    if (nameLeft.isNotEmpty) return; // stays open, so another name can be written
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved')));
    Navigator.pop(context);
  }

  InputDecoration _dec(String h) => InputDecoration(
        labelText: h,
        filled: true,
        fillColor: kCard2,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      );

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(t, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: kSub)),
      );

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final start = DateTime.tryParse(birthday) ?? DateTime(now.year - 20);
    final d = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(now.year - 90),
      lastDate: DateTime(now.year - 18, now.month, now.day),
    );
    if (d != null) {
      setState(() => birthday = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final covers = myCovers();
    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        // background pictures (top of the profile)
        _label('Background pictures'),
        GestureDetector(
          onTap: () => picOptions(context, cover: true, done: () => setState(() {})),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 140,
              color: kCard2,
              child: covers.isEmpty
                  ? const Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.add_photo_alternate_rounded, color: kGold, size: 34),
                      SizedBox(height: 4),
                      Text('Add background', style: TextStyle(color: kSub)),
                    ]))
                  : Stack(fit: StackFit.expand, children: [
                      Image.file(File(covers.last), fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox()),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                          child: Text('${covers.length} - Change', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ]),
            ),
          ),
        ),
        // profile picture
        _label('Profile picture'),
        Row(children: [
          GestureDetector(
            onTap: () => picOptions(context, cover: false, done: () => setState(() {})),
            child: const MyAvatar(size: 72),
          ),
          const SizedBox(width: 14),
          OutlinedButton.icon(
            onPressed: () => picOptions(context, cover: false, done: () => setState(() {})),
            icon: const Icon(Icons.camera_alt_rounded, size: 18),
            label: const Text('Change picture'),
          ),
        ]),
        // my own video or GIF on my profile card (every SVIP)
        _label('My card video'),
        OutlinedButton.icon(
          onPressed: () async {
            if (!CardVideo.may) return toast(context, 'Your own video on the card opens with any SVIP');
            await Navigator.push(context, MaterialPageRoute(builder: (_) => CardVideoPage(me: myPublic())));
            if (mounted) setState(() {});
          },
          icon: Icon(CardVideo.may ? Icons.video_library_rounded : Icons.lock_rounded, size: 18),
          label: Text(Me.cardVid.isEmpty ? 'Put a video or GIF on my card' : 'Change or take off my card video'),
        ),
        _label('Name'),
        TextField(controller: name, maxLength: 20, decoration: _dec('Name'), onChanged: (_) => setState(() {})),
        _label('Name style (font)'),
        // pick a font for your name - shows on mic seats, chat, cards and your profile for everyone
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in const ['', 'Royal', 'GreatVibes', 'Pacifico', 'Lobster', 'Audiowide', 'Bungee', 'Righteous', 'Monoton', 'Anton'])
            GestureDetector(
              onTap: () => setState(() => font = f),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: font == f ? kGold.withValues(alpha: 0.25) : Colors.white10,
                  border: Border.all(color: font == f ? kGold : Colors.white24, width: font == f ? 1.6 : 1),
                ),
                child: Text(name.text.trim().isEmpty ? 'Name' : name.text.trim(),
                    style: TextStyle(fontFamily: f.isEmpty ? null : f, fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              ),
            ),
        ]),
        _label('Gender'),
        Wrap(spacing: 8, children: [
          for (final g in const ['Male', 'Female', 'Other'])
            ChoiceChip(
              label: Text(g),
              selected: gender == g,
              selectedColor: kGold.withValues(alpha: 0.35),
              onSelected: (_) => setState(() => gender = g),
            ),
        ]),
        _label('Country'),
        DropdownButtonFormField<String>(
          value: kCountries.contains(country) ? country : null,
          isExpanded: true,
          dropdownColor: kCard,
          decoration: _dec('Country'),
          items: [for (final c in kCountries) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (v) => setState(() => country = v ?? ''),
        ),
        _label('Birthday'),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _pickBirthday,
          child: InputDecorator(
            decoration: _dec('Birthday'),
            child: Text(birthday.isEmpty ? 'Pick a date' : birthday, style: TextStyle(color: birthday.isEmpty ? kSub : kText)),
          ),
        ),
        _label('About me'),
        TextField(controller: bio, maxLength: 80, maxLines: 2, decoration: _dec('About me')),
        _label('Phone number (optional - only the app team sees it)'),
        TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 18, decoration: _dec('Phone number')),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err, style: TextStyle(color: Old.isAsk(nameSays) && nameSays != Old.refused ? kGold : kPink, fontWeight: FontWeight.w700))),
        const SizedBox(height: 14),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)), onPressed: saving ? null : _save, child: Text(saving ? 'Saving...' : 'Save')),
        const SizedBox(height: 20),
      ]),
    );
  }
}
