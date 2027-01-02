// Real SVGA player (SVGA 1.x: zip with movie.spec JSON + PNG images).
// Every sprite is drawn with its own matrix each frame, smooth and sharp at any size.
// Files come from our own server (GitHub "svga/" folder) and are cached on the phone.
import 'pack.dart' show PackPic, packBundle;
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'famcontrol.dart' show FamCut;
import 'flavor.dart';
import 'fx.dart' show Shine;
import 'lightloop.dart';
import 'postframe.dart' show kPostFrame;

const kSvgaServer = 'https://raw.githubusercontent.com/hness028-blip/Voice-chat-app/main/svga/';

class SvgaSprite {
  final String key;
  final List<Map<String, dynamic>> frames;
  SvgaSprite(this.key, this.frames);
}

class SvgaMovie {
  final double w, h;
  final int fps, frames;
  final Map<String, ui.Image> images;
  final List<SvgaSprite> sprites;
  SvgaMovie(this.w, this.h, this.fps, this.frames, this.images, this.sprites);
}

final Map<String, Future<SvgaMovie?>> _movies = {};

Future<Uint8List?> _bytes(String name) async {
  // 1) bundled in the app
  try {
    final d = await packBundle.load('assets/svga/$name.svga');
    return d.buffer.asUint8List();
  } catch (_) {}
  // 2) phone cache
  final f = File('${Directory.systemTemp.path}/svga_$name.svga');
  try {
    if (await f.exists() && await f.length() > 100) return await f.readAsBytes();
  } catch (_) {}
  // 3) our server
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await c.getUrl(Uri.parse('$kSvgaServer$name.svga'));
    final res = await req.close().timeout(const Duration(seconds: 40));
    if (res.statusCode != 200) return null;
    final b = BytesBuilder();
    await for (final part in res) {
      b.add(part);
    }
    final raw = b.takeBytes();
    try {
      await f.writeAsBytes(raw, flush: true);
    } catch (_) {}
    return raw;
  } catch (_) {
    return null;
  } finally {
    c.close();
  }
}

double _d(Object? v, [double def = 0]) => v is num ? v.toDouble() : def;

Future<SvgaMovie?> loadSvga(String name) => _movies.putIfAbsent(name, () async {
      final raw = await _bytes(name);
      if (raw == null) {
        _movies.remove(name);
        return null;
      }
      try {
        final z = ZipDecoder().decodeBytes(raw);
        ArchiveFile? find(String n) {
          for (final f in z.files) {
            if (f.name == n) return f;
          }
          return null;
        }

        final spec = jsonDecode(utf8.decode(find('movie.spec')!.content as List<int>)) as Map<String, dynamic>;
        final m = spec['movie'] as Map<String, dynamic>;
        final vb = m['viewBox'] as Map<String, dynamic>;
        final imgs = <String, ui.Image>{};
        for (final e in ((spec['images'] ?? {}) as Map).entries) {
          final fn = e.value.toString();
          final af = find(fn) ?? find('$fn.png');
          if (af == null) continue;
          final codec = await ui.instantiateImageCodec(Uint8List.fromList(af.content as List<int>));
          imgs[e.key.toString()] = (await codec.getNextFrame()).image;
        }
        final sprites = <SvgaSprite>[
          for (final s in (spec['sprites'] ?? []) as List)
            SvgaSprite((s['imageKey'] ?? '').toString(),
                [for (final f in (s['frames'] ?? []) as List) Map<String, dynamic>.from(f as Map)])
        ];
        return SvgaMovie(_d(vb['width'], 100), _d(vb['height'], 100), (m['fps'] ?? 20) as int,
            (m['frames'] ?? 1) as int, imgs, sprites);
      } catch (_) {
        return null;
      }
    });

class _SvgaPainter extends CustomPainter {
  final SvgaMovie mv;
  final int i;
  _SvgaPainter(this.mv, this.i);

