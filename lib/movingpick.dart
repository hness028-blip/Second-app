// A video from the phone as a moving picture (owner 2 Jan 2027: setting a DP showed only pictures, a video was not to be found).
// For the profile picture, the room picture and the profile background. The phone makes a small moving WebP without sound out
// of the first seconds (channel 'videoMove'), so what other phones download is as small as a moving GIF picture was before.
// Who may: the same as for GIFs (Me.canGif): VIP6+, every SVIP and the app owner.
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'movingpic.dart';
import 'picguard.dart' show pictureIsClean;
import 'state.dart';
import 'ui.dart';

/// so much of a video plays
const kMoveSecs = 10;
const kMovingFiles = ['gif', 'webp', 'mp4', 'mov', 'm4v', '3gp', 'webm', 'mkv'];

/// a video by its first bytes: gallery and file apps often give another name
bool isVideoHead(List<int> b) {
  if (b.length < 12) return false;
  String s(int a, int z) => String.fromCharCodes(b, a, z);
  if (b[0] == 0x1A && b[1] == 0x45 && b[2] == 0xDF && b[3] == 0xA3) return true; // webm, mkv
  if (s(0, 4) == 'RIFF') return s(8, 12) == 'AVI ';
  final box = s(4, 8);
  if (box == 'ftyp') return !const ['heic', 'heix', 'heim', 'heis', 'hevc', 'hevx', 'mif1', 'msf1', 'avif', 'avis'].contains(s(8, 12)); // those are photos
  return box == 'moov' || box == 'mdat' || box == 'wide'; // old .mov files
}

Future<bool> isVideoFile(String path) async {
  try {
    final f = await File(path).open();
    try {
      return isVideoHead(await f.read(12));
    } finally {
      await f.close();
    }
  } catch (_) {
    return false;
  }
}

/// gallery: pictures, and videos too for those who may have a moving picture
Future<XFile?> pickGallery({int quality = 92}) async {
  try {
    return Me.canGif
        ? await ImagePicker().pickMedia(imageQuality: quality)
        : await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: quality);
  } catch (_) {
    return null;
  }
}

/// asks where the video or GIF is (gallery or files) and gives its path; null = nothing picked
Future<String?> pickMovingFile(BuildContext context) async {
  final files = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: const Color(0xFF16121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.fromLTRB(14, 14, 14, 4), child: Text('Video or GIF', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
        const Text('The first $kMoveSecs seconds of a video play, without sound', style: TextStyle(color: kSub, fontSize: 12.5)),
        ListTile(
            leading: const Icon(Icons.video_library_rounded, color: kGold),
            title: const Text('From the gallery'),
            onTap: () => Navigator.pop(c, false)),
        ListTile(
            leading: const Icon(Icons.folder_rounded, color: kGold),
            title: const Text('From files'),
            onTap: () => Navigator.pop(c, true)),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (files == null) return null;
  if (!files) return (await pickGallery())?.path;
  try {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: kMovingFiles);
    return r?.files.single.path;
  } catch (_) {
    return null;
  }
}

/// the picker's own copy of a big video is not left on the phone
void dropCopy(String path) {
  if (!path.contains('/cache/')) return;
  File(path).delete().then((_) {}, onError: (_) {});
}

const _ch = MethodChannel('second/keepalive');

/// a video as a moving WebP of at most [most] bytes, its middle cut to [w] x [h]; null = can not be used
Future<Uint8List?> videoSmall(String path, int most, {int w = 256, int h = 256}) async {
  try {
    final r = await _ch.invokeMapMethod<String, dynamic>('videoMove', {
      'path': path, 'most': most, 'w': w, 'h': h, 'len': kMoveSecs * 1000, 'step': 125,
      // over 8 s a DP gets its pictures a little further apart, so it stays as sharp; the background has room for all
      'pics': w > 256 ? 80 : 64,
    }).timeout(const Duration(seconds: 150));
    final f = [for (final x in (r?['files'] as List?) ?? const []) x as Uint8List];
    if (f.length < 2) return null;
    final out = webpJoin(f, List.filled(f.length, (r!['ms'] as num).toInt()), (r['w'] as num).toInt(), (r['h'] as num).toInt());
    return out == null || out.length > most + 4096 ? null : out;
  } catch (_) {
    return null;
  }
}

/// [videoSmall] with a waiting box, a word when it did not work, and the picture check ([where]; null = seen on this phone only)
Future<Uint8List?> videoMoving(BuildContext context, String path, int most, {String? where, int w = 256, int h = 256}) async {
  void say(String t) {
    if (context.mounted) ScaffoldMessenger.maybeOf(context)?..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(t)));
  }

  final nav = Navigator.of(context, rootNavigator: true);
  final box = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: Color(0xFF1E1530),
        content: Row(children: [
          SizedBox(width: 30, height: 30, child: CircularProgressIndicator(color: kGold, strokeWidth: 3)),
          SizedBox(width: 18),
          Expanded(child: Text('Making your moving picture...\nThis can take up to a minute')),
        ]),
      ),
    ),
  );
  nav.push(box);
  Uint8List? out;
  try {
    out = await videoSmall(path, most, w: w, h: h);
  } finally {
    if (box.isActive) nav.removeRoute(box);
  }
  dropCopy(path);
  if (out == null) {
    say('This video could not be used - try another one');
    return null;
  }
  if (where != null) {
    final stills = await gifStills(out);
    if (stills.isEmpty) {
      say('This video could not be used - try another one');
      return null;
    }
    for (final p in stills) {
      if (!context.mounted || !await pictureIsClean(context, p, where: where)) return null;
    }
  }
  return out;
}
