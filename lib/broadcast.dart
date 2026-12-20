// App-wide announcement from the app owner: shows on top of every screen for everyone online.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'state.dart';

class BroadcastBanner extends StatefulWidget {
  const BroadcastBanner({super.key});
  @override
  State<BroadcastBanner> createState() => _BroadcastBannerState();
}

class _BroadcastBannerState extends State<BroadcastBanner> {
  StreamSubscription? _sub;
  Timer? _wait, _hide;
  String _text = '';
  int _seen = 0;

  @override
  void initState() {
    super.initState();
    _wait = Timer.periodic(const Duration(seconds: 5), (_) => _start());
  }

  Future<void> _start() async {
    if (_sub != null || Cloud.user == null) return;
    _wait?.cancel();
    final p = await SharedPreferences.getInstance();
    _seen = p.getInt('bcSeen') ?? 0;
    _sub = Cloud.db.collection('broadcast').doc('now').snapshots().listen((s) async {
      final d = s.data();
      if (d == null) return;
      final at = d['at'];
      final ms = at is Timestamp ? at.millisecondsSinceEpoch : 0;
      if (ms <= _seen || DateTime.now().millisecondsSinceEpoch - ms > 6 * 3600 * 1000) return;
      _seen = ms;
      p.setInt('bcSeen', ms);
      if (!mounted) return;
      setState(() => _text = (d['text'] ?? '').toString());
      _hide?.cancel();
      _hide = Timer(const Duration(seconds: 15), () {
        if (mounted) setState(() => _text = '');
      });
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sub?.cancel();
    _wait?.cancel();
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_text.isEmpty) return const SizedBox.shrink();
    return Positioned(
      left: 10,
      right: 10,
      top: MediaQuery.of(context).padding.top + 8,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onTap: () => setState(() => _text = ''),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(colors: [Color(0xF26A1FC0), Color(0xF2B8860B)]),
              border: Border.all(color: const Color(0xFFFFE08A), width: 1.4),
              boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 12)],
            ),
            child: Row(children: [
              const Icon(Icons.campaign_rounded, color: Color(0xFFFFE08A)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  const Text('Announcement from SHUT UP (Owner)', style: TextStyle(fontSize: 11, color: Color(0xFFFFE08A), fontWeight: FontWeight.w900)),
                  Text(_text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 14)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// owner: write an announcement that pops up for everyone in the app
Future<void> ownerAnnounce(BuildContext context) async {
  if (!Me.isOwner) return;
  final ctl = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Announce to the whole app'),
      content: TextField(controller: ctl, maxLength: 200, maxLines: 3, decoration: const InputDecoration(hintText: 'Message everyone will see')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send to everyone')),
      ],
    ),
  );
  if (ok != true || ctl.text.trim().isEmpty) return;
  try {
    await Cloud.db.collection('broadcast').doc('now').set({'text': ctl.text.trim(), 'at': FieldValue.serverTimestamp(), 'by': Me.shownId});
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent - everyone online sees it now')));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: $e')));
  }
}
