// Pictures made small enough to be saved with a room / gift: moving GIFs (they keep moving) and photos.
// Every function here runs in the background (compute), so the app never freezes.
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// every [step]-th picture of a moving GIF (a long GIF still moves, with fewer pictures)
img.Image? _thin(img.Image g, int step) {
  if (step <= 1 || g.frames.length < 2) return g;
  img.Image? a;
  for (var i = 0; i < g.frames.length; i += step) {
    final f = img.Image.from(g.frames[i], noAnimation: true);
    f.frameDuration = g.frames[i].frameDuration * step;
    if (a == null) {
      a = f;
    } else {
      a.addFrame(f);
    }
  }
  return a;
}

/// (bytes, most bytes) -> a square moving GIF, or null when it can not be made small enough
Uint8List? gifSquare((Uint8List, int) x) {
  try {
    final g = img.decodeGif(x.$1);
    if (g == null) return null;
    for (final step in const [1, 2, 3, 4, 6, 9]) {
      final src = _thin(g, step);
      if (src == null) continue;
      for (final size in const [160, 136, 116, 96]) {
        final out = img.encodeGif(img.copyResizeCropSquare(src, size: size, interpolation: img.Interpolation.average), samplingFactor: 20);
        if (out.length <= x.$2) return out;
      }
    }
  } catch (_) {}
  return null;
}

/// (bytes, most bytes) -> the whole moving GIF in its own shape (room background)
Uint8List? gifWhole((Uint8List, int) x) {
  if (x.$1.length <= x.$2) return x.$1;
  try {
    final g = img.decodeGif(x.$1);
    if (g == null) return null;
    for (final step in const [1, 2, 3, 5]) {
      final src = _thin(g, step);
      if (src == null) continue;
      for (final w in const [360, 280, 220, 170]) {
        if (w >= g.width && w != 170) continue;
        final out = img.encodeGif(img.copyResize(src, width: w, interpolation: img.Interpolation.average), samplingFactor: 20);
        if (out.length <= x.$2) return out;
      }
    }
  } catch (_) {}
  return null;
}

/// (bytes, width, most bytes) -> a photo as a small JPEG
Uint8List? photoJpeg((Uint8List, int, int) x) {
  try {
    var p = img.decodeImage(x.$1);
    if (p == null) return null;
    if (p.width > x.$2) p = img.copyResize(p, width: x.$2, interpolation: img.Interpolation.average);
    for (final q in const [82, 70, 58, 45, 32]) {
      final out = img.encodeJpg(p, quality: q);
      if (out.length <= x.$3) return out;
    }
  } catch (_) {}
  return null;
}