  @override
  void paint(Canvas c, Size size) {
    final s = (size.width / mv.w) < (size.height / mv.h) ? size.width / mv.w : size.height / mv.h;
    c.save();
    c.translate((size.width - mv.w * s) / 2, (size.height - mv.h * s) / 2);
    c.scale(s);
    final paint = Paint()..filterQuality = FilterQuality.medium;
    for (final sp in mv.sprites) {
      final img = mv.images[sp.key];
      if (img == null || i >= sp.frames.length) continue;
      final f = sp.frames[i];
      final a = _d(f['alpha']);
      if (a <= 0.003) continue;
      final l = (f['layout'] ?? const {}) as Map;
      final t = (f['transform'] ?? const {}) as Map;
      c.save();
      c.transform(Float64List.fromList([
        _d(t['a'], 1), _d(t['b']), 0, 0, //
        _d(t['c']), _d(t['d'], 1), 0, 0, //
        0, 0, 1, 0, //
        _d(t['tx']), _d(t['ty']), 0, 1,
      ]));
      paint.color = Color.fromRGBO(255, 255, 255, a.clamp(0.0, 1.0));
      c.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          Rect.fromLTWH(_d(l['x']), _d(l['y']), _d(l['width'], img.width.toDouble()),
              _d(l['height'], img.height.toDouble())),
          paint);
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_SvgaPainter o) => o.i != i || o.mv != mv;
}

/// Plays an SVGA. loops = 0 -> forever. onDone after the last loop (or if it can't load).
class SvgaView extends StatefulWidget {
  final String name;
  final int loops;
  final VoidCallback? onDone;
  final Widget? placeholder;
  const SvgaView(this.name, {super.key, this.loops = 0, this.onDone, this.placeholder});
  @override
  State<SvgaView> createState() => _SvgaViewState();
}

class _SvgaViewState extends State<SvgaView> with SingleTickerProviderStateMixin {
  SvgaMovie? mv;
  AnimationController? a;
  int played = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // a new name (e.g. VIP1 -> VIP4) must load the new animation, not keep the old one
  @override
  void didUpdateWidget(SvgaView o) {
    super.didUpdateWidget(o);
    if (o.name != widget.name) {
      a?.dispose();
      a = null;
      mv = null;
      played = 0;
      _load();
    }
  }

  void _load() {
    final want = widget.name;
    loadSvga(want).then((v) {
      if (!mounted || want != widget.name) return;
      if (v == null) {
        widget.onDone?.call();
        return;
      }
      a = AnimationController(vsync: this, duration: Duration(milliseconds: v.frames * 1000 ~/ v.fps))
        ..addListener(() => setState(() {}))
        ..addStatusListener((st) {
          if (st != AnimationStatus.completed) return;
          played++;
          if (widget.loops > 0 && played >= widget.loops) {
            widget.onDone?.call();
          } else {
            a?.forward(from: 0);
          }
        })
        ..forward();
      setState(() => mv = v);
    });
  }

  @override
  void dispose() {
    a?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = mv;
    if (v == null || a == null) return widget.placeholder ?? const SizedBox.shrink();
    final i = (a!.value * (v.frames - 1)).round();
    return RepaintBoundary(child: CustomPaint(painter: _SvgaPainter(v, i), size: Size.infinite));
  }
}

/// Big one-time effect (entry vehicle, luxury gift) with a label under it.
class SvgaFx extends StatelessWidget {
  final String name;
  final String label;
  final VoidCallback onDone;
  const SvgaFx({super.key, required this.name, this.label = '', required this.onDone});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (_, box) {
            final w = box.maxWidth.isFinite ? box.maxWidth : 360.0;
            return SizedBox(width: w, height: w * 0.75, child: SvgaView(name, loops: 1, onDone: onDone));
          }),
          if (label.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
              child: Text(label,
                  style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w800, fontSize: 13)),
            ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ zip frame animation (VIP frames)
final Map<String, Future<List<ui.Image>>> _zips = {};

/// Moving VIP / SVIP frames are big clear pictures: only the last 10 used stay in memory, and small ones
/// (mics, lists) are kept in a smaller size ([px] wide) so a full room stays light.
Future<List<ui.Image>> loadZipFrames(String asset, {int? px}) {
  final key = px == null ? asset : '$asset@$px';
  final had = _zips.remove(key);
  if (had != null) return _zips[key] = had; // newest at the end
  final fr = _zips.keys.where((k) => k.contains('frame_pulse_')).toList();
  if (asset.contains('frame_pulse_') && fr.length >= 10) _zips.remove(fr.first);
  final z = _zips[key] = _readZip(asset, px);
  z.then((_) {}, onError: (_) => _zips.remove(key)); // did not arrive: asked for again next time
  return z;
}

Future<List<ui.Image>> _readZip(String asset, int? px) async {
      final d = await packBundle.load(asset);
      final z = ZipDecoder().decodeBytes(d.buffer.asUint8List());
      final files = z.files.where((f) => f.isFile && (f.name.endsWith('.png') || f.name.endsWith('.webp'))).toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      final out = <ui.Image>[];
      for (final f in files) {
        final codec = await ui.instantiateImageCodec(Uint8List.fromList(f.content as List<int>), targetWidth: px);
        out.add((await codec.getNextFrame()).image);
      }
      return out;
    }

