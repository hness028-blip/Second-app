// Room Music: someone on the mic plays songs from his phone (or a song link) and the whole room hears it.
// Play / pause / next / previous / repeat and volume. Keeps playing when the sheet is closed.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rtc.dart';
import 'ui.dart';

/// File picker gives a copy in the app cache, which Android clears - keep our own copy
/// in the app's files/music folder so the song stays in the list for ever.
Future<String> keepSong(String path, String name) async {
  try {
    final i = path.indexOf('/cache/');
    if (i < 0) return path;
    final dir = Directory('${path.substring(0, i)}/files/music');
    await dir.create(recursive: true);
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._ -]'), '_');
    final out = File('${dir.path}/$safe');
    if (!await out.exists()) await File(path).copy(out.path);
    return out.path;
  } catch (_) {
    return path;
  }
}

class RoomMusic {
  static final List<Map<String, String>> list = []; // {name, path}
  static int at = -1;
  static bool playing = false, paused = false, repeat = false;
  static int volume = 60;
  static final ValueNotifier<int> tick = ValueNotifier(0);

  static String get now => at >= 0 && at < list.length ? list[at]['name']! : '';

  // the song list stays saved: add songs once, they are there every time you open Music. Kept in two places
  // (phone settings + our own file), so a log out / cleaned settings never empties it (owner 23 Dec).
  static Future<void>? _loading;
  static Future<void> load() => _loading ??= _load();

  static Future<File?> _file(String name) async {
    try {
      // .../com.shutup.second/files/music (the same folder keepSong uses)
      final m = RegExp(r'^(.*/com\.shutup\.[a-z]+)/').firstMatch('${Directory.systemTemp.path}/');
      if (m == null) return null;
      final d = Directory('${m.group(1)}/files/music');
      await d.create(recursive: true);
      return File('${d.path}/$name');
    } catch (_) {
      return null;
    }
  }

  static Future<void> _load() async {
    void put(String n, String p) {
      if (p.isNotEmpty && !list.any((e) => e['path'] == p)) list.add({'name': n, 'path': p});
    }

    try {
      final p = await SharedPreferences.getInstance();
      final names = p.getStringList('music_names') ?? [];
      final paths = p.getStringList('music_paths') ?? [];
      for (var i = 0; i < names.length && i < paths.length; i++) {
        put(names[i], paths[i]);
      }
    } catch (_) {}
    if (list.isEmpty) {
      try {
        final f = await _file('list.json');
        if (f != null && await f.exists()) {
          for (final e in jsonDecode(await f.readAsString()) as List) {
            put('${e['name']}', '${e['path']}');
          }
        }
      } catch (_) {}
    }
    tick.addListener(_changed); // every add / remove is saved
    tick.value++;
  }

  static String _saved = '';
  static void _changed() => saveList();

