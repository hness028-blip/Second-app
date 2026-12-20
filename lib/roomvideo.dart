// Room video: the shared video plays INSIDE the room as a screen at the top, the mic seats stay below it.
// YouTube links play in the YouTube player; any other link opens as a page in the same screen.
// Everyone joins at the same point (time since it was shared).
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

String? youTubeId(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return null;
  if (u.host.contains('youtu.be')) return u.pathSegments.isNotEmpty ? u.pathSegments.first : null;
  if (u.host.contains('youtube.com')) {
    if (u.queryParameters['v'] != null) return u.queryParameters['v'];
    final p = u.pathSegments;
    final i = p.indexWhere((s) => s == 'shorts' || s == 'embed' || s == 'live');
    if (i >= 0 && i + 1 < p.length) return p[i + 1];
  }
  return null;
}

class RoomVideoScreen extends StatefulWidget {
  final String url;
  final int startSec;
  final bool canClose;
  final VoidCallback onClose; // owner/admin: stop for everyone
  const RoomVideoScreen({super.key, required this.url, this.startSec = 0, this.canClose = false, required this.onClose});
  @override
  State<RoomVideoScreen> createState() => _RoomVideoScreenState();
}

class _RoomVideoScreenState extends State<RoomVideoScreen> {
  late final WebViewController c;
  bool small = false; // each person can fold the screen away

  @override
  void initState() {
    super.initState();
    c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black);
    final p = c.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false); // starts by itself
    }
    _load();
  }

  @override
  void didUpdateWidget(RoomVideoScreen o) {
    super.didUpdateWidget(o);
    if (o.url != widget.url) _load();
  }

  int vol = 70; // the video's own volume, 0-100
  bool showVol = false;

  void _setVol(int v) {
    vol = v;
    // YouTube: through its player; other sites: every <video>/<audio> on the page
    c.runJavaScript('if(typeof setVol==="function"){setVol($v);}else{document.querySelectorAll("video,audio").forEach(function(m){m.volume=${v / 100};});}')
        .catchError((_) {});
  }

  void _load() {
    final id = youTubeId(widget.url);
    if (id != null) {
      final start = widget.startSec < 0 ? 0 : widget.startSec;
      // YouTube player API so the app can set the video's own volume (owner 20 Dec: talk over a quiet video)
      final html = '''
<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;padding:0;background:#000;height:100%;overflow:hidden}#p{width:100%;height:100%}</style></head>
<body><div id="p"></div>
<script>
var player;var vol=$vol;
function onYouTubeIframeAPIReady(){player=new YT.Player('p',{width:'100%',height:'100%',videoId:'$id',
playerVars:{autoplay:1,playsinline:1,start:$start,rel:0,modestbranding:1},
events:{onReady:function(e){e.target.setVolume(vol);e.target.playVideo();}}});}
function setVol(v){vol=v;try{player.setVolume(v);if(v==0){player.mute();}else{player.unMute();}}catch(e){}}
</script><script src="https://www.youtube.com/iframe_api"></script></body></html>''';
      c.loadHtmlString(html, baseUrl: 'https://shutup.hness028.workers.dev/');
    } else {
      final u = Uri.tryParse(widget.url.trim());
      if (u != null && u.hasScheme) c.loadRequest(u);
    }
  }

  @override
  Widget build(BuildContext context) {
    // a little smaller than full width (owner 20 Dec)
    final w = MediaQuery.of(context).size.width * 0.86;
    return Container(
      margin: EdgeInsets.fromLTRB((MediaQuery.of(context).size.width - w) / 2, 2, (MediaQuery.of(context).size.width - w) / 2, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFD36A), width: 1.4),
        color: Colors.black,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // keep the player alive when folded (height 1) so the sound goes on
        SizedBox(height: small ? 1 : w * 9 / 16, child: WebViewWidget(controller: c)),
        if (showVol)
          Container(
            height: 34,
            color: const Color(0xFF14101E),
            child: Row(children: [
              const SizedBox(width: 8),
              const Text('Video volume', style: TextStyle(fontSize: 11, color: Colors.white70)),
              Expanded(
                child: Slider(
                  value: vol.toDouble(),
                  min: 0,
                  max: 100,
                  activeColor: const Color(0xFFFFD36A),
                  onChanged: (x) => setState(() => _setVol(x.round())),
                ),
              ),
              Text('$vol', style: const TextStyle(fontSize: 11, color: Colors.white70)),
              const SizedBox(width: 8),
            ]),
          ),
        Container(
          height: 28,
          color: const Color(0xFF14101E),
          child: Row(children: [
            const SizedBox(width: 8),
            const Icon(Icons.smart_display_rounded, size: 16, color: Color(0xFFFF4D6D)),
            const SizedBox(width: 6),
            const Expanded(
                child: Text('Room video', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
            // the video's own volume (separate from the mics)
            IconButton(
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: Icon(vol == 0 ? Icons.volume_off_rounded : (vol < 50 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
                  color: showVol ? const Color(0xFFFFD36A) : Colors.white70),
              onPressed: () => setState(() => showVol = !showVol),
            ),
            IconButton(
              padding: EdgeInsets.zero,
              iconSize: 18,
              icon: Icon(small ? Icons.expand_more_rounded : Icons.expand_less_rounded, color: Colors.white70),
              onPressed: () => setState(() => small = !small),
            ),
            if (widget.canClose)
              IconButton(
                padding: EdgeInsets.zero,
                iconSize: 18,
                icon: const Icon(Icons.close_rounded, color: Colors.white70),
                onPressed: widget.onClose,
              ),
          ]),
        ),
      ]),
    );
  }
}

