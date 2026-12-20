# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: MOVIES / DRAMAS / SONGS / VIDEOS by voice + battery saver
#   "KGF movie dekhni hai", "KGF ke page pe le chalo", "Ertugrul drama lagao",
#   "KGF kahan dekh sakte hain"  -> searches the web (JustWatch for his country + web search)
#        for where the exact title can be watched LEGALLY, in this order:
#        1) FREE (free / free with ads), 2) apps already on his phone, 3) rent, 4) buy,
#        5) other subscriptions (Netflix etc.). Says the options aloud (which one is free),
#        then opens the best one right on that title's page (app if installed, else browser).
#        Nothing official found -> opens the web search page "<title> watch online".
#        "doosra kholo" / "number 2 kholo" -> opens another option.
#   "<gaana/video> chalao", "youtube pe <x> chalao", "<x> gaana lagao"
#        -> YouTube search, then plays the first result.
#   Pirate / free-download sites are never opened.
#   "battery saver on karo / band karo" -> opens the battery saver switch page.
import json
import re
import threading
import time
import urllib.parse
import urllib.request

from affi_base import *  # noqa
from kivy.clock import Clock

# legal places to watch (domain part -> name)
LEGAL = [
    ("netflix.com", "Netflix"), ("primevideo.com", "Prime Video"), ("amazon.", "Prime Video"),
    ("youtube.com", "YouTube"), ("youtu.be", "YouTube"), ("hotstar.com", "Disney+ Hotstar"),
    ("disneyplus.com", "Disney+"), ("zee5.com", "ZEE5"), ("tamashaweb.com", "Tamasha"),
    ("tapmad.com", "Tapmad"), ("jiocinema.com", "JioCinema"), ("sonyliv.com", "SonyLIV"),
    ("tv.apple.com", "Apple TV"), ("mxplayer.in", "MX Player"), ("crunchyroll.com", "Crunchyroll"),
    ("hulu.com", "Hulu"), ("max.com", "Max"), ("paramountplus.com", "Paramount+"),
    ("peacocktv.com", "Peacock"), ("crave.ca", "Crave"), ("tubitv.com", "Tubi"), ("pluto.tv", "Pluto TV"),
    ("plex.tv", "Plex"), ("play.google.com", "Google TV"), ("aha.video", "aha"),
    ("sunnxt.com", "Sun NXT"), ("erosnow.com", "Eros Now"), ("trtizle.com", "TRT Izle"),
    ("hbo.com", "HBO"), ("starz.com", "Starz"), ("cbc.ca", "CBC Gem"),
]
# provider name word -> Android package (to know what he already has)
PKGS = {
    "netflix": "com.netflix.mediaclient", "prime": "com.amazon.avod.thirdpartyclient",
    "amazon": "com.amazon.avod.thirdpartyclient", "youtube": "com.google.android.youtube",
    "hotstar": "in.startv.hotstar", "disney": "com.disney.disneyplus", "zee5": "com.graymatrix.did",
    "tamasha": "com.tamasha", "tapmad": "com.tapmad.tapmadtv", "jiocinema": "com.jio.media.ondemand",
    "sonyliv": "com.sonyliv", "apple": "com.apple.atve.androidtv.appletv", "mx player": "com.mxtech.videoplayer.ad",
    "crunchyroll": "com.crunchyroll.crunchyroid", "hulu": "com.hulu.plus", "max": "com.wbd.stream",
    "paramount": "com.cbs.app", "peacock": "com.peacocktv.peacockandroid", "crave": "ca.bellmedia.cravetv",
    "tubi": "com.tubitv", "pluto": "tv.pluto.android", "plex": "com.plexapp.android",
    "google tv": "com.google.android.videos", "cbc": "ca.cbc.android.cbctv",
}
PIRATE = re.compile(r"(torrent|yts|1337|piratebay|pirate|filmy|moviesflix|9xmovies|vegamovies|"
                    r"hdhub|katmovie|bolly4u|worldfree|khatrimaza|tamilrockers|isaimini|123movies|"
                    r"fmovies|putlocker|gomovies|soap2day|download)", re.I)
MONEY = {"FREE": "FREE", "ADS": "FREE (ads ke saath)", "FLATRATE": "subscription",
         "RENT": "kiraye pe", "BUY": "khareed ke", "CINEMA": "cinema mein"}
MOVIE_WORDS = r"(movie|movies|film|filam|picture|drama|dramay|serial|season|series|web series|show|cartoon|anime|episode)"
SONG_WORDS = r"(gaana|gana|ganay|gaane|song|songs|naat|qawwali|video|videos|trailer|nasheed|music)"
NOT_MEDIA = re.compile(r"\b(map|rasta|raasta|location|alarm|torch|light|lock|timer|reminder|wifi|"
                       r"bluetooth|data|call|message|whatsapp|termux|code|setting|settings|awaaz|volume|app|apps)\b")


