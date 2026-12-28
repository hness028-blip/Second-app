import 'dart:io';
void main() async {
  final h = HttpClient()..connectionTimeout = const Duration(seconds: 15)..maxConnectionsPerHost = 6;
  final q = await h.getUrl(Uri.parse('https://github.com/hness028-blip/Second-app/releases/download/ludo-pack-1/pack.bin'));
  q.headers.set('Range', 'bytes=67628320-68080431');
  final r = await q.close();
  print('PROBE ${r.statusCode} len ${r.contentLength} redirects ${r.redirects.length} ${r.headers.value('content-range')}');
  final out = BytesBuilder(copy: false);
  var n = 0;
  await for (final x in r) { out.add(x); n++; }
  final b = out.takeBytes();
  print('PROBE got ${b.length} in $n parts buffer ${b.buffer.lengthInBytes}');
  h.close();
}