/// Video picker inside the app: YouTube and other video / song sites open right here; find a video,
/// tap "Play in room" and it plays for everyone. Returns the video link, or '' to stop the video.
Future<String?> pickRoomVideo(BuildContext context, {bool playing = false}) =>
    Navigator.push<String>(context, MaterialPageRoute(builder: (_) => _VideoPicker(playing: playing)));

class _VideoPicker extends StatefulWidget {
  final bool playing;
  const _VideoPicker({required this.playing});
  @override
  State<_VideoPicker> createState() => _VideoPickerState();
}

class _VideoPickerState extends State<_VideoPicker> {
  static const sites = [
    ['YouTube', 'https://m.youtube.com'],
    ['YT Music', 'https://music.youtube.com'],
    ['Dailymotion', 'https://www.dailymotion.com'],
    ['Facebook', 'https://m.facebook.com/watch'],
    ['TikTok', 'https://www.tiktok.com/explore'],
    ['Instagram', 'https://www.instagram.com/reels/'],
    ['Vimeo', 'https://vimeo.com/watch'],
    ['MX Player', 'https://www.mxplayer.in'],
    ['ARY ZAP', 'https://www.aryzap.com'],
    ['Tamasha', 'https://tamashaweb.com'],
    ['Hotstar', 'https://www.hotstar.com'],
    ['ZEE5', 'https://www.zee5.com'],
    ['SonyLIV', 'https://www.sonyliv.com'],
    ['Netflix', 'https://www.netflix.com'],
    ['Prime Video', 'https://www.primevideo.com'],
    ['Bilibili', 'https://www.bilibili.tv'],
    ['Twitch', 'https://m.twitch.tv'],
    ['Rumble', 'https://rumble.com'],
    ['Spotify', 'https://open.spotify.com'],
    ['Google', 'https://www.google.com/search?tbm=vid&q=drama'],
  ];
  late final WebViewController c;
  String url = sites[0][1];
  int site = 0;

  @override
  void initState() {
    super.initState();
    c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onUrlChange: (ch) {
          if (ch.url != null && mounted) setState(() => url = ch.url!);
        },
        onPageFinished: (u) {
          if (mounted) setState(() => url = u);
        },
        // apps links (intent://, vnd.youtube:) stay inside
        onNavigationRequest: (r) => r.url.startsWith('http') ? NavigationDecision.navigate : NavigationDecision.prevent,
      ))
      ..loadRequest(Uri.parse(url));
  }

  bool get _isVideo {
    if (youTubeId(url) != null) return true;
    final u = Uri.tryParse(url);
    if (u == null || !u.hasScheme) return false;
    // any page past a site's home / search page can be played in the room (movie, drama, song pages)
    final home = sites.any((s) => Uri.parse(s[1]).host == u.host && (u.path.isEmpty || u.path == '/' || u.path == Uri.parse(s[1]).path));
    return !home && !u.path.contains('/search') && u.path.length > 1;
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) async {
          if (did) return;
          if (await c.canGoBack()) {
            c.goBack();
          } else if (context.mounted) {
            Navigator.pop(context);
          }
        },
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: const Color(0xFF14101E),
            title: const Text('Room video', style: TextStyle(fontWeight: FontWeight.w900)),
            actions: [
              if (widget.playing)
                TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('Stop video', style: TextStyle(color: Colors.redAccent))),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(44),
              child: SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
                  for (var i = 0; i < sites.length; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      child: ChoiceChip(
                        label: Text(sites[i][0]),
                        selected: site == i,
                        onSelected: (_) {
                          setState(() => site = i);
                          c.loadRequest(Uri.parse(sites[i][1]));
                        },
                      ),
                    ),
                ]),
              ),
            ),
          ),
          body: WebViewWidget(controller: c),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _isVideo ? const Color(0xFFFF2D55) : Colors.white24,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.play_circle_fill_rounded),
                label: Text(_isVideo ? 'Play in room' : 'Open a video, then tap here',
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                onPressed: () async {
                  final u = await c.currentUrl() ?? url;
                  if (context.mounted) Navigator.pop(context, u);
                },
              ),
            ),
          ),
        ),
      );
}