  static Future<void> saveList() async {
    await load(); // never write before the old list has been read
    final now = jsonEncode(list);
    if (now == _saved) return;
    _saved = now;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('music_names', [for (final e in list) e['name']!]);
      await p.setStringList('music_paths', [for (final e in list) e['path']!]);
    } catch (_) {}
    try {
      await (await _file('list.json'))?.writeAsString(now);
    } catch (_) {}
  }

  /// songs found on the phone last time: "All phone songs" opens at once, a new search runs behind it
  static Future<List<Map<String, String>>> lastScan() async {
    try {
      final f = await _file('scan.json');
      if (f == null || !await f.exists()) return [];
      return [for (final e in jsonDecode(await f.readAsString()) as List) {'name': '${e['name']}', 'path': '${e['path']}'}];
    } catch (_) {
      return [];
    }
  }

  static Future<void> keepScan(List<Map<String, String>> l) async {
    try {
      await (await _file('scan.json'))?.writeAsString(jsonEncode(l));
    } catch (_) {}
  }

  /// a song that was moved to another folder is found again by its name
  static Future<void> _findAgain(int i) async {
    final e = list[i];
    final path = e['path']!;
    if (path.startsWith('http') || path.startsWith('content:')) return;
    try {
      if (await File(path).exists()) return;
      final hit = (await scanPhoneSongs()).where((x) => x['name'] == e['name']);
      if (hit.isNotEmpty) e['path'] = hit.first['path']!;
    } catch (_) {}
  }

  static Future<void> play(int i) async {
    saveList();
    final e = Rtc.engine;
    if (e == null || i < 0 || i >= list.length) return;
    at = i;
    pos.value = 0;
    dur.value = 0;
    await _findAgain(i);
    if (i >= list.length) return;
    try {
      await e.stopAudioMixing();
      await Rtc.musicOn(true); // the song reaches the whole room even when my mic is muted
      await e.startAudioMixing(filePath: list[i]['path']!, loopback: false, cycle: repeat ? -1 : 1);
      await e.adjustAudioMixingVolume(volume);
      playing = true;
      paused = false;
    } catch (_) {
      playing = false;
    }
    tick.value++;
  }

  static Future<void> pauseResume() async {
    final e = Rtc.engine;
    if (e == null || !playing) return;
    try {
      if (paused) {
        await e.resumeAudioMixing();
      } else {
        await e.pauseAudioMixing();
      }
      paused = !paused;
    } catch (_) {}
    tick.value++;
  }

  static Future<void> stop() async {
    try {
      await Rtc.engine?.stopAudioMixing();
    } catch (_) {}
    await Rtc.musicOn(false);
    playing = false;
    paused = false;
    tick.value++;
  }

  static Future<void> next() => play(list.isEmpty ? -1 : (at + 1) % list.length);
  static Future<void> prev() => play(list.isEmpty ? -1 : (at - 1 + list.length) % list.length);

  static Future<void> setVolume(int v) async {
    volume = v;
    try {
      await Rtc.engine?.adjustAudioMixingVolume(v);
    } catch (_) {}
    tick.value++;
  }

  // seek strip (owner 20 Dec): where the song is now, how long it is; drag to jump anywhere
  static final pos = ValueNotifier<int>(0), dur = ValueNotifier<int>(0);
  static Timer? _posT;
  static bool dragging = false; // the finger is on the strip: don't pull it back
  static void watchPos(bool on) {
    _posT?.cancel();
    _posT = null;
    if (!on) return;
    _posT = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      final e = Rtc.engine;
      if (e == null || !playing) return;
      try {
        dur.value = await e.getAudioMixingDuration();
        final p = await e.getAudioMixingCurrentPosition();
        if (!dragging) pos.value = p;
      } catch (_) {}
    });
  }

  static Future<void> seek(int ms) async {
    final e = Rtc.engine;
    if (e == null || !playing) return;
    final d = dur.value;
    final to = max(0, d > 1000 ? min(ms, d - 500) : ms);
    try {
      await e.setAudioMixingPosition(to);
      pos.value = to;
    } catch (_) {}
  }

  // when a song ends, the next one starts by itself
  static Timer? _watch;
  static void _watchEnd() {
    _watch ??= Timer.periodic(const Duration(seconds: 2), (_) async {
      final e = Rtc.engine;
      if (e == null || !playing || paused || repeat || list.isEmpty) return;
      try {
        final pos = await e.getAudioMixingCurrentPosition();
        final dur = await e.getAudioMixingDuration();
        if (dur > 0 && pos >= dur - 1200) await next();
      } catch (_) {}
    });
  }
}


/// Finds every song on the phone: Music, Download, WhatsApp audio, recordings, Bluetooth, any folder
/// (not only the one Files picks). Needs the "Music and audio" permission.
Future<List<Map<String, String>>> scanPhoneSongs() async {
  try {
    final a = await Permission.audio.request();
    if (!a.isGranted) await Permission.storage.request();
  } catch (_) {}
  const ext = ['.mp3', '.m4a', '.aac', '.wav', '.ogg', '.opus', '.flac', '.amr', '.wma', '.mid'];
  final out = <Map<String, String>>[];
  final seen = <String>{};
  Future<void> walk(Directory d, int depth) async {
    if (depth > 8 || out.length > 4000) return;
    List<FileSystemEntity> items;
    try {
      items = await d.list(followLinks: false).toList();
    } catch (_) {
      return;
    }
    for (final e in items) {
      final name = e.path.split('/').last;
      if (name.startsWith('.')) continue;
      if (e is Directory) {
        final low = e.path.toLowerCase();
        if (low.endsWith('/android/data') || low.endsWith('/android/obb')) continue;
        await walk(e, depth + 1);
      } else if (e is File) {
        final low = name.toLowerCase();
        if (ext.any(low.endsWith) && seen.add(e.path)) {
          try {
            if (await e.length() < 30 * 1024) continue; // skip tiny notification sounds
          } catch (_) {}
          out.add({'name': name, 'path': e.path});
        }
      }
    }
  }
  await walk(Directory('/storage/emulated/0'), 0);
  // memory card too
  try {
    await for (final e in Directory('/storage').list()) {
      final n = e.path.split('/').last;
      if (e is Directory && n != 'emulated' && n != 'self') await walk(e, 0);
    }
  } catch (_) {}
  out.sort((x, y) => x['name']!.toLowerCase().compareTo(y['name']!.toLowerCase()));
  return out;
}

