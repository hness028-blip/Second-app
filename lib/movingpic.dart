// Moving pictures (GIF) as small, clear animated WebP (owner 25 Dec: GIF DPs looked broken and grainy).
// A GIF has only 256 colours, so a small GIF gets dots all over; WebP keeps every colour and is far smaller,
// so the same picture can be bigger and sharper. The phone's own encoder makes each frame (channel 'webpFrame'),
// here they are put together into one moving file. Every phone shows it like any other picture.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';

import 'gifpic.dart';

const _ch = MethodChannel('second/keepalive');

class _Fr {
  final ui.Image im;
  int ms;
  _Fr(this.im, this.ms);
}

/// one frame drawn w x h (cut to fill), as WebP
Future<Uint8List?> _enc(ui.Image im, int w, int h, int q) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  final s = (w / im.width) > (h / im.height) ? w / im.width : h / im.height;
  final sw = w / s, sh = h / s;
  c.drawImageRect(
      im,
      ui.Rect.fromLTWH((im.width - sw) / 2, (im.height - sh) / 2, sw, sh),
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium);
  final pic = rec.endRecording();
  final out = await pic.toImage(w, h);
  pic.dispose();
  final bd = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
  out.dispose();
  if (bd == null) return null;
  return _ch.invokeMethod<Uint8List>('webpFrame', {'rgba': bd.buffer.asUint8List(), 'w': w, 'h': h, 'q': q});
}

void _u24(BytesBuilder b, int v) => b.add([v & 255, (v >> 8) & 255, (v >> 16) & 255]);
void _u32(BytesBuilder b, int v) => b.add([v & 255, (v >> 8) & 255, (v >> 16) & 255, (v >> 24) & 255]);
void _chunk(BytesBuilder b, String id, List<int> data) {
  b.add(ascii.encode(id));
  _u32(b, data.length);
  b.add(data);
  if (data.length.isOdd) b.addByte(0);
}

/// still WebP files + how long each stays (ms) -> one moving WebP that runs for ever
Uint8List? webpJoin(List<Uint8List> files, List<int> ms, int w, int h) {
  final body = BytesBuilder();
  var alpha = false;
  for (var i = 0; i < files.length; i++) {
    final f = files[i];
    if (f.length < 20) return null;
    final d = ByteData.sublistView(f);
    final data = BytesBuilder();
    var at = 12;
    while (at + 8 <= f.length) {
      final id = String.fromCharCodes(f, at, at + 4);
      final n = d.getUint32(at + 4, Endian.little);
      if (at + 8 + n > f.length) break;
      if (id == 'ALPH' || id == 'VP8 ' || id == 'VP8L') {
        if (id != 'VP8 ') alpha = true;
        _chunk(data, id, Uint8List.sublistView(f, at + 8, at + 8 + n));
      }
      at += 8 + n + (n.isOdd ? 1 : 0);
    }
    if (data.isEmpty) return null;
    final fr = BytesBuilder();
    _u24(fr, 0);
    _u24(fr, 0);
    _u24(fr, w - 1);
    _u24(fr, h - 1);
    _u24(fr, ms[i].clamp(20, 5000));
    fr.addByte(2); // every frame is a whole picture: replaces the one before
    fr.add(data.takeBytes());
    _chunk(body, 'ANMF', fr.takeBytes());
  }
  final x = BytesBuilder();
  x.add([alpha ? 0x12 : 0x02, 0, 0, 0]);
  _u24(x, w - 1);
  _u24(x, h - 1);
  final all = BytesBuilder();
  all.add(ascii.encode('WEBP'));
  _chunk(all, 'VP8X', x.takeBytes());
  _chunk(all, 'ANIM', const [0, 0, 0, 0, 0, 0]);
  all.add(body.takeBytes());
  final riff = all.takeBytes();
  final out = BytesBuilder();
  _chunk(out, 'RIFF', riff);
  return out.takeBytes();
}

