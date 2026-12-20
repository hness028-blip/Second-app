# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: REAL-TIME LIVE UPGRADE + MORE TOOLS
#   1. Gemini Live is tuned for a phone-call feel: faster turn-taking (the pause
#      wait from Settings is used), you can cut in while AFFI talks, long calls
#      keep going, and a dropped connection reconnects by itself. If Gemini
#      refuses the fine tuning, AFFI quietly retries the plain way.
#   2. Live can run ANY AFFI tool by voice (weather, namaz, currency, battery,
#      EMI ...): the tool answer goes back to Gemini, which says it naturally.
#   3. New tools (offline unless marked): battery, time / date / hijri date,
#      random number, chunao (pick one), EMI, BMI, bill split, percent,
#      din baqi (days left), tasbih counter, kharcha (expense book),
#      wiki (internet), khabrein (news, internet), lafzon mein (number to words),
#      ulta (reverse text), lafz ginti (word count).
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import random
import re
import threading
import time
import urllib.parse
import urllib.request
import datetime

# ---------------------------------------------------------------- Live tool bridge
try:
    import affi_part31 as _p31
    _p31.TOOLS[0]["functionDeclarations"].append({
        "name": "affi_tool",
        "description": (
            "Run one of AFFI's own tools and get its answer as text. command is a short "
            "Roman Urdu/English phrase, for example: 'mausam Lahore', 'namaz times', "
            "'currency 100 usd', 'convert 5 km to mile', 'timer 10 minute', 'zakat 500000', "
            "'battery', 'waqt', 'hijri date', 'emi 500000 12 36', 'bmi 70 175', "
            "'bill 3500 4', '15 percent of 2000', 'din baqi 14-08-2027', 'tasbih +1', "
            "'kharcha 500 chai', 'kharcha total', 'wiki Imran Khan', 'khabrein', "
            "'random number 1 100', 'chunao pizza, biryani, burger', 'toss', 'dice', "
            "'password banao', 'lafzon mein 12345', 'kya yaad hai', 'yaad rakho ...'. "
            "Use it whenever one of these fits instead of guessing."),
        "parameters": {"type": "OBJECT", "properties": {
            "command": {"type": "STRING"}}, "required": ["command"]}})
except Exception:
    pass

# ---------------------------------------------------------------- tool list buttons
NEW_TOOLS32 = [
    ("Battery", "battery"), ("Waqt / Tarikh", "waqt"), ("Hijri date", "hijri date"),
    ("EMI calc", "emi"), ("BMI", "bmi"), ("Bill split", "bill"),
    ("Percent", "percent"), ("Din baqi", "din baqi"), ("Tasbih", "tasbih"),
    ("Kharcha book", "kharcha total"), ("Wikipedia", "wiki"), ("Khabrein", "khabrein"),
    ("Random number", "random number 1 100"), ("Chunao", "chunao"),
    ("Lafzon mein", "lafzon mein"), ("Ulta text", "ulta"),
]
try:
    import affi_part12 as _p12
    for _t in NEW_TOOLS32:
        if _t not in _p12.TOOL_LIST:
            _p12.TOOL_LIST.append(_t)
except Exception:
    pass

HIJRI_MONTHS = ["Muharram", "Safar", "Rabi ul Awwal", "Rabi ul Sani", "Jamadi ul Awwal",
                "Jamadi ul Sani", "Rajab", "Shaban", "Ramzan", "Shawwal", "Zil Qada",
                "Zil Hijja"]
DAYS = ["Peer", "Mangal", "Budh", "Jumerat", "Jumma", "Hafta", "Itwar"]
MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

ONES = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
        "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen",
        "eighteen", "nineteen"]
TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


