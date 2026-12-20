# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: NEWS + NAYE MESSAGES SUNAO
#   NEWS (fresh headlines from Google News, no key needed):
#     "aaj ki khabar", "news sunao", "khabrein sunao" -> asks "kahan ki?" if he has no favourite yet
#     "pakistan ki khabar", "india ki news", "canada ki khabrein", "duniya ki khabar",
#     "sports ki khabar", "pakistan ki business news", "tech news", ...
#     AI (Gemini; for the owner Claude + Gemini together) tells them A to Z in his language.
#     "aur sunao" = next ones, "3 ki detail" / "detail mein batao 3" = more about number 3,
#     "meri news country canada rakho" = favourite. The morning briefing also adds 3 headlines.
#   NAYE MESSAGES SUNAO (needs ShutUp Accessibility on):
#     "naye messages sunao", "notifications sunao", "kis ka message aaya" - reads new
#     WhatsApp / SMS / Messenger / Instagram / Telegram / Gmail ... notifications aloud.
#     Codes / OTP / passwords are never read aloud.
import datetime
import json
import re
import threading
import time
import urllib.parse

from affi_base import *  # noqa

COUNTRIES = {
    # word -> (label, hl, gl, ceid)
    "pakistan": ("Pakistan", "en-PK", "PK", "PK:en"),
    "pak": ("Pakistan", "en-PK", "PK", "PK:en"),
    "india": ("India", "en-IN", "IN", "IN:en"),
    "hindustan": ("India", "en-IN", "IN", "IN:en"),
    "bharat": ("India", "en-IN", "IN", "IN:en"),
    "canada": ("Canada", "en-CA", "CA", "CA:en"),
    "kanada": ("Canada", "en-CA", "CA", "CA:en"),
    "america": ("America", "en-US", "US", "US:en"),
    "amrika": ("America", "en-US", "US", "US:en"),
    "usa": ("America", "en-US", "US", "US:en"),
    "uk": ("UK", "en-GB", "GB", "GB:en"),
    "england": ("UK", "en-GB", "GB", "GB:en"),
    "britain": ("UK", "en-GB", "GB", "GB:en"),
    "dubai": ("UAE", "en-AE", "AE", "AE:en"),
    "uae": ("UAE", "en-AE", "AE", "AE:en"),
    "saudi": ("Saudi Arabia", "en-SA", "SA", "SA:en"),
    "afghanistan": ("Afghanistan", "en-US", "US", "US:en"),
    "duniya": ("Duniya", "en-US", "US", "US:en"),
    "dunya": ("Duniya", "en-US", "US", "US:en"),
    "world": ("Duniya", "en-US", "US", "US:en"),
    "international": ("Duniya", "en-US", "US", "US:en"),
}
TOPICS = {
    "sports": "SPORTS", "sport": "SPORTS", "khel": "SPORTS", "cricket": "SPORTS",
    "business": "BUSINESS", "karobar": "BUSINESS", "karobaar": "BUSINESS", "economy": "BUSINESS",
    "tech": "TECHNOLOGY", "technology": "TECHNOLOGY", "science": "SCIENCE",
    "health": "HEALTH", "sehat": "HEALTH", "entertainment": "ENTERTAINMENT", "showbiz": "ENTERTAINMENT",
    "film": "ENTERTAINMENT",
}
NEWS_WORDS = re.compile(r"\b(khabar|khabrein|khabren|khabarein|news|headlines|samachar|akhbar)\b")

APP_NAMES = {
    "com.whatsapp": "WhatsApp", "com.whatsapp.w4b": "WhatsApp Business",
    "com.google.android.apps.messaging": "Messages", "com.samsung.android.messaging": "Messages",
    "com.android.mms": "Messages", "com.facebook.orca": "Messenger", "com.facebook.katana": "Facebook",
    "com.instagram.android": "Instagram", "org.telegram.messenger": "Telegram",
    "com.google.android.gm": "Gmail", "com.snapchat.android": "Snapchat", "com.imo.android.imoim": "imo",
    "com.viber.voip": "Viber", "com.skype.raider": "Skype", "com.discord": "Discord",
    "com.twitter.android": "X", "com.google.android.dialer": "Phone", "com.android.phone": "Phone",
}
SECRET = re.compile(r"\b(otp|one[- ]time|verification code|verify code|password|passcode|pin|cvv|"
                    r"code is|code:|kod|tasdeeqi)\b|\b\d{4,8}\b.*\b(code|otp)\b", re.I)
BANK_PKG = re.compile(r"bank|wallet|pay|jazzcash|easypaisa|sadapay|nayapay|paypal|cash|finance|upi", re.I)