/// turns the colours of a picture / animation around the colour wheel (radians) - Mehfil's own colours
Widget hueShift(Widget child, double a) => ColorFiltered(colorFilter: hueFilter(a), child: child);

/// Mehfil's turn for frames, entries and badges (150 degrees: measured, nothing comes out pink)
const kVibeTurn = 2.618;
Widget vibeTurn(Widget w) => kVibe ? hueShift(w, kVibeTurn) : w;

ColorFilter hueFilter(double a) {
  final c = math.cos(a), sn = math.sin(a);
  const lr = 0.213, lg = 0.715, lb = 0.072;
  return ColorFilter.matrix(<double>[
      lr + c * (1 - lr) + sn * (-lr), lg + c * (-lg) + sn * (-lg), lb + c * (-lb) + sn * (1 - lb), 0, 0,
      lr + c * (-lr) + sn * 0.143, lg + c * (1 - lg) + sn * 0.140, lb + c * (-lb) + sn * (-0.283), 0, 0,
      lr + c * (-lr) + sn * (-(1 - lr)), lg + c * (-lg) + sn * lg, lb + c * (1 - lb) + sn * lb, 0, 0,
      0, 0, 0, 1, 0,
    ]);
}

/// owner 24 Dec: the new VIP1-8 / SVIP1-8 frames. They are drawn OVER the photo (the photo reaches under the ring),
/// so the lion, the crown and the name plate are never covered.
final kFrameOver = <String>{
  for (var i = 1; i <= 8; i++) 'frame_pulse_vipx$i',
  for (var i = 1; i <= 8; i++) 'frame_pulse_svip$i',
  for (var i = 1; i <= 27; i++) 'frame_pulse_x$i',
  for (var i = 1; i <= 8; i++) ...{'frame_pulse_v$i', 'frame_pulse_w$i'}, // sold in the Store (storeframes.dart)
  ...kPostFrame.values,
};

/// the eight frames out of the owner's video (1 Jan): 40 pictures for exactly the 4 seconds they take there, in every size
final _videoFrame = RegExp(r'frame_pulse_v\d\.zip$');

class ZipAnim extends StatefulWidget {
  final String asset;
  final double size;
  final double? height; // set for a non-square area (picture is stretched to fill it)
  final int fps;
  const ZipAnim(this.asset, {super.key, required this.size, this.height, this.fps = 10});
  @override
  State<ZipAnim> createState() => _ZipAnimState();
}

class _ZipAnimState extends State<ZipAnim> with SingleTickerProviderStateMixin {
  List<ui.Image>? fr;
  AnimationController? a;
  int _nr = -1;