Future<void> _phoneSongs(BuildContext context) async {
  final all = await showModalBottomSheet<List<Map<String, String>>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF7151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => const _SongFinder(),
  );
  if (all == null || all.isEmpty) return;
  final first = RoomMusic.list.length;
  for (final f in all) {
    if (!RoomMusic.list.any((e) => e['path'] == f['path'])) RoomMusic.list.add(f);
  }
  if (!RoomMusic.playing && RoomMusic.list.length > first) await RoomMusic.play(first);
  RoomMusic.tick.value++;
}

class _SongFinder extends StatefulWidget {
  const _SongFinder();
  @override
  State<_SongFinder> createState() => _SongFinderState();
}

class _SongFinderState extends State<_SongFinder> {
  List<Map<String, String>>? songs;
  final pick = <String>{};
  String q = '';

  @override
  void initState() {
    super.initState();
    RoomMusic.lastScan().then((v) {
      if (mounted && songs == null && v.isNotEmpty) setState(() => songs = v);
    });
    scanPhoneSongs().then((v) {
      if (v.isNotEmpty) RoomMusic.keepScan(v);
      if (mounted) setState(() => songs = v.isEmpty ? (songs ?? v) : v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = (songs ?? const <Map<String, String>>[])
        .where((e) => q.isEmpty || e['name']!.toLowerCase().contains(q.toLowerCase()))
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(children: [
          const SizedBox(height: 12),
          Text(songs == null ? 'Searching songs on your phone...' : 'Phone songs (${songs!.length})',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: TextField(
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search songs',
                filled: true,
                fillColor: Colors.white10,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: songs == null
                ? const Center(child: CircularProgressIndicator())
                : list.isEmpty
                    ? const Center(child: Text('No songs found (allow Music permission)', style: TextStyle(color: kSub)))
                    : ListView.builder(
                        itemCount: list.length,
                        itemBuilder: (_, i) {
                          final e = list[i];
                          final on = pick.contains(e['path']);
                          final have = RoomMusic.list.any((x) => x['path'] == e['path']);
                          final folder = e['path']!.split('/').reversed.skip(1).first;
                          return ListTile(
                            dense: true,
                            leading: Icon(on ? Icons.check_circle_rounded : Icons.music_note_rounded, color: on ? kGold : Colors.white54),
                            title: Text(e['name']!, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(have ? '$folder  -  already in your list' : folder, maxLines: 1, style: const TextStyle(fontSize: 11, color: kSub)),
                            onTap: () => setState(() => on ? pick.remove(e['path']) : pick.add(e['path']!)),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: songs == null || list.isEmpty ? null : () => Navigator.pop(context, list),
                  child: const Text('Add all'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: pick.isEmpty
                      ? null
                      : () => Navigator.pop(context, songs!.where((e) => pick.contains(e['path'])).toList()),
                  child: Text('Add (${pick.length})'),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Opens the music sheet. [onMic]: only people sitting on a mic can play for the room.
void openRoomMusic(BuildContext context, {required bool onMic, VoidCallback? onYouTube}) {
  if (!onMic) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Take a mic first to play music')));
    return;
  }
  RoomMusic._watchEnd();
  RoomMusic.load();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xF0151425),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => ValueListenableBuilder<int>(
      valueListenable: RoomMusic.tick,
      builder: (c, _, __) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.75,
          child: Column(children: [
            const SizedBox(height: 12),
            const Text('Music', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
            const SizedBox(height: 4),
            Text(RoomMusic.now.isEmpty ? 'No song playing' : RoomMusic.now,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kGold, fontWeight: FontWeight.w700)),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(icon: const Icon(Icons.skip_previous_rounded, size: 34), onPressed: RoomMusic.prev),
              IconButton(
                icon: Icon(
                    RoomMusic.playing && !RoomMusic.paused ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                    size: 54,
                    color: kGold),
                onPressed: () => RoomMusic.playing ? RoomMusic.pauseResume() : RoomMusic.play(RoomMusic.at < 0 ? 0 : RoomMusic.at),
              ),
              IconButton(icon: const Icon(Icons.skip_next_rounded, size: 34), onPressed: RoomMusic.next),
              IconButton(icon: const Icon(Icons.stop_circle_rounded, size: 30), onPressed: RoomMusic.stop),
              IconButton(
                icon: Icon(Icons.repeat_one_rounded, color: RoomMusic.repeat ? kGold : Colors.white38),
                onPressed: () {
                  RoomMusic.repeat = !RoomMusic.repeat;
                  RoomMusic.tick.value++;
                },
              ),
            ]),
            // the song's strip: drag anywhere, or jump 10 s back / forward
            Builder(builder: (_) {
              RoomMusic.watchPos(true);
              String mmss(int ms) => '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';
              return ValueListenableBuilder<int>(
                valueListenable: RoomMusic.pos,
                builder: (_, p, __) {
                  final d = RoomMusic.dur.value;
                  Widget jump(IconData i, int by) => IconButton(
                      iconSize: 36,
                      color: RoomMusic.playing ? kGold : Colors.white38,
                      icon: Icon(i),
                      onPressed: RoomMusic.playing ? () => RoomMusic.seek(RoomMusic.pos.value + by) : null);
                  return Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      jump(Icons.replay_10_rounded, -10000),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(trackHeight: 7, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11)),
                          child: Slider(
                            value: d > 0 ? p.clamp(0, d).toDouble() : 0,
                            min: 0,
                            max: d > 0 ? d.toDouble() : 1,
                            activeColor: kGold,
                            inactiveColor: Colors.white24,
                            onChangeStart: (_) => RoomMusic.dragging = true,
                            onChanged: d > 0 ? (v) => RoomMusic.pos.value = v.round() : null,
                            onChangeEnd: (v) async {
                              await RoomMusic.seek(v.round());
                              RoomMusic.dragging = false;
                            },
                          ),
                        ),
                      ),
                      jump(Icons.forward_10_rounded, 10000),
                    ]),
                    Text('${mmss(p)}  /  ${mmss(d)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white)),
                  ]);
                },
              );
            }),
            Row(children: [
              const SizedBox(width: 16),
              const Icon(Icons.volume_down_rounded, color: Colors.white54),
              Expanded(
                child: Slider(
                  value: RoomMusic.volume.toDouble(),
                  min: 0,
                  max: 100,
                  onChanged: (v) => RoomMusic.setVolume(v.round()),
                ),
              ),
              const Icon(Icons.volume_up_rounded, color: Colors.white54),
              const SizedBox(width: 16),
            ]),
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
              FilledButton.icon(
                icon: const Icon(Icons.queue_music_rounded),
                label: const Text('All phone songs'),
                onPressed: () => _phoneSongs(c),
              ),
              if (onYouTube != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF2D55)),
                  icon: const Icon(Icons.smart_display_rounded),
                  label: const Text('YouTube'),
                  onPressed: () {
                    Navigator.pop(c);
                    onYouTube();
                  },
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('From Files'),
                onPressed: () async {
                  try {
                    final r = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: true);
                    if (r == null) return;
                    final first = RoomMusic.list.length;
                    for (final f in r.files) {
                      if (f.path != null) RoomMusic.list.add({'name': f.name, 'path': await keepSong(f.path!, f.name)});
                    }
                    if (!RoomMusic.playing && RoomMusic.list.length > first) await RoomMusic.play(first);
                    RoomMusic.tick.value++;
                  } catch (_) {}
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.link_rounded),
                label: const Text('Song link'),
                onPressed: () async {
                  final ctl = TextEditingController();
                  final url = await showDialog<String>(
                    context: c,
                    builder: (d) => AlertDialog(
                      title: const Text('MP3 link'),
                      content: TextField(controller: ctl, decoration: const InputDecoration(hintText: 'https://...mp3')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
                        TextButton(onPressed: () => Navigator.pop(d, ctl.text.trim()), child: const Text('Play')),
                      ],
                    ),
                  );
                  if (url == null || !url.startsWith('http')) return;
                  RoomMusic.list.add({'name': Uri.parse(url).pathSegments.isEmpty ? url : Uri.parse(url).pathSegments.last, 'path': url});
                  await RoomMusic.play(RoomMusic.list.length - 1);
                },
              ),
            ]),
            const Divider(color: Colors.white12),
            Expanded(
              child: RoomMusic.list.isEmpty
                  ? const Center(child: Text('Add songs - the whole room will hear them', style: TextStyle(color: kSub)))
                  : ListView.builder(
                      itemCount: RoomMusic.list.length,
                      itemBuilder: (_, i) => ListTile(
                        dense: true,
                        leading: Icon(i == RoomMusic.at ? Icons.graphic_eq_rounded : Icons.music_note_rounded,
                            color: i == RoomMusic.at ? kGold : Colors.white54),
                        title: Text(RoomMusic.list[i]['name']!, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => RoomMusic.play(i),
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white38),
                          onPressed: () {
                            if (i == RoomMusic.at) RoomMusic.stop();
                            RoomMusic.list.removeAt(i);
                            if (RoomMusic.at >= i) RoomMusic.at--;
                            RoomMusic.tick.value++;
                          },
                        ),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    ),
  );
}