class AppPart56:
    # ------------------------------------------------------------ news
    def _p56_feed(self, country, topic):
        label, hl, gl, ceid = country
        q = "hl=%s&gl=%s&ceid=%s" % (hl, gl, urllib.parse.quote(ceid))
        if topic:
            url = "https://news.google.com/rss/headlines/section/topic/%s?%s" % (topic, q)
        else:
            url = "https://news.google.com/rss?%s" % q
        import xml.etree.ElementTree as ET
        root = ET.fromstring(self._p32_get(url, timeout=15))
        out = []
        for it in root.iter("item"):
            title = (it.findtext("title") or "").strip()
            src = (it.findtext("source") or "").strip()
            if src and title.endswith(" - " + src):
                title = title[: -len(src) - 3]
            if title:
                out.append({"t": title, "s": src, "d": (it.findtext("pubDate") or "")[:22]})
            if len(out) >= 20:
                break
        return out

    def _p56_parse(self, t):
        country = None
        for w, c in COUNTRIES.items():
            if re.search(r"\b%s\b" % re.escape(w), t):
                country = c
                break
        topic = ""
        for w, tp in TOPICS.items():
            if re.search(r"\b%s\b" % re.escape(w), t):
                topic = tp
                break
        return country, topic

    def _p56_fav(self):
        k = self.settings.get("news_country", "")
        return COUNTRIES.get(k)

    def _p56_news(self, country, topic):
        self._p56_wait = 0
        key = [k for k, v in COUNTRIES.items() if v == country][:1]
        if key:
            self.settings["news_country"] = key[0]
            try:
                self.save_settings()
            except Exception:
                pass
        tname = {"SPORTS": "sports", "BUSINESS": "business", "TECHNOLOGY": "tech", "SCIENCE": "science",
                 "HEALTH": "sehat", "ENTERTAINMENT": "entertainment", "WORLD": "duniya"}.get(topic, "")
        title = "%s ki %skhabrein" % (country[0], (tname + " ") if tname else "")
        try:
            self.heard_lbl.text = "> %s la rahi hoon..." % title
        except Exception:
            pass

        def go():
            items = self._p56_feed(country, topic)
            if not items:
                return self._p32_out("Abhi khabrein nahi mili, thori der baad try karein.")
            self._p56_items, self._p56_pos, self._p56_at, self._p56_title = items, 0, time.time(), title
            self._p56_tell(items[:6], title, start=1)
        self._p32_bg(go)

    def _p56_tell(self, items, title, start=1):
        lines = "\n".join("%d. %s%s" % (start + i, x["t"], (" (%s)" % x["s"]) if x["s"] else "")
                          for i, x in enumerate(items))
        self._p56_pos = start - 1 + len(items)
        prompt = ("Neeche %s ki taaza headlines hain. Inhein Roman Urdu mein A se Z tak aasaan alfaaz mein "
                  "sunao: har khabar ka number aur 1-2 jumle, phir aakhir mein ek line ka khulasa. Sirf jo "
                  "headline mein hai wahi batao, apni taraf se kuch na banao. Bolne ke liye likho (koi "
                  "markdown/asterisk nahi).\n\n%s" % (title, lines))

        def show(text):
            def ui(dt):
                try:
                    self.show_text(title, text + "\n\n----- Headlines -----\n" + lines, copy=True)
                except Exception:
                    pass
                self._p32_out(text[:200] + "...", speak=text[:1500])
            Clock.schedule_once(ui)

        try:
            owner = bool(self.is_owner()) and bool(self.settings.get("claude_pass"))
        except Exception:
            owner = False
        if owner and hasattr(self, "ask_both"):
            got = {"x": False}

            def first(name, text):
                if got["x"]:
                    return
                got["x"] = True
                if not name:
                    text = "Headlines:\n" + lines
                show(text)
            Clock.schedule_once(lambda dt: self.ask_both(prompt, first))
            return
        try:
            text = self.ask_gemini_text(prompt)
        except Exception:
            text = ""
        if not text or text.startswith("Error"):
            text = "%s:\n%s" % (title, lines)
        show(text)

    def _p56_more(self):
        items = getattr(self, "_p56_items", [])
        pos = getattr(self, "_p56_pos", 0)
        if pos >= len(items):
            return self.say("Is waqt ki saari khabrein suna di hain.")
        chunk = items[pos:pos + 5]
        self._p32_bg(lambda: self._p56_tell(chunk, self._p56_title, start=pos + 1))

    def _p56_detail(self, n):
        items = getattr(self, "_p56_items", [])
        if not (1 <= n <= len(items)):
            return self.say("Itne number ki khabar nahi hai.")
        x = items[n - 1]
        prompt = ("Ye khabar ki headline hai: \"%s\" (%s, %s). Roman Urdu mein 5-6 jumlon mein samjhao ke ye "
                  "kis baare mein hai aur iska pas-e-manzar kya hai. Agar pakki maloomat nahi to saaf kaho ke "
                  "headline se itna hi pata chalta hai. Koi markdown nahi." % (x["t"], x["s"], x["d"]))

        def go():
            try:
                text = self.ask_gemini_text(prompt)
            except Exception as e:
                text = "Detail nahi mili: " + str(e)[:60]
            Clock.schedule_once(lambda dt: (self.show_text("Khabar %d" % n, x["t"] + "\n\n" + text, copy=True),
                                            self._p32_out(text[:200], speak=text[:1200])))
        self._p32_bg(go)

    # ------------------------------------------------------------ notifications
    def _p56_notes(self):
        if not ANDROID:
            return self.say("Ye sirf phone par chalta hai.")
        try:
            A = autoclass("org.affi.access.AffiAccess")
            if not A.isOn():
                return self.say("Pehle ShutUp ki Accessibility on karein, phir naye messages sun sakenge.")
            since = int(self.settings.get("notes_read_at", 0) or 0)
            data = json.loads(A.notesSince(since) or "[]")
        except Exception as e:
            return self.say("Messages nahi parh saki: " + str(e)[:60])
        data = [d for d in data if not BANK_PKG.search(d.get("pkg", ""))]
        self.settings["notes_read_at"] = int(time.time() * 1000)
        try:
            self.save_settings()
        except Exception:
            pass
        if not data:
            return self.say("Koi naya message nahi aaya.")
        seen, rows, spoken = set(), [], []
        for d in reversed(data):
            app = APP_NAMES.get(d.get("pkg", ""), (d.get("pkg", "").split(".") or ["App"])[-1].title())
            who, txt = d.get("title", "").strip(), d.get("text", "").strip()
            key = (app, who, txt)
            if key in seen:
                continue
            seen.add(key)
            if SECRET.search(txt) or SECRET.search(who):
                txt = "(code / OTP wala message - parha nahi)"
            at = datetime.datetime.fromtimestamp(d.get("at", 0) / 1000).strftime("%I:%M %p")
            rows.append("%s  %s - %s: %s" % (at, app, who, txt))
            if len(spoken) < 6:
                spoken.append("%s par %s: %s" % (app, who or "kisi", txt[:160]))
        try:
            self.show_text("Naye messages (%d)" % len(rows), "\n\n".join(rows), copy=True)
        except Exception:
            pass
        self.say("%d naye message. " % len(rows) + ". ".join(spoken))

    # ------------------------------------------------------------ briefing + commands
    def _p53_plan(self):
        super()._p53_plan()
        fav = self._p56_fav()
        if not fav:
            return

        def go():
            try:
                items = self._p56_feed(fav, "")[:3]
            except Exception:
                return
            if items:
                self._p32_out("%s ki 3 khabrein" % fav[0],
                              speak="%s ki aaj ki khabrein: %s" % (fav[0], ". ".join(x["t"] for x in items)))
        threading.Thread(target=go, daemon=True).start()

    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            done = self._p56_cmd(t)
        except Exception as e:
            try:
                self.heard_lbl.text = "> news error: " + str(e)[:80]
            except Exception:
                pass
            done = False
        if done:
            return None
        return super().run_command(text, original)

    def _p56_cmd(self, t):
        if not t:
            return False
        # new messages
        if re.search(r"\b(naye|nae|new|aaye|aye)\b.*\b(message|messages|msg|notification|notifications)\b", t) \
                or t in ("notifications sunao", "kis ka message aaya", "kiska message aaya", "messages sunao",
                         "message sunao", "koi message aaya", "koi message aya"):
            self._p56_notes()
            return True
        # favourite country
        m = re.search(r"\bmeri (?:news|khabar) (?:country )?(\w+) (?:rakho|kar do|set karo)\b", t)
        if m and m.group(1) in COUNTRIES:
            self.settings["news_country"] = m.group(1)
            try:
                self.save_settings()
            except Exception:
                pass
            self.say("Theek hai, ab %s ki khabrein sunaungi." % COUNTRIES[m.group(1)][0])
            return True
        recent = time.time() - getattr(self, "_p56_at", 0) < 900
        if recent and t in ("aur sunao", "aur khabrein", "aur news", "aage sunao", "aur batao", "more news"):
            self._p56_more()
            return True
        m = re.search(r"\b(\d{1,2})\b", t)
        if recent and m and re.search(r"\b(detail|tafseel|tafsil|wazahat)\b", t):
            self._p56_detail(int(m.group(1)))
            return True
        # answer to "kahan ki khabar?"
        if time.time() - getattr(self, "_p56_wait", 0) < 60:
            c, tp = self._p56_parse(t)
            if c or tp:
                self._p56_news(c or self._p56_fav() or COUNTRIES["pakistan"], tp)
                return True
        if NEWS_WORDS.search(t) and "subah ki khabar" not in t:
            c, tp = self._p56_parse(t)
            c = c or self._p56_fav()
            if not c:
                self._p56_wait = time.time()
                self.say("Kahan ki khabar sunni hai? Pakistan, India, Canada ya duniya? "
                         "Koi khaas topic bhi bata sakte hain, jaise sports, business ya tech.")
                return True
            self._p56_news(c, tp)
            return True
        return False