/// A GIF as a small moving picture of at most [most] bytes. [square] = cut square (DP, room picture, gift),
/// else its own shape. Tries big and clear first; a long GIF gets fewer frames but keeps its speed.
/// null = could not be made small enough.
Future<Uint8List?> movingSmall(Uint8List gif, int most, {bool square = true, int maxW = 256}) async {
  final frames = <_Fr>[];
  try {
    final codec = await ui.instantiateImageCodec(gif);
    final count = codec.frameCount;
    // very long GIFs: read every 2nd / 3rd frame, so the phone's memory is safe
    final skip = (count / 120).ceil().clamp(1, 20);
    for (var i = 0; i < count; i++) {
      final f = await codec.getNextFrame();
      final ms = f.duration.inMilliseconds < 20 ? 100 : f.duration.inMilliseconds;
      if (i % skip != 0) {
        frames.last.ms += ms;
        f.image.dispose();
        continue;
      }
      // keep a smaller copy when the GIF is large
      final big = f.image.width > maxW * 2 && f.image.height > maxW * 2;
      if (!big) {
        frames.add(_Fr(f.image, ms));
      } else {
        final k = maxW * 1.5 / (f.image.width < f.image.height ? f.image.width : f.image.height);
        final w = (f.image.width * k).round(), h = (f.image.height * k).round();
        final rec = ui.PictureRecorder();
        ui.Canvas(rec).drawImageRect(f.image, ui.Rect.fromLTWH(0, 0, f.image.width.toDouble(), f.image.height.toDouble()),
            ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..filterQuality = ui.FilterQuality.medium);
        final p = rec.endRecording();
        frames.add(_Fr(await p.toImage(w, h), ms));
        p.dispose();
        f.image.dispose();
      }
    }
    codec.dispose();
    if (frames.isEmpty) return null;
    final iw = frames.first.im.width, ih = frames.first.im.height;
    final side = square ? (iw < ih ? iw : ih) : iw;
    final avg = frames.fold<int>(0, (a, f) => a + f.ms) / frames.length;
    final first = (50 / avg).ceil().clamp(1, 4); // 20 pictures a second is smooth enough
    for (final step in {first, first * 2, first * 3, first * 4, first * 6}) {
      if (step > 1 && frames.length ~/ step < 4) break;
      final keep = [for (var i = 0; i < frames.length; i += step) i];
      final ms = [for (final i in keep) frames.skip(i).take(step).fold<int>(0, (a, f) => a + f.ms)];
      for (final t in const [(1.0, 72), (0.875, 66), (0.75, 62), (0.69, 54), (0.62, 48), (0.5, 45)]) {
        var w = (maxW * t.$1).round();
        if (w > side) {
          if (t.$1 > 0.5) continue; // never blow a small GIF up
          w = side;
        }
        final h = square ? w : (w * ih / iw).round();
        if (w < 16 || h < 16) return null;
        // 4 frames tell how big the whole will be
        var sum = 0;
        final probe = {0, keep.length ~/ 4, keep.length ~/ 2, keep.length * 3 ~/ 4};
        for (final p in probe) {
          final e = await _enc(frames[keep[p]].im, w, h, t.$2);
          if (e == null) return null;
          sum += e.length;
        }
        if (sum / probe.length * keep.length > most * 0.97) continue;
        final parts = <Uint8List>[];
        var n = 0;
        for (final i in keep) {
          final e = await _enc(frames[i].im, w, h, t.$2);
          if (e == null) return null;
          parts.add(e);
          n += e.length + 24;
          if (n > most) break;
        }
        if (n > most) continue;
        final out = webpJoin(parts, ms, w, h);
        if (out != null && out.length <= most) return out;
      }
    }
  } catch (_) {
  } finally {
    for (final f in frames) {
      f.im.dispose();
    }
  }
  return null;
}

/// the square moving picture for a DP, room picture or gift; the old GIF way only if the phone can not make WebP
Future<Uint8List?> movingSquare(Uint8List gif, int most) async =>
    await movingSmall(gif, most) ?? await compute(gifSquare, (gif, most));

/// two still pictures out of a GIF (start and middle) for the picture check
Future<List<Uint8List>> gifStills(Uint8List gif) async {
  final out = <Uint8List>[];
  try {
    final codec = await ui.instantiateImageCodec(gif, targetWidth: 320);
    final mid = codec.frameCount ~/ 2;
    for (var i = 0; i <= mid; i++) {
      final f = await codec.getNextFrame();
      if (i == 0 || i == mid) {
        final b = await f.image.toByteData(format: ui.ImageByteFormat.png);
        if (b != null) out.add(b.buffer.asUint8List());
      }
      f.image.dispose();
    }
    codec.dispose();
  } catch (_) {}
  return out;
}
