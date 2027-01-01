// Room video: the shared video plays INSIDE the room as a screen at the top, the mic seats stay below it.
// YouTube links play in the YouTube player; any other link opens as a page in the same screen.
// Everyone joins at the same point (time since it was shared).
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'guard.dart' show Guard;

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
  final DateTime? at; // server time of the last start / pause / jump (null = just now)
  final double pos; // second of the video at that moment
  final bool stop; // paused for everyone
  final int vol; // 0-100, the same for everyone
  final bool quiet; // silent on this phone only (muted by the app owner)
  final bool canClose; // owner / admin: only they have the buttons
  final VoidCallback onClose; // stop for everyone
  final VoidCallback? onNext; // choose the next video
  final void Function(double pos, bool stop, int vol)? onSet; // for everyone
  const RoomVideoScreen(
      {super.key, required this.url, this.at, this.pos = 0, this.stop = false, this.vol = 70, this.quiet = false, this.canClose = false, required this.onClose, this.onNext, this.onSet});
  @override
  State<RoomVideoScreen> createState() => _RoomVideoScreenState();
}

class _RoomVideoScreenState extends State<RoomVideoScreen> {
  static const _base = 'https://shutup.hness028.workers.dev/';
  late final WebViewController c;
  Timer? _t;
  bool small = false; // each person can fold the screen away
  bool showVol = false;
  int? _drag; // the volume while the finger is on the slider

  bool _seen = false; // it really played on this phone
  int _st = -1; // YouTube's numbers: 1 plays, 2 paused, 3 loading
  double _dur = 0;
  bool _ended = false;
  String _err = '';
  String _page = ''; // other sites: the page of this video
  DateTime _back = DateTime(2020);

  bool get _yt => youTubeId(widget.url) != null;

  /// the second everybody has to be at now (the server's clock, not the phone's)
  double get _now {
    if (widget.stop || widget.at == null) return widget.pos;
    final s = DateTime.now().add(Guard.skew).difference(widget.at!).inMilliseconds / 1000;
    return widget.pos + (s < 0 ? 0 : s);
  }

