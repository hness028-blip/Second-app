// Edit my name and bio (everyone can change their name; nobody but the owner can be "SHUT UP").
import 'package:flutter/material.dart';
import 'cloud.dart';
import 'social.dart' show isOwnerName;
import 'state.dart';
import 'ui.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final name = TextEditingController(text: Me.isOwner ? 'SHUT UP' : Me.name);
  late final bio = TextEditingController(text: Me.bio);
  String err = '';
  bool saving = false;

  @override
  void dispose() {
    name.dispose();
    bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = name.text.trim();
    if (!Me.isOwner) {
      if (n.length < 2) return setState(() => err = 'Name must have at least 2 letters');
      if (isOwnerName(n)) return setState(() => err = 'This name belongs to the owner - choose another');
    }
    setState(() {
      saving = true;
      err = '';
    });
    if (!Me.isOwner) Me.name = n.length > 20 ? n.substring(0, 20) : n;
    final b = bio.text.trim();
    Me.bio = b.length > 80 ? b.substring(0, 80) : b;
    await Me.save();
    await Cloud.saveProfile();
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved - everyone sees the new name')));
    Navigator.pop(context);
  }

  InputDecoration _dec(String h) => InputDecoration(
        labelText: h,
        filled: true,
        fillColor: kCard2,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.w900))),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: name, maxLength: 20, enabled: !Me.isOwner, decoration: _dec('Name')),
          const SizedBox(height: 8),
          TextField(controller: bio, maxLength: 80, maxLines: 2, decoration: _dec('About me')),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(err, style: const TextStyle(color: kPink))),
          const SizedBox(height: 14),
          FilledButton(onPressed: saving ? null : _save, child: Text(saving ? 'Saving...' : 'Save')),
        ]),
      );
}
