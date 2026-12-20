import 'ownertools.dart' show Restrict;
// Chat pictures (room chat and PM): the WHOLE picture is sent (no crop, a tall screenshot stays whole),
// any camera / gallery photo works, and every picture is checked first. A dirty (nude / sexual) picture
// is not sent: the sender gets a warning and the app owner gets the sender's ID in Owner Panel > Dirty pictures.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'cropper.dart' show cropPicture;
import 'package:image_picker/image_picker.dart';

import 'chatcheck.dart' show ChatCheckPage;
import 'cloud.dart';
import 'state.dart';
import 'ui.dart';

const _kCheckUrl = 'https://second-ai.hness028.workers.dev/check_image';
const _kMaxBytes = 650000;

/// Pick a picture from the gallery or camera and make it small enough to send, keeping it whole.
Future<Uint8List?> pickChatPicture(ImageSource src) async {
  XFile? x;
  try {
    // asking for a size makes the phone re-save it as a normal JPEG (works for HEIC / any camera)
    x = await ImagePicker().pickImage(source: src, maxWidth: 1080, maxHeight: 2400, imageQuality: 70);
  } catch (_) {
    return null;
  }
  if (x == null) return null;
  var bytes = await x.readAsBytes();
  final gif = x.name.toLowerCase().endsWith('.gif');
  if (gif && bytes.length <= _kMaxBytes) return bytes;
  // still too big: shrink the whole picture step by step (never cut it)
  for (final w in [900, 720, 560, 440, 340]) {
    if (bytes.length <= _kMaxBytes) break;
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: w);
      final fr = await codec.getNextFrame();
      final data = await fr.image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) bytes = data.buffer.asUint8List();
    } catch (_) {
      break;
    }
  }
  return bytes.length <= _kMaxBytes ? bytes : null;
}

/// true = clean, ok to send. false = dirty: not sent, sender warned, owner told.
/// If the checker can't be reached the picture is sent (the app never gets stuck).
Future<bool> pictureIsClean(BuildContext context, Uint8List bytes, {required String where}) async {
  if (Me.isOwner) return true; // the app owner is never stopped anywhere
  if (Restrict.blocked(context, 'pics', 'pictures')) return false;
  var bad = false, why = '';
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    final req = await c.postUrl(Uri.parse(_kCheckUrl));
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode({'img': base64Encode(bytes)})));
    final res = await req.close().timeout(const Duration(seconds: 25));
    final body = await res.transform(utf8.decoder).join();
    c.close();
    if (res.statusCode == 200) {
      final d = jsonDecode(body);
      bad = d is Map && d['bad'] == true;
      why = d is Map ? (d['why'] ?? '').toString() : '';
    }
  } catch (_) {}
  if (!bad) return true;
  // owner sees who did it
  try {
    await const AppDb().collection('pic_reports').add({
      'uid': Me.uid,
      'sid': Me.shownId,
      'name': Me.name,
      'where': where,
      'why': why,
      'at': FieldValue.serverTimestamp(),
    });
    await const AppDb().collection('users').doc(Me.uid).set({'picWarnings': FieldValue.increment(1)}, SetOptions(merge: true));
  } catch (_) {}
  if (context.mounted) {
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Row(children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFFF5A5A)),
          SizedBox(width: 8),
          Text('Warning'),
        ]),
        content: const Text(
            'This picture is not allowed (dirty / 18+). It was NOT sent.\n\nYour ID has been reported to the app owner. Sending such pictures again can block your ID.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }
  return false;
}

/// Owner Panel page: who tried to send dirty pictures (newest first).
class PicReportsPage extends StatelessWidget {
  const PicReportsPage({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: const AppDb().collection('pic_reports').orderBy('at', descending: true).limit(200).snapshots(),
        builder: (_, s) {
          final docs = s.data?.docs ?? const [];
          if (docs.isEmpty) {
            return const Center(child: Text('Nobody yet', style: TextStyle(color: kSub)));
          }
          return ListView(children: [
            for (final d in docs)
              ListTile(
                leading: const Icon(Icons.no_photography_rounded, color: Color(0xFFFF5A5A)),
                title: Text('ID ${d['sid'] ?? ''}  ·  ${d['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(
                    '${d['where'] ?? ''}${(d['why'] ?? '').toString().isEmpty ? '' : ' - ${d['why']}'}\n${_when(d['at'])}',
                    style: const TextStyle(color: kSub)),
                isThreeLine: true,
                // tap: read this person's PMs
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => Scaffold(
                            appBar: AppBar(title: Text('Chats of ID ${d['sid'] ?? ''}')),
                            body: ChatCheckPage(startId: (d['sid'] ?? '').toString())))),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: kSub),
                  onPressed: () => d.reference.delete(),
                ),
              ),
          ]);
        },
      );
}

String _when(dynamic t) {
  if (t is! Timestamp) return '';
  final d = t.toDate();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day}/${d.month} ${two(d.hour)}:${two(d.minute)}';
}


/// pick a picture for chat, then choose: send the whole picture or crop it first (screenshots too)
Future<Uint8List?> pickChatPictureCrop(BuildContext context, ImageSource src) async {
  final bytes = await pickChatPicture(src);
  if (bytes == null || !context.mounted) return bytes;
  final crop = await showModalBottomSheet<bool>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(10), child: Image.memory(bytes, height: 180, fit: BoxFit.contain)),
        ListTile(leading: const Icon(Icons.send_rounded), title: const Text('Send whole picture'), onTap: () => Navigator.pop(c, false)),
        ListTile(leading: const Icon(Icons.crop_rounded), title: const Text('Crop first'), onTap: () => Navigator.pop(c, true)),
      ]),
    ),
  );
  if (crop == null) return null;
  if (!crop || !context.mounted) return bytes;
  double aspect = 1;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final fr = await codec.getNextFrame();
    aspect = fr.image.width / fr.image.height;
  } catch (_) {}
  if (!context.mounted) return bytes;
  // pinch to zoom in on the part you want, drag to move, Done
  final out = await cropPicture(context, bytes, aspect: aspect, outWidth: 900);
  if (out == null) return null;
  // keep it small enough to send
  var b = out;
  for (final w in [720, 560, 440]) {
    if (b.length <= _kMaxBytes) break;
    try {
      final codec = await ui.instantiateImageCodec(b, targetWidth: w);
      final fr = await codec.getNextFrame();
      final data = await fr.image.toByteData(format: ui.ImageByteFormat.png);
      if (data != null) b = data.buffer.asUint8List();
    } catch (_) {
      break;
    }
  }
  return b;
}
