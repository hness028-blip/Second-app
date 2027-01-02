// A room's own data goes before the big moving pictures (owner 2 Jan: with the new frames a room stood empty at first).
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second/pack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HttpOverrides.global = null;
  test('pictures wait while a room opens, a played gift does not; in a room only two at a time', () async {
    {
      var open = 0, most = 0, sent = 0;
      final srv = await HttpServer.bind('127.0.0.1', 0);
      srv.listen((q) async {
        open++;
        most = open > most ? open : most;
        final m = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(q.headers.value('range')!)!;
        final n = int.parse(m.group(2)!) - int.parse(m.group(1)!) + 1;
        q.response.statusCode = 206;
        q.response.contentLength = n;
        await Future.delayed(const Duration(milliseconds: 60));
        q.response.add(List.filled(n, 7));
        sent++;
        open--;
        await q.response.close();
      });
      packHome = 'http://127.0.0.1:${srv.port}';
      final no = 100000 + DateTime.now().millisecondsSinceEpoch % 100000; // never on this computer yet
      Pack.index = {for (var i = 0; i < 10; i++) 'assets/t$i.webp': (i * 1000, 1000, no)};

      final end = Pack.first();
      final l = [for (var i = 0; i < 8; i++) Pack.get('assets/t$i.webp')];
      await Future.delayed(const Duration(milliseconds: 300));
      expect(sent, 0);
      expect(await Pack.rush('assets/t9.webp'), true); // somebody plays it right now
      expect(sent, 1);

      Pack.rooms = 1;
      most = 0;
      end();
      end();
      expect(Pack.waiting, false);
      expect((await Future.wait(l)).map((b) => b!.length), List.filled(8, 1000));
      expect(most, 2);
      Pack.rooms = 0;

      // never for ever
      Pack.first(const Duration(milliseconds: 200));
      expect((await Pack.get('assets/t8.webp').timeout(const Duration(seconds: 3)))!.length, 1000);
      await srv.close(force: true);
      try {
        Directory('${Pack.dir}$no').deleteSync(recursive: true);
      } catch (_) {}
    }
  });
}
