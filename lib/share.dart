// Share a room or an ID: copy, WhatsApp, Messenger / any app, or send to friends inside the app.
import 'flavor.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'invite.dart' show openInviteSheet;
import 'ui.dart';
import 'updater.dart' show kPlayBuild;

// the Play Store build shares its Play page, never an APK link (Play rule)
const kAppLink = kLudo ? 'AFFI Ludo' : kPlayBuild ? 'https://play.google.com/store/apps/details?id=com.shutup.second' : 'https://shutup.hness028.workers.dev/second/apk';

Future<void> _open(BuildContext context, Uri u) async {
  try {
    if (!await launchUrl(u, mode: LaunchMode.externalApplication)) throw 'no app';
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('That app is not on this phone - text copied instead')));
  }
}

/// [what] is shown as the title; [text] is the message that gets shared.
void openShareSheet(BuildContext context, {required String what, required String text, String? roomId, String? roomSid, String? roomTitle}) {
  final enc = Uri.encodeComponent(text);
  showModalBottomSheet(
    context: context,
    backgroundColor: kCard,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(14), child: Text('Share $what', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
        if (roomId != null)
          ListTile(
            leading: const Icon(Icons.group_add_rounded, color: kGold),
            title: const Text('Send to friends in the app'),
            onTap: () {
              Navigator.pop(c);
              openInviteSheet(context, roomId: roomId, roomSid: roomSid ?? '', title: roomTitle ?? 'Room');
            },
          ),
        ListTile(
          leading: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
          title: const Text('WhatsApp'),
          onTap: () {
            Clipboard.setData(ClipboardData(text: text));
            Navigator.pop(c);
            _open(context, Uri.parse('https://wa.me/?text=$enc'));
          },
        ),
        ListTile(
          leading: const Icon(Icons.facebook_rounded, color: Color(0xFF1877F2)),
          title: const Text('Facebook / Messenger'),
          onTap: () {
            Clipboard.setData(ClipboardData(text: text));
            Navigator.pop(c);
            _open(context, Uri.parse('https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent(kAppLink)}&quote=$enc'));
          },
        ),
        ListTile(
          leading: const Icon(Icons.sms_rounded, color: Color(0xFF4FC3F7)),
          title: const Text('SMS'),
          onTap: () {
            Navigator.pop(c);
            _open(context, Uri.parse('sms:?body=$enc'));
          },
        ),
        ListTile(
          leading: const Icon(Icons.copy_rounded, color: Colors.white70),
          title: const Text('Copy'),
          onTap: () {
            Clipboard.setData(ClipboardData(text: text));
            Navigator.pop(c);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied - paste it anywhere')));
          },
        ),
      ]),
    ),
  );
}