  @override
  void initState() {
    super.initState();
    final small = kFrameOver.any((f) => widget.asset == 'assets/$f.zip') && widget.size <= 130;
    loadZipFrames(widget.asset, px: small ? 288 : null).then((v) {
      if (!mounted || v.isEmpty) return;
      a = LightLoop(vsync: this, duration: Duration(milliseconds: v.length * 1000 ~/ (_videoFrame.hasMatch(widget.asset) ? 10 : widget.fps)))
        ..addListener(() {
          final n = (a!.value * (v.length - 1)).round();
          if (n != _nr) setState(() => _nr = n); // only when the next picture is due
        })
        ..repeat();
      setState(() => fr = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    a?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = fr;
    if (v == null || a == null) {
      return Image.asset(widget.asset.replaceAll('.zip', '.png'), width: widget.size, height: widget.height ?? widget.size,
          errorBuilder: (_, __, ___) => SizedBox(width: widget.size, height: widget.height ?? widget.size));
    }
    final img = v[(a!.value * (v.length - 1)).round()];
    final box = SizedBox(
        width: widget.size,
        height: widget.height ?? widget.size,
        child: RawImage(image: img, fit: widget.height == null ? BoxFit.contain : BoxFit.fill));
    // Mehfil never shows Second's frames as they are: every moving frame gets Mehfil's own colours
    if (kVibe && widget.asset.contains('frame_pulse_')) return hueShift(box, kVibeTurn);
    return box;
  }
}

/// Owner's moving overlay (sparkles or embers) laid over any badge / plate / frame so it looks alive.
Widget fxOver(Widget child, {String kind = 'fx_sparkle', int fps = 15}) => Stack(clipBehavior: Clip.none, children: [
      child,
      Positioned.fill(
        child: IgnorePointer(
          child: LayoutBuilder(
            builder: (_, c) => c.maxWidth.isFinite && c.maxWidth > 0
                ? ZipAnim('assets/$kind.zip', size: c.maxWidth, height: c.maxHeight, fps: fps)
                : const SizedBox(),
          ),
        ),
      ),
    ]);

// ------------------------------------------------------------------ animated profile pieces
/// ID level medal: low (Lv1-19), mid (Lv20-49), high (Lv50+).
Widget idLevelMedal(int lv, {double size = 40}) => SizedBox(
    width: size,
    height: size,
    child: SvgaView(lv >= 50 ? 'id_level_high' : (lv >= 20 ? 'id_level_mid' : 'id_level_low')));

/// Family Leader / Family Member moving nameplate.
/// Family level shields (owner's designs): wolf, axes, raven, lion, phoenix, cobra, dragon,
/// three-headed dragon - a new shield at family levels 1, 3, 6, 10, 15, 20, 30, 40.
const kFamShieldLv = [1, 3, 6, 10, 15, 20, 30, 40];
int famShieldTier(int lv) {
  var t = 0;
  for (var i = 0; i < kFamShieldLv.length; i++) {
    if (lv >= kFamShieldLv[i]) t = i;
  }
  return t;
}

Widget famShield(int lv, {double size = 24}) =>
    fxOver(PackPic('assets/fam_shield_${famShieldTier(lv)}.png', height: size),
        kind: famShieldTier(lv) >= 4 ? 'fx_embers' : 'fx_sparkle');

/// Family badge: the family's level shield + the moving family plate + the family's name.
/// (Second's own family plate will be the crown-and-wings Lv.100 design once its file arrives.)
/// A name the owner removed is shown nowhere, also in old chat lines and on cards of older apps.
Widget familyBadge(String name, {double height = 24, int lv = 1, List<Color>? cols}) =>
    FamCut.hidden(name) && FamCut.shown(name).isEmpty ? const SizedBox.shrink() : _familyBadge(FamCut.shown(name), height, lv, cols);

Widget _familyBadge(String name, double height, int lv, List<Color>? cols) => Row(mainAxisSize: MainAxisSize.min, children: [
      famShield(lv, size: height * 1.15),
      const SizedBox(width: 2),
      familyPlate(false, height: height),
      const SizedBox(width: 3),
      // family name shines more as the family level goes up (colour + glow follow the shield tier);
      // from the 3rd tier a light slides across it (its own colours, never the same as the name or ID)
      _famShine(lv, ShaderMask(
        shaderCallback: (r) => LinearGradient(colors: cols ?? const [
          // owner 20 Dec: the family name is shiny colour from the first level too (never plain grey)
          [Color(0xFFFFF3C4), Color(0xFF7FE3FF), Color(0xFFFFB3E6)],
          [Color(0xFFB9F6CA), Color(0xFFFFF59D), Color(0xFF6BCB77)],
          [Color(0xFFB3E5FC), Color(0xFFFFFFFF), Color(0xFF4FC3F7)],
          [Color(0xFFE1D5FF), Color(0xFFFFE08A), Color(0xFFB388FF)],
          [Color(0xFFFFCCBC), Color(0xFFFF8A65)],
          [Color(0xFFFFC1E3), Color(0xFFFF4FA3)],
          [Color(0xFFFFF3C4), Color(0xFFFFD45E), Color(0xFFE08A1E)],
          [Color(0xFFFFFFFF), Color(0xFFFFE08A), Color(0xFFFF4FA3), Color(0xFF7FE3FF)],
        ][famShieldTier(lv)]).createShader(r),
        child: Text(name.isEmpty ? 'FAMILY' : name,
            style: TextStyle(
                fontSize: height * 0.5,
                fontWeight: famShieldTier(lv) >= 4 ? FontWeight.w900 : FontWeight.w800,
                color: Colors.white,
                shadows: [
                  Shadow(
                      color: const Color(0xFFFFD45E).withValues(alpha: (0.35 + famShieldTier(lv) / 7 * 0.5).clamp(0.0, 0.85)),
                      blurRadius: 2.0 + famShieldTier(lv) * 1.5),
                ])),
      )),
      const SizedBox(width: 3),
      // family level pill: its colour changes with the family's shield tier
      Container(
        padding: EdgeInsets.symmetric(horizontal: height * 0.22, vertical: height * 0.04),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height),
          gradient: LinearGradient(colors: const [
            [Color(0xFF8D99AE), Color(0xFF4A5568)],
            [Color(0xFF6BCB77), Color(0xFF2E7D32)],
            [Color(0xFF4FC3F7), Color(0xFF1565C0)],
            [Color(0xFFB388FF), Color(0xFF5E35B1)],
            [Color(0xFFFF8A65), Color(0xFFD84315)],
            [Color(0xFFFF4FA3), Color(0xFFAD1457)],
            [Color(0xFFFFD45E), Color(0xFFE08A1E)],
            [Color(0xFFFFF3C4), Color(0xFFFF2D55)],
          ][famShieldTier(lv)]),
          border: Border.all(color: Colors.white54, width: 0.6),
        ),
        child: Text('Lv.$lv', style: TextStyle(fontSize: height * 0.38, fontWeight: FontWeight.w900, color: Colors.white)),
      ),
    ]);

Widget _famShine(int lv, Widget child) => Shine(child: child); // always shiny (owner 20 Dec)

Widget familyPlate(bool leader, {double height = 40}) => SizedBox(
    width: height * 1.78, height: height, child: SvgaView(leader ? 'nameplate_leader' : 'nameplate_member'));

/// Moving medals: unlock by level (mic 1, flame 3, diamond 5, shield 8, wealth 12, crown 20).
const kMedals = [
  ['badge_mic', 1], ['badge_flame', 3], ['badge_diamond', 5],
  ['badge_shield', 8], ['badge_wealth', 12], ['badge_crown', 20],
];

Widget medalsRow(int lv, {double size = 34, bool all = false}) => Wrap(spacing: 2, children: [
      for (final m in kMedals)
        Opacity(
          opacity: (all || lv >= (m[1] as int)) ? 1 : 0.25,
          child: SizedBox(width: size, height: size, child: SvgaView(m[0] as String)),
        ),
    ]);


// ------------------------------------------------------------------ moving nameplates + crests
// His pictures (dragon / eagle / bronze nameplates, Owner / Family Elite / Family crests)
// and Claude-made colour variants, all as SVGA in the server's svga/ folder.
const kNpVip = {1: 'np_bronze', 2: 'np_bronze_silver', 3: 'np_bronze_emerald', 4: 'np_bronze_sapphire',
  5: 'np_eagle_silver', 6: 'np_eagle_rose', 7: 'np_eagle', 8: 'np_eagle'};
const kNpSvip = {5: 'np_dragon_emerald', 6: 'np_dragon_blue', 7: 'np_dragon_ruby', 8: 'np_dragon'};

String nameplateFor(int vip, int svip, {bool owner = false}) {
  if (owner) return 'np_dragon';
  if (svip >= 5) return kNpSvip[svip.clamp(5, 8)] ?? 'np_dragon';
  return kNpVip[vip.clamp(1, 8)] ?? 'np_bronze';
}

Widget vipPlate(int vip, int svip, {bool owner = false, double height = 40}) =>
    SizedBox(width: height * 2.7, height: height, child: SvgaView(nameplateFor(vip, svip, owner: owner)));

/// Owner crest for ID 143, Family Elite crest for a family leader, Family crest for members.
Widget crest(String name, {double size = 48}) => SizedBox(width: size, height: size, child: SvgaView(name));

Widget crestsRow({bool owner = false, bool family = false, bool leader = false, double size = 48}) =>
    Row(mainAxisSize: MainAxisSize.min, children: [
      if (owner) crest('bd_owner', size: size),
      if (family) crest(leader ? 'bd_family_elite' : 'bd_family', size: size),
    ]);


/// Big moving WIN banner (his WIN design, SVGA from our server) over the screen for 3 s.
void showWin(BuildContext context, String text, {bool purple = false}) {
  final w = MediaQuery.of(context).size.width * 0.95;
  showDialog(
    context: context,
    barrierColor: Colors.black45,
    builder: (c) {
      Future.delayed(const Duration(milliseconds: 3200), () {
        if (Navigator.of(c).canPop()) Navigator.of(c).pop();
      });
      return GestureDetector(
        onTap: () => Navigator.pop(c),
        child: Material(
          color: Colors.transparent,
          child: Center(
            child: SizedBox(
              width: w,
              height: w * 262 / 700,
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(
                    child: SvgaView(purple ? 'win_banner_purple' : 'win_banner',
                        placeholder: Image.asset(purple ? 'assets/win_banner_purple.png' : 'assets/win_banner.png'))),
                Align(
                  alignment: const Alignment(0.15, 0),
                  child: SizedBox(
                    width: w * 0.34,
                    child: Text(text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Color(0xFFFFEBB0),
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
    },
  );
}