  @override
  void initState() {
    super.initState();
    c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..addJavaScriptChannel('RoomVid', onMessageReceived: (m) => _heard(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        // nobody can wander off to another video on his own phone
        onNavigationRequest: (r) {
          if (!r.isMainFrame) return NavigationDecision.navigate;
          final ok = _yt ? r.url.startsWith(_base) : (r.url.startsWith('http') && !_seen);
          return ok ? NavigationDecision.navigate : NavigationDecision.prevent;
        },
        onPageFinished: (_) => _sync(),
      ));
    final p = c.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false); // starts by itself
    }
    _load();
    _t = Timer.periodic(const Duration(seconds: 3), (_) => _sync());
  }

  @override
  void didUpdateWidget(RoomVideoScreen o) {
    super.didUpdateWidget(o);
    if (o.url != widget.url) {
      _seen = false;
      _st = -1;
      _dur = 0;
      _ended = false;
      _err = '';
      _page = '';
      _load();
    } else if (o.at != widget.at || o.pos != widget.pos || o.stop != widget.stop || o.vol != widget.vol || o.quiet != widget.quiet) {
      _ended = false;
      _sync();
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _heard(String m) {
    if (!mounted) return;
    try {
      final d = jsonDecode(m) as Map<String, dynamic>;
      if (d['err'] != null) {
        setState(() => _err = 'This video can not be played in a room - choose another one');
        return;
      }
      if (d['end'] == 1) {
        if (!_ended) setState(() => _ended = true);
        return;
      }
      final st = (d['st'] as num?)?.toInt() ?? _st;
      _dur = (d['d'] as num?)?.toDouble() ?? _dur;
      final page = (d['h'] ?? '').toString();
      if (page.isNotEmpty && st == 1) {
        if (_page.isEmpty) {
          _page = page;
        } else if (page != _page && DateTime.now().difference(_back).inSeconds > 15) {
          _back = DateTime.now(); // the site went on to another video by itself: back to ours
          _seen = false;
          _page = '';
          _load();
        }
      }
      if (st != _st || (st == 1 && !_seen) || _ended) {
        setState(() {
          _st = st;
          if (st == 1) _seen = true;
          _ended = false;
        });
      }
    } catch (_) {}
  }

  /// puts this phone on the same second, paused or playing, as loud as everybody's
  void _sync() {
    final t = _now.toStringAsFixed(2), v = widget.quiet ? 0 : (_drag ?? widget.vol);
    final n = '${widget.at?.millisecondsSinceEpoch ?? 0}_${widget.pos}_${widget.stop}'; // changes when somebody pressed something
    c.runJavaScript(_yt ? 'if(typeof roomSync==="function"){roomSync($t,${widget.stop},$v,"$n");}' : '$_otherSites($t,${widget.stop},$v,"$n");').catchError((_) {});
  }

  /// other sites: the biggest video on the page fills the screen and follows the room
  static const _otherSites = '''
(function(t,p,v,n){
  var m=null,big=0,all=document.querySelectorAll('video');
  for(var i=0;i<all.length;i++){var a=(all[i].clientWidth*all[i].clientHeight)||1;if(a>big){big=a;m=all[i];}}
  if(!m)return;
  if(!m.__room){m.__room=1;m.style.cssText+=';position:fixed!important;left:0!important;top:0!important;width:100vw!important;height:100vh!important;z-index:2147483647!important;background:#000!important;object-fit:contain!important';}
  for(var j=0;j<all.length;j++){if(all[j]!==m)all[j].pause();}
  m.muted=(v==0);m.volume=v/100;
  var d=m.duration,fin=isFinite(d)&&d>0;
  if(fin&&t>=d-0.5){if(d<180){t=t%d;}else{if(!p){m.pause();RoomVid.postMessage('{"end":1}');return;}t=d-1;}}
  var now=Date.now();if(window.__rn!==n){window.__rn=n;window.__rc=0;}
  if(fin&&m.readyState>0&&Math.abs(m.currentTime-t)>(p?0.7:2.5)&&now>(window.__rc||0)){window.__rc=now+8000;m.currentTime=t;}
  if(p){if(!m.paused)m.pause();}else if(m.paused){var q=m.play();if(q&&q.catch)q.catch(function(){});}
  RoomVid.postMessage(JSON.stringify({st:m.paused?2:1,d:fin?d:0,h:location.origin+location.pathname}));
})''';

  void _load() {
    final id = youTubeId(widget.url);
    if (id != null) {
      final safe = id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
      final html = '''
<!DOCTYPE html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
<style>html,body{margin:0;padding:0;background:#000;height:100%;overflow:hidden}#p{width:100%;height:100%}</style></head>
<body><div id="p"></div>
<script>
var player,ready=false,cool=0,volNow=-1;
var want={t:${_now.toStringAsFixed(2)},p:${widget.stop},v:${widget.quiet ? 0 : widget.vol},n:'',at:Date.now()};
function say(o){try{RoomVid.postMessage(JSON.stringify(o));}catch(e){}}
function onYouTubeIframeAPIReady(){player=new YT.Player('p',{width:'100%',height:'100%',videoId:'$safe',
playerVars:{autoplay:want.p?0:1,controls:0,disablekb:1,fs:0,playsinline:1,start:Math.floor(want.t),rel:0,iv_load_policy:3},
events:{onReady:function(){ready=true;go();},onStateChange:function(e){if(e.data==0){say({end:1});}else{say({st:e.data});}},onError:function(e){say({err:e.data});}}});}
function roomSync(t,p,v,n){if(n!==want.n)cool=0;want={t:t,p:p,v:v,n:n,at:Date.now()};go();}
function go(){
  if(!ready)return;
  try{
    if(want.v!==volNow){volNow=want.v;player.setVolume(want.v);if(want.v==0){player.mute();}else{player.unMute();}}
    var t=want.p?want.t:want.t+(Date.now()-want.at)/1000;
    var st=player.getPlayerState(),cur=player.getCurrentTime()||0,d=player.getDuration()||0,live=false;
    try{live=player.getVideoData().isLive===true;}catch(e){}
    if(!live&&d>0&&t>=d-0.5){if(!want.p){player.pauseVideo();say({end:1});return;}t=d-1;}
    var now=Date.now();
    if(!live&&(st==1||st==2)&&Math.abs(cur-t)>(want.p?0.7:2.5)&&now>cool){cool=now+8000;player.seekTo(t,true);}
    if(want.p){if(st==1||st==3)player.pauseVideo();}else if(st!=1&&st!=3)player.playVideo();
    say({st:st,d:live?0:d});
  }catch(e){}
}
</script><script src="https://www.youtube.com/iframe_api"></script></body></html>''';
      c.loadHtmlString(html, baseUrl: _base);
    } else {
      final u = Uri.tryParse(widget.url.trim());
      if (u != null && u.hasScheme) c.loadRequest(u);
    }
  }

  void _set({double? pos, bool? stop, int? vol}) {
    var p = pos ?? _now;
    if (_dur > 1 && p > _dur - 1) p = _dur - 1;
    widget.onSet?.call(p < 0 ? 0 : p, stop ?? widget.stop, vol ?? widget.vol);
  }

  void _jump(int s) {
    final n = _now;
    _set(pos: (_dur > 1 && n > _dur ? _dur : n) + s);
  }

  Widget _b(IconData ic, VoidCallback f, {Color color = Colors.white70, double size = 20}) => InkWell(
        onTap: f,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5), child: Icon(ic, size: size, color: color)),
      );

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width * 0.86;
    const gold = Color(0xFFFFD36A);
    final vol = _drag ?? widget.vol;
    // while it plays no finger reaches the site itself; before that it does (an ad to skip, a play button)
    final shut = _seen && _st >= 1 && _st <= 3;
    return Container(
      margin: EdgeInsets.fromLTRB((MediaQuery.of(context).size.width - w) / 2, 2, (MediaQuery.of(context).size.width - w) / 2, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: gold, width: 1.4),
        color: Colors.black,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // keep the player alive when folded (height 1) so the sound goes on
        SizedBox(
          height: small ? 1 : w * 9 / 16,
          child: Stack(children: [
            Positioned.fill(child: WebViewWidget(controller: c)),
            if (shut) Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () {})),
            if (_ended || _err.isNotEmpty)
              Positioned.fill(
                child: Container(
                  color: Colors.black,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(12),
                  child: Text(_err.isNotEmpty ? _err : 'The video is over', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                ),
              ),
          ]),
        ),
        if (showVol && widget.canClose)
          Container(
            height: 34,
            color: const Color(0xFF14101E),
            child: Row(children: [
              const SizedBox(width: 8),
              const Text('Volume for everyone', style: TextStyle(fontSize: 11, color: Colors.white70)),
              Expanded(
                child: Slider(
                  value: vol.clamp(0, 100).toDouble(),
                  min: 0,
                  max: 100,
                  activeColor: gold,
                  onChanged: (x) {
                    setState(() => _drag = x.round());
                    _sync();
                  },
                  onChangeEnd: (x) {
                    _set(vol: x.round());
                    setState(() => _drag = null);
                  },
                ),
              ),
              Text('$vol', style: const TextStyle(fontSize: 11, color: Colors.white70)),
              const SizedBox(width: 8),
            ]),
          ),
        Container(
          height: 32,
          color: const Color(0xFF14101E),
          child: Row(children: [
            const SizedBox(width: 8),
            const Icon(Icons.smart_display_rounded, size: 16, color: Color(0xFFFF4D6D)),
            const SizedBox(width: 6),
            Expanded(
                child: Text(widget.stop ? 'Paused' : 'Room video',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
            if (widget.canClose) ...[
              _b(Icons.replay_10_rounded, () => _jump(-10)),
              _b(widget.stop ? Icons.play_arrow_rounded : Icons.pause_rounded, () => _set(stop: !widget.stop), color: gold, size: 23),
              _b(Icons.forward_10_rounded, () => _jump(10)),
              if (widget.onNext != null) _b(Icons.skip_next_rounded, widget.onNext!),
              _b(vol == 0 ? Icons.volume_off_rounded : Icons.volume_up_rounded, () => setState(() => showVol = !showVol), color: showVol ? gold : Colors.white70),
            ],
            _b(small ? Icons.expand_more_rounded : Icons.expand_less_rounded, () => setState(() => small = !small)),
            if (widget.canClose) _b(Icons.close_rounded, widget.onClose),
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