def _clean_title(s):
    s = re.sub(r"\b(mujhe|meko|mjhe|main|mai|hum|humein|ko|wali|wala|wale|ki|ka|ke|koi|achhi|acchi|"
               r"zara|please|plz|ab|abhi|phone pe|mobile pe|online|free)\b", " ", s)
    s = re.sub(r"\b%s\b" % MOVIE_WORDS, " ", s)
    return " ".join(s.split()).strip(" -")


class AppPart58:

    # ------------------------------------------------------------ helpers
    def _p58_country(self):
        try:
            c = str(autoclass("java.util.Locale").getDefault().getCountry() or "").upper()
            if len(c) == 2:
                return c
        except Exception:
            pass
        return "PK"

    def _p58_has(self, provider):
        p = provider.lower()
        for k, pkg in PKGS.items():
            if k in p:
                try:
                    ctx = autoclass("org.kivy.android.PythonActivity").mActivity
                    ctx.getPackageManager().getPackageInfo(pkg, 0)
                    return True
                except Exception:
                    return False
        return False

    def _p58_post(self, url, body, timeout=15):
        try:
            import certifi
            import ssl
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = None
        req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"),
                                     headers={"User-Agent": "Mozilla/5.0 AFFI", "Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
            return json.loads(r.read().decode("utf-8", "ignore"))

    def _p58_rank(self, o):
        # free first, then apps he has, then rent, buy, then other subscriptions
        if o["kind"] in ("FREE", "ADS"):
            return 0
        if o.get("has"):
            return 1
        return {"RENT": 2, "BUY": 3, "FLATRATE": 4}.get(o["kind"], 5)

    def _p58_justwatch(self, title, country):
        q = ("query S($c:Country!,$l:Language!,$q:String!){popularTitles(country:$c,first:3,"
             "filter:{searchQuery:$q}){edges{node{content(country:$c,language:$l){title originalReleaseYear}"
             " offers(country:$c,platform:WEB){monetizationType standardWebURL package{clearName}}}}}}")
        d = self._p58_post("https://apis.justwatch.com/graphql",
                           {"query": q, "variables": {"c": country, "l": "en", "q": title}})
        edges = (((d or {}).get("data") or {}).get("popularTitles") or {}).get("edges") or []
        if not edges:
            return "", []
        node = edges[0].get("node") or {}
        name = ((node.get("content") or {}).get("title")) or title
        year = ((node.get("content") or {}).get("originalReleaseYear")) or ""
        out, seen = [], set()
        for o in node.get("offers") or []:
            url = o.get("standardWebURL") or ""
            prov = ((o.get("package") or {}).get("clearName")) or ""
            kind = o.get("monetizationType") or ""
            if not url or not prov or PIRATE.search(url) or (prov, kind) in seen:
                continue
            seen.add((prov, kind))
            out.append({"name": prov, "url": url, "kind": kind, "has": self._p58_has(prov)})
        out.sort(key=self._p58_rank)
        return ("%s (%s)" % (name, year)) if year else name, out[:6]

    def _p58_websearch(self, title):
        html = self._p32_get("https://html.duckduckgo.com/html/?q=" +
                             urllib.parse.quote(title + " watch online official"), timeout=15)
        out, seen = [], set()
        for m in re.finditer(r'href="([^"]+)"', html):
            u = m.group(1)
            if "uddg=" in u:
                u = urllib.parse.unquote(u.split("uddg=", 1)[1].split("&", 1)[0])
            if not u.startswith("http") or PIRATE.search(u):
                continue
            for dom, name in LEGAL:
                if dom in u and name not in seen:
                    seen.add(name)
                    free = name in ("Tubi", "Pluto TV", "MX Player", "Plex")
                    out.append({"name": name, "url": u, "kind": "ADS" if free else "", "has": self._p58_has(name)})
                    break
            if len(out) >= 5:
                break
        out.sort(key=self._p58_rank)
        return out

    def _p58_open(self, url):
        def ui(dt):
            try:
                self.open_url(url)
            except Exception as e:
                self._p32_out("Link nahi khula: " + str(e)[:60])
        Clock.schedule_once(ui)

    # ------------------------------------------------------------ movies
    def _p58_watch(self, title):
        title = title.strip()
        if not title:
            return self.say("Kaun si movie ya drama dekhni hai? Naam batayen.")
        self._p32_out("'%s' kahan dekh sakte hain, pehle free jagah dhoond rahi hoon..." % title)
        country = self._p58_country()

        def go():
            name, opts = title, []
            try:
                name, opts = self._p58_justwatch(title, country)
                name = name or title
            except Exception:
                opts = []
            if not opts:
                try:
                    opts = self._p58_websearch(title)
                except Exception:
                    opts = []
            self._p58_opts, self._p58_idx, self._p58_at = opts, 0, time.time()
            if not opts:
                self._p32_out("'%s' ki koi official jagah nahi mili. Web search khol rahi hoon, wahan se chun lein."
                              % title)
                self._p58_open("https://www.google.com/search?q=" + urllib.parse.quote(title + " watch online"))
                return
            parts = []
            for i, o in enumerate(opts[:4]):
                tag = MONEY.get(o["kind"], "")
                if o.get("has") and o["kind"] not in ("FREE", "ADS"):
                    tag = (tag + ", aap ke phone mein hai").strip(", ")
                parts.append("%d. %s%s" % (i + 1, o["name"], (" (%s)" % tag) if tag else ""))
            best = opts[0]
            free = best["kind"] in ("FREE", "ADS")
            head = "%s %s" % (name, "free mein mil gayi!" if free else "free mein nahi mili.")
            msg = "%s Jagah: %s. %s khol rahi hoon. Koi aur chahiye to 'number 2 kholo' bolein." % (
                head, ", ".join(parts), best["name"])
            self._p32_out(msg)
            self._p58_open(best["url"])
        threading.Thread(target=go, daemon=True).start()

    def _p58_next(self, n=None):
        opts = getattr(self, "_p58_opts", [])
        if not opts:
            return self.say("Pehle movie ka naam batayen.")
        i = (n - 1) if n else getattr(self, "_p58_idx", 0) + 1
        if not (0 <= i < len(opts)):
            return self.say("Itne options nahi hain. %d jagah mili thin." % len(opts))
        self._p58_idx = i
        self.say("%s khol rahi hoon." % opts[i]["name"])
        self._p58_open(opts[i]["url"])

    # ------------------------------------------------------------ songs / videos
    def _p58_play(self, q):
        q = " ".join(q.split())
        if not q:
            return self.say("Kya chalaun? Naam batayen.")
        try:
            self.do_action({"a": "youtube", "q": q})
        except Exception:
            pass
        self._p32_out("YouTube pe '%s' chala rahi hoon..." % q)

        def tap(dt):
            try:
                self.do_action({"a": "tap_item", "count": 1})
            except Exception:
                pass
        Clock.schedule_once(tap, 4.0)

    # ------------------------------------------------------------ commands
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            done = self._p58_cmd(t)
        except Exception as e:
            try:
                self.heard_lbl.text = "> movie error: " + str(e)[:80]
            except Exception:
                pass
            done = False
        if done:
            return None
        return super().run_command(text, original)

    def _p58_cmd(self, t):
        if not t:
            return False
        # battery saver
        if re.search(r"\bbattery\s*saver\b", t) or re.search(r"\b(power saving|bijli bachao)\b", t):
            try:
                Intent = autoclass("android.content.Intent")
                it = Intent("android.settings.BATTERY_SAVER_SETTINGS")
                it.addFlags(0x10000000)
                autoclass("org.kivy.android.PythonActivity").mActivity.startActivity(it)
                self.say("Battery saver ka page khol diya, wahan switch on ya off kar dein.")
            except Exception:
                self.say("Battery saver ka page nahi khula.")
            return True
        # another option of the last movie search
        if time.time() - getattr(self, "_p58_at", 0) < 900:
            m = re.match(r"^(?:number |no )?(\d) (?:number )?(?:wala |wali )?(?:kholo|khol do|lagao|chalao)$", t)
            if m:
                self._p58_next(int(m.group(1)))
                return True
            if t in ("doosra kholo", "dusra kholo", "doosri kholo", "dusri kholo", "agla kholo", "koi aur kholo",
                     "next kholo", "doosri jagah kholo"):
                self._p58_next()
                return True
        if NOT_MEDIA.search(t):
            return False
        # where to watch / watch a movie or drama
        m = re.match(r"^(?:mujhe |humein |hum )?(.+?) (?:dekhni|dekhna|dekhne)(?: (?:hai|he|hain|h))?$", t) \
            or re.match(r"^(.+?) (?:kahan|kahaan|kidhar|kaha) (?:dekh|dekhein|dekhen|dekhun|milegi|milega|available)\b.*$", t) \
            or re.match(r"^(.+?) (?:ke|ki|ka) page (?:pe|par) (?:le chalo|le jao|kholo|khol do)$", t)
        if m:
            raw = m.group(1)
            if re.search(r"\b%s\b" % SONG_WORDS, raw) and not re.search(r"\b%s\b" % MOVIE_WORDS, raw):
                self._p58_play(re.sub(r"\b(mujhe|ka|ki|ke|koi)\b", " ", raw))
                return True
            title = _clean_title(raw)
            if title:
                self._p58_watch(title)
                return True
        # play: "youtube pe <x> chalao", "<x> movie/drama lagao", "<x> gaana chalao"
        m = re.match(r"^youtube (?:pe|par|mein) (.+?) (?:chalao|chala do|lagao|laga do|play karo|bajao)$", t)
        if m:
            self._p58_play(m.group(1))
            return True
        m = re.match(r"^(.+?) (?:lagao|laga do|chalao|chala do|play karo|bajao|baja do|on karo|on kar do)$", t)
        if m:
            raw = m.group(1)
            if re.search(r"\b%s\b" % MOVIE_WORDS, raw):
                title = _clean_title(raw)
                if title:
                    self._p58_watch(title)
                    return True
            if re.search(r"\b%s\b" % SONG_WORDS, raw):
                self._p58_play(re.sub(r"\b(mujhe|koi|ka|ki|ke)\b", " ", raw))
                return True
        return False