def hijri(y, m, d):
    """Gregorian -> Hijri (approximate, can be 1 day off)."""
    jd = ((1461 * (y + 4800 + (m - 14) // 12)) // 4
          + (367 * (m - 2 - 12 * ((m - 14) // 12))) // 12
          - (3 * ((y + 4900 + (m - 14) // 12) // 100)) // 4 + d - 32075)
    l = jd - 1948440 + 10632
    n = (l - 1) // 10631
    l = l - 10631 * n + 354
    j = ((10985 - l) // 5316) * ((50 * l) // 17719) + (l // 5670) * ((43 * l) // 15238)
    l = l - ((30 - j) // 15) * ((17719 * j) // 50) - (j // 16) * ((15238 * j) // 43) + 29
    mm = (24 * l) // 709
    dd = l - (709 * mm) // 24
    yy = 30 * n + j - 30
    return yy, mm, dd


def words(n):
    n = int(n)
    if n < 0:
        return "minus " + words(-n)
    if n < 20:
        return ONES[n]
    if n < 100:
        return TENS[n // 10] + ("-" + ONES[n % 10] if n % 10 else "")
    if n < 1000:
        return ONES[n // 100] + " hundred" + (" " + words(n % 100) if n % 100 else "")
    for size, name in ((10 ** 9, "billion"), (10 ** 6, "million"), (1000, "thousand")):
        if n >= size:
            return words(n // size) + " " + name + (" " + words(n % size) if n % size else "")
    return str(n)


def fmt_money(x):
    return "{:,.0f}".format(x)


class AppPart32:

    # ================= Live: tuning, reconnect, tool bridge =================
    def _p31_open(self):
        L = self._live()
        if L is not None:
            try:
                sens = int(self.settings.get("mic_sens", 1))
                silence = int(self.settings.get("pause_ms", 1200))
                silence = max(300, min(1500, int(silence * 0.6)))      # Live reacts faster
                L.configure(silence, sens, bool(self.settings.get("live_adv", True)))
            except Exception:
                pass
        return super()._p31_open()

    def _p31_system(self):
        s = super()._p31_system()
        s += (" You are in a REAL-TIME phone call. Start answering the instant he finishes; "
              "no filler like 'let me check' or 'one moment'. Keep every reply to 1-2 short "
              "spoken sentences unless he asks for more. Always answer in the language he is "
              "speaking right now, switching when he switches (Urdu, Hindi, Punjabi, Pashto, "
              "Persian, Arabic, English ...). If he cuts in, stop and listen. To do something "
              "on the phone use phone_action; for weather, prayer times, currency, "
              "calculators, notes, kharcha, news, wikipedia and other AFFI tools use "
              "affi_tool, then say the result in your own natural words.")
        return s

    def _p31_begin(self):
        self._p32_up_at = time.time()
        return super()._p31_begin()

    def _p31_fail(self, err):
        up = time.time() - getattr(self, "_p32_up_at", time.time())
        if up > 60:                                # it ran fine for a while: just reconnect
            self._p31_errs = 0
        elif self.settings.get("live_adv", True) and up < 15 and any(
                k in str(err).lower() for k in ("1007", "1008", "invalid", "unknown name",
                                                  "cannot find field", "not supported")):
            self.settings["live_adv"] = False      # Gemini refused the fine tuning: plain way
            self.save_settings()
        return super()._p31_fail(err)

    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        if c.get("name") != "affi_tool":
            return super()._p31_tool(raw)
        cmd = str((c.get("args") or {}).get("command", "")).strip()
        self._p32_cap = []
        self._p32_cap_at = time.time()
        t0 = time.time()
        try:
            self.run_command(" ".join(cmd.lower().strip(" .!?").split()), cmd)
        except Exception as e:
            self._p32_cap.append("tool error: %s" % str(e)[:80])

        def check(dt):
            cap = getattr(self, "_p32_cap", None)
            quiet = time.time() - getattr(self, "_p32_cap_at", t0)
            if cap and quiet > 1.2 or time.time() - t0 > 12:
                text = " ".join(cap) if cap else "done"
                self._p32_cap = None
                try:
                    self._live().sendToolResult(str(c.get("id", "")), "affi_tool", text[:900])
                except Exception:
                    pass
                return False
            return True
        Clock.schedule_interval(check, 0.4)

    def say(self, text):
        cap = getattr(self, "_p32_cap", None)
        if cap is not None:                        # a tool is answering for Live: no phone voice
            cap.append(str(text or ""))
            self._p32_cap_at = time.time()
            try:
                self.heard_lbl.text = "> " + str(text or "")[:200]
            except Exception:
                pass
            return None
        return super().say(text)

    # ================= tools =================
    def _p32_out(self, text, speak=None):
        def ui(dt):
            try:
                self.heard_lbl.text = "> " + text[:300]
            except Exception:
                pass
            try:
                self.say(speak or text)
            except Exception:
                pass
        Clock.schedule_once(ui)

    def _p32_ask(self, title, hint, fn):
        try:
            self._ask_text(title, hint, fn)
        except Exception:
            self._p32_out(title + " - bol kar batayen")

    def _p32_get(self, url, timeout=12):
        try:
            import certifi
            import ssl
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = None
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 AFFI"})
        with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
            return r.read().decode("utf-8", "ignore")

    def _p32_bg(self, fn):
        def run():
            try:
                fn()
            except Exception as e:
                self._p32_out("Internet ya service ka masla: " + str(e)[:60])
        threading.Thread(target=run, daemon=True).start()

    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            if self._p32_cmd(t, raw):
                return None
        except Exception as e:
            self._p32_out("Tool error: " + str(e)[:80])
            return None
        return super().run_command(text, original)

    def _p32_cmd(self, t, raw):
        # ---------- battery ----------
        if t in ("battery", "battery kitni hai", "battery status", "charge kitna hai",
                 "battery kitna hai", "phone ka charge"):
            if not ANDROID:
                self._p32_out("Battery sirf phone par dikhti hai.")
                return True
            Intent = autoclass("android.content.Intent")
            IntentFilter = autoclass("android.content.IntentFilter")
            i = PythonActivity.mActivity.registerReceiver(
                None, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            lv = i.getIntExtra("level", -1)
            sc = i.getIntExtra("scale", 100)
            stt = i.getIntExtra("status", -1)
            temp = i.getIntExtra("temperature", 0) / 10.0
            pct = int(lv * 100 / max(1, sc))
            extra = " Charge ho rahi hai." if stt == 2 else (" Poori bhar gayi." if stt == 5 else "")
            self._p32_out("Battery %d%%.%s Garmi %.0f degree." % (pct, extra, temp))
            return True

        # ---------- time / date / hijri ----------
        if t in ("time", "waqt", "waqt kya hai", "kitne baje hain", "kitne baje hai",
                 "abhi time kya hai", "time kya hai", "date", "aaj ki date", "tarikh",
                 "aaj kya tarikh hai", "aaj konsa din hai", "din", "aaj ki tarikh"):
            n = datetime.datetime.now()
            hy, hm, hd = hijri(n.year, n.month, n.day)
            self._p32_out("%s, %d %s %d. Waqt %s. Hijri andazan %d %s %d." % (
                DAYS[n.weekday()], n.day, MONTHS[n.month - 1], n.year,
                n.strftime("%I:%M %p").lstrip("0"), hd, HIJRI_MONTHS[(hm - 1) % 12], hy))
            return True
        if t in ("hijri date", "islami tarikh", "hijri tarikh", "islamic date", "hijri"):
            n = datetime.datetime.now()
            hy, hm, hd = hijri(n.year, n.month, n.day)
            self._p32_out("Aaj Hijri andazan %d %s %d hai (chaand ke hisab se ek din aage "
                          "peeche ho sakta hai)." % (hd, HIJRI_MONTHS[(hm - 1) % 12], hy))
            return True

        # ---------- random ----------
        m = re.match(r"^(?:random(?: number)?|koi number)\s+(\d+)\s*(?:se|to|-|tak)?\s*(\d+)$", t)
        if m:
            a, b = sorted((int(m.group(1)), int(m.group(2))))
            self._p32_out("Number: %d" % random.randint(a, b))
            return True
        m = re.match(r"^(?:chunao|pick|select|choose)\s+(.+)$", t)
        if m:
            opts = [x.strip() for x in re.split(r",| ya | or |/", m.group(1)) if x.strip()]
            if len(opts) >= 2:
                self._p32_out("Meri pasand: " + random.choice(opts))
                return True
        if t in ("chunao", "pick", "select", "choose"):
            self._p32_ask("Chunao", "pizza, biryani, burger",
                          lambda s: self.run_command("chunao " + s))
            return True

        # ---------- EMI ----------
        m = re.match(r"^emi\s+(\d+(?:\.\d+)?)\s+(\d+(?:\.\d+)?)\s+(\d+)$", t)
        if m:
            p, rate, n = float(m.group(1)), float(m.group(2)), int(m.group(3))
            r = rate / 1200.0
            emi = p / n if r == 0 else p * r * (1 + r) ** n / ((1 + r) ** n - 1)
            total = emi * n
            self._p32_out("Mahana kisht %s. Kul wapsi %s, sood %s." % (
                fmt_money(emi), fmt_money(total), fmt_money(total - p)))
            return True
        if t in ("emi", "emi calc", "kisht", "loan"):
            self._p32_ask("EMI", "rakam  sood%  mahine   (jaise 500000 12 36)",
                          lambda s: self.run_command("emi " + " ".join(s.split())))
            return True

        # ---------- BMI ----------
        m = re.match(r"^bmi\s+(\d+(?:\.\d+)?)\s+(\d+(?:\.\d+)?)$", t)
        if m:
            kg, h = float(m.group(1)), float(m.group(2))
            h = h / 100.0 if h > 3 else h
            b = kg / (h * h)
            tag = ("kam wazan" if b < 18.5 else "theek" if b < 25 else
                   "wazan zyada" if b < 30 else "motapa")
            self._p32_out("BMI %.1f - %s. (Sirf andaza hai, doctor se poochhein.)" % (b, tag))
            return True
        if t in ("bmi", "bmi calc"):
            self._p32_ask("BMI", "wazan kg  qad cm   (jaise 70 175)",
                          lambda s: self.run_command("bmi " + " ".join(s.split())))
            return True

        # ---------- bill split ----------
        m = re.match(r"^(?:bill|split)(?: split)?\s+(\d+(?:\.\d+)?)\s+(\d+)(?:\s+(\d+(?:\.\d+)?))?$", t)
        if m:
            amt, ppl = float(m.group(1)), max(1, int(m.group(2)))
            tip = float(m.group(3) or 0)
            tot = amt * (1 + tip / 100.0)
            self._p32_out("Kul %s, har ek ke %s." % (fmt_money(tot), fmt_money(tot / ppl)))
            return True
        if t in ("bill", "split", "bill split"):
            self._p32_ask("Bill split", "rakam  log  tip%   (jaise 3500 4 10)",
                          lambda s: self.run_command("bill " + " ".join(s.split())))
            return True

        # ---------- percent ----------
        m = re.match(r"^(\d+(?:\.\d+)?)\s*(?:%|percent|fisad|feesad)\s*(?:of|ka|ke|ki)\s*(\d+(?:\.\d+)?)$", t)
        if m:
            p, v = float(m.group(1)), float(m.group(2))
            self._p32_out("%s%% of %s = %s" % (m.group(1), m.group(2), ("%.2f" % (p * v / 100)).rstrip("0").rstrip(".")))
            return True
        if t in ("percent", "fisad", "percentage"):
            self._p32_ask("Percent", "15 percent of 2000",
                          lambda s: self.run_command(" ".join(s.lower().split())))
            return True

        # ---------- days left ----------
        m = re.match(r"^(?:din baqi|days until|days left|countdown)\s+(\d{1,2})[-/. ](\d{1,2})[-/. ](\d{4})$", t)
        if m:
            try:
                d = datetime.date(int(m.group(3)), int(m.group(2)), int(m.group(1)))
            except ValueError:
                self._p32_out("Tarikh galat hai. Aise: din baqi 14-08-2027")
                return True
            left = (d - datetime.date.today()).days
            self._p32_out("%d din baqi hain." % left if left >= 0 else "Wo tarikh %d din pehle guzar gayi." % -left)
            return True
        if t in ("din baqi", "days left", "countdown"):
            self._p32_ask("Din baqi", "din-mahina-saal  (14-08-2027)",
                          lambda s: self.run_command("din baqi " + s.strip()))
            return True

        # ---------- tasbih ----------
        if t.startswith("tasbih"):
            rest = t[6:].strip()
            n = int(self.settings.get("tasbih", 0))
            if rest in ("reset", "zero", "naya", "saaf"):
                n = 0
                msg = "Tasbih zero kar di."
            elif rest in ("", "dikhao", "kitni hui"):
                msg = "Tasbih: %d" % n
            else:
                m = re.match(r"^\+?\s*(\d+)?", rest)
                step = int(m.group(1)) if m and m.group(1) else 1
                n += step
                msg = "%d" % n
            self.settings["tasbih"] = n
            self.save_settings()
            self._p32_out(msg)
            return True

        # ---------- kharcha (expense book) ----------
        if t.startswith(("kharcha", "kharch", "expense")):
            rows = self.load_json("affi_kharcha.json", [])
            rest = re.sub(r"^(kharcha|kharch|expense)\s*", "", t)
            m = re.match(r"^(\d+(?:\.\d+)?)\s*(.*)$", rest)
            if m:
                rows.append({"d": datetime.date.today().isoformat(), "amt": float(m.group(1)),
                             "note": m.group(2).strip() or "-"})
                self.save_json("affi_kharcha.json", rows)
                today = sum(r["amt"] for r in rows if r["d"] == datetime.date.today().isoformat())
                self._p32_out("Likh liya: %s (%s). Aaj ka kul %s." % (
                    m.group(1), m.group(2).strip() or "-", fmt_money(today)))
            elif rest in ("mitao", "saaf", "clear", "delete"):
                self.save_json("affi_kharcha.json", [])
                self._p32_out("Kharcha book saaf kar di.")
            elif rest in ("list", "dikhao", "history"):
                last = rows[-15:]
                body = "\n".join("%s  %s  %s" % (r["d"], fmt_money(r["amt"]), r["note"])
                                 for r in reversed(last)) or "Abhi kuch nahi likha."
                try:
                    self.show_text("Kharcha", body)
                except Exception:
                    pass
                self._p32_out("%d entries hain, screen par dikha di." % len(rows))
            else:                                    # total
                td = datetime.date.today()
                day = sum(r["amt"] for r in rows if r["d"] == td.isoformat())
                mon = sum(r["amt"] for r in rows if r["d"][:7] == td.isoformat()[:7])
                self._p32_out("Aaj %s, is mahine %s. Likhne ke liye: kharcha 500 chai." % (
                    fmt_money(day), fmt_money(mon)))
            return True

        # ---------- number to words / text ----------
        m = re.match(r"^(?:lafzon mein|lafzon me|number to words)\s+(\d{1,12})$", t)
        if m:
            self._p32_out(words(int(m.group(1))))
            return True
        if t in ("lafzon mein", "lafzon me", "number to words"):
            self._p32_ask("Lafzon mein", "12345", lambda s: self.run_command("lafzon mein " + s.strip()))
            return True
        m = re.match(r"^(?:ulta|reverse)\s+(.+)$", raw, re.I)
        if m:
            self._p32_out(m.group(1)[::-1])
            return True
        if t in ("ulta", "reverse"):
            self._p32_ask("Ulta text", "kuch likhein", lambda s: self.run_command("ulta " + s))
            return True
        m = re.match(r"^(?:lafz ginti|word count|kitne lafz)\s+(.+)$", raw, re.I)
        if m:
            self._p32_out("%d lafz, %d harf." % (len(m.group(1).split()), len(m.group(1))))
            return True

        # ---------- wikipedia (internet) ----------
        m = re.match(r"^(?:wiki|wikipedia)\s+(.+)$", t)
        if m:
            q = m.group(1).strip()

            def go():
                for host in ("en", "ur"):
                    try:
                        data = json.loads(self._p32_get(
                            "https://%s.wikipedia.org/api/rest_v1/page/summary/%s" % (
                                host, urllib.parse.quote(q.replace(" ", "_")))))
                        ex = (data.get("extract") or "").strip()
                        if ex:
                            sents = re.split(r"(?<=[.!?۔])\s+", ex)
                            self._p32_out(" ".join(sents[:2])[:420])
                            return
                    except Exception:
                        continue
                self._p32_out("Wikipedia par '%s' nahi mila." % q)
            self._p32_bg(go)
            return True
        if t in ("wiki", "wikipedia"):
            self._p32_ask("Wikipedia", "kis ke baare mein?", lambda s: self.run_command("wiki " + s))
            return True

        # ---------- news (internet) ----------
        if t in ("khabrein", "khabar", "news", "headlines", "aaj ki khabrein", "taaza khabrein"):
            def go():
                import xml.etree.ElementTree as ET
                root = ET.fromstring(self._p32_get("https://feeds.bbci.co.uk/urdu/rss.xml"))
                heads = [(i.findtext("title") or "").strip() for i in root.iter("item")][:6]
                heads = [h for h in heads if h]
                if not heads:
                    self._p32_out("Abhi khabrein nahi mili.")
                    return
                try:
                    Clock.schedule_once(lambda dt: self.show_text(
                        "Khabrein", "\n\n".join("%d. %s" % (i + 1, h) for i, h in enumerate(heads))))
                except Exception:
                    pass
                self._p32_out("Khabrein: " + ". ".join(heads[:3]))
            self._p32_bg(go)
            return True
        return False
