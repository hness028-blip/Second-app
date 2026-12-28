// "Update available": every phone checks the newest Second build and asks the user to update
// (so the owner never has to send updates by hand).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'flavor.dart';
import 'roomplus.dart' show navKey, MiniRoom;
import 'ownerplus.dart' show AppCfg;
import 'package:shared_preferences/shared_preferences.dart';
import 'lightloop.dart';

const int kMyBuild = int.fromEnvironment('BUILD', defaultValue: 0);
/// Play Store build: Google Play updates it, so the app never downloads APKs itself (Play rule)
const bool kPlayBuild = bool.fromEnvironment('PLAY', defaultValue: false);
// each app checks ITS OWN page: Mehfil never gets told to install Second
const String kUpdatePage = kVibe ? 'https://shutup.hness028.workers.dev/mehfil' : 'https://shutup.hness028.workers.dev/second';

class Updater {
  /// the room I am in (or minimized) - saved before an update so the new build opens it again
  static String inRoom = '';
  static Timer? _t;
  static int _shownFor = 0;

  /// first start after an update: back into the room I was in (login stays, the app is fresh)
  static Future<void> resume(void Function(String roomId) open) async {
    final p = await SharedPreferences.getInstance();
    final room = p.getString('resumeRoom') ?? '';
    final from = p.getInt('resumeFrom') ?? 0;
    if (room.isEmpty || kMyBuild <= from) return; // not updated yet
    await p.remove('resumeRoom');
    await p.remove('resumeFrom');
    open(room);
  }

  static void start() {
    if (kMyBuild == 0 || kPlayBuild) return; // test build or Play Store build: no own update checks
    Future.delayed(const Duration(seconds: 8), check);
    _t?.cancel();
    _t = Timer.periodic(const Duration(minutes: 3), (_) {
      if (!appHidden) check();
    }); // every phone looks every 3 min while the app is open
  }

  static int _age = 999;

  /// newest build number; also remembers how many minutes ago it came out
  static Future<int> newest() async {
    if (kVibe) return _newestFromPage();
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await c.getUrl(Uri.parse('$kUpdatePage/version2?t=${DateTime.now().millisecondsSinceEpoch}'));
      req.headers.set('User-Agent', 'Second-App');
      final res = await req.close().timeout(const Duration(seconds: 20));
      final txt = await res.transform(const SystemEncoding().decoder).join();
      if (res.statusCode == 200) {
        final d = jsonDecode(txt) as Map<String, dynamic>;
        _age = (d['age'] as num?)?.toInt() ?? 999;
        return (d['build'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {
    } finally {
      c.close();
    }
    // older server: plain number
    final c2 = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await c2.getUrl(Uri.parse('$kUpdatePage/version'));
      req.headers.set('User-Agent', 'Second-App');
      final res = await req.close().timeout(const Duration(seconds: 20));
      _age = 999;
      return int.tryParse((await res.transform(const SystemEncoding().decoder).join()).trim()) ?? 0;
    } catch (_) {
      return 0;
    } finally {
      c2.close();
    }
  }

  /// Mehfil: the download page says "Build N"; read the number from it
  static Future<int> _newestFromPage() async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await c.getUrl(Uri.parse('$kUpdatePage?t=${DateTime.now().millisecondsSinceEpoch}'));
      req.headers.set('User-Agent', 'Mehfil-App');
      final res = await req.close().timeout(const Duration(seconds: 20));
      final txt = await res.transform(const SystemEncoding().decoder).join();
      _age = 999;
      final m = RegExp(r'Build\s*(\d+)').firstMatch(txt);
      return int.tryParse(m?.group(1) ?? '') ?? 0;
    } catch (_) {
      return 0;
    } finally {
      c.close();
    }
  }

  static Future<void> check() async {
    final n = await newest();
    if (n <= kMyBuild || n == _shownFor) return;
    await AppCfg.pull();
    // the update box comes ONLY when the owner sends an update from SHUT UP Control (Updates > Send).
    // Once you have installed that build, nothing asks again until the owner sends the next one.
    final key = kVibe ? 'updateMehfil' : 'updateSecond';
    final v = AppCfg.c[key];
    final target = v is num ? v.toInt() : 0;
    if (target <= kMyBuild) return;
    _shownFor = n;
    final ctx = navKey.currentContext;
    if (ctx == null) return;
    // a new build is a must: the box cannot be closed, only Update (Android itself still asks for one Install tap)
    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (c) => PopScope(canPop: false, child: AlertDialog(
        backgroundColor: const Color(0xFF1C1826),
        title: const Row(children: [
          Icon(Icons.system_update_rounded, color: Color(0xFFF5C04A)),
          SizedBox(width: 8),
          Text('Update available'),
        ]),
        content: Text('You have build $kMyBuild. New build $n is ready.\nUpdate is needed to keep using the app. Tap Update, then Install, then Open - you come straight back where you were (same login, same room).'),
        actions: [
          FilledButton(
            onPressed: () async {
              // remember where I was: after Install + Open the app comes straight back into that room
              final room = inRoom.isNotEmpty ? inRoom : MiniRoom.roomId;
              final p = await SharedPreferences.getInstance();
              await p.setString('resumeRoom', room);
              await p.setInt('resumeFrom', kMyBuild);
              // straight to the newest APK (build number in the link so no browser serves an old copy)
              launchUrl(Uri.parse('$kUpdatePage/apk?b=$n&t=${DateTime.now().millisecondsSinceEpoch}'), mode: LaunchMode.externalApplication).catchError((_) => false);
            },
            child: const Text('Update'),
          ),
        ],
      )),
    );
  }
}
