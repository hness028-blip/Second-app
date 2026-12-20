# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part:
#   1. LISTENS WITH THE SCREEN OFF (phone not locked) and while other apps are open:
#      a small "AFFI sun rahi hai" notification keeps a mic service running.
#      Say "AFFI ..." -> the screen wakes, AFFI opens and answers.
#      "background band" / "background on" turns it off / on.
#   2. LANGUAGE: "Roman Urdu" now listens with the Urdu mic (it used the English
#      mic before, so "AFFI" became "coffee"); answers still come in Roman Urdu.
#      New languages: Punjabi, Pashto, Arabic. The mic also gives 5 guesses and
#      AFFI picks the one that has her name in it.
#   3. MEMORY: "yaad rakho <baat>", "kya yaad hai", "bhool jao <baat>",
#      and she keeps more of the conversation.
#   4. MORE TOOLS: weather, namaz times, currency, unit convert, timer, discount,
#      zakat, age, translate, stopwatch.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import datetime
import json
import re
import threading
import time
import urllib.parse
import urllib.request

try:
    import affi_part2 as _p2
    _p2.LANG_REPLY.update({
        "pa-IN": "IMPORTANT: The user speaks Punjabi. Reply in Punjabi written in "
                 "Shahmukhi (Urdu) script, simple and friendly.",
        "ps-AF": "IMPORTANT: The user speaks Pashto. Always reply in Pashto (پښتو).",
        "ar-SA": "IMPORTANT: Always reply in simple Arabic (العربية).",
    })
    _p2.LANG_NAMES.update({"pa-IN": "Punjabi", "ps-AF": "Pashto", "ar-SA": "Arabic"})
except Exception:
    pass
try:
    import affi_part11 as _p11
    _p11.LANG_WORDS.update({"punjabi": "pa-IN", "پنجابی": "pa-IN", "pashto": "ps-AF",
                            "pushto": "ps-AF", "پشتو": "ps-AF", "arabic": "ar-SA",
                            "عربی": "ar-SA", "roman urdu": "en-IN"})
except Exception:
    pass

NEW_TOOLS = [
    ("Mausam (weather)", "mausam"), ("Namaz times", "namaz times"),
    ("Currency rate", "currency"), ("Unit convert", "convert"),
    ("Timer", "timer"), ("Stopwatch", "stopwatch"),
    ("Discount calc", "discount"), ("Zakat calc", "zakat"),
    ("Umar (age)", "age"), ("Translate", "translate"),
    ("Yaad (memory)", "kya yaad hai"), ("Background mic", "background on"),
]
try:
    import affi_part12 as _p12
    for _t in NEW_TOOLS:
        if _t not in _p12.TOOL_LIST:
            _p12.TOOL_LIST.append(_t)
except Exception:
    pass

UNITS = {  # name -> (kind, factor to base)
    "km": ("len", 1000.0), "kilometer": ("len", 1000.0), "m": ("len", 1.0), "meter": ("len", 1.0),
    "cm": ("len", 0.01), "mile": ("len", 1609.344), "miles": ("len", 1609.344),
    "ft": ("len", 0.3048), "feet": ("len", 0.3048), "foot": ("len", 0.3048),
    "inch": ("len", 0.0254), "inches": ("len", 0.0254), "yard": ("len", 0.9144),
    "kg": ("w", 1.0), "kilo": ("w", 1.0), "g": ("w", 0.001), "gram": ("w", 0.001),
    "lb": ("w", 0.453592), "pound": ("w", 0.453592), "pounds": ("w", 0.453592),
    "tola": ("w", 0.011664), "maund": ("w", 37.3242), "mann": ("w", 37.3242),
    "l": ("v", 1.0), "liter": ("v", 1.0), "litre": ("v", 1.0), "ml": ("v", 0.001),
    "gallon": ("v", 3.78541), "marla": ("a", 25.2929), "kanal": ("a", 505.857),
    "acre": ("a", 4046.86), "sqft": ("a", 0.092903), "sqm": ("a", 1.0),
}


def _num(t, default=None):
    m = re.findall(r"\d+(?:[.,]\d+)?", t or "")
    return [float(x.replace(",", "")) for x in m] if m else ([] if default is None else [default])


class AppPart23:

    # ================= 1. listening with the screen off =================
    def _ear(self):
        if not ANDROID:
            return None
        try:
            return autoclass("org.affi.access.AffiEar")
        except Exception:
            return None

    def mic_lang(self):
        lang = self.settings.get("lang", "en-IN")
        if lang == "en-IN":               # "Roman Urdu": hear with the Urdu mic
            return "ur-PK"
        return lang

    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._p23_start_ear(), 4)

    def _p23_start_ear(self):
        if not self.settings.get("ear", True):
            return
        E = self._ear()
        if E is None:
            return
        try:
            E.setLang(self.mic_lang())
            E.start(PythonActivity.mActivity)
            E.setListening(False)
        except Exception as e:
            write_crash("ear start: %s" % e)

    def on_pause(self):
        try:
            super().on_pause()
        except Exception:
            pass
        E = self._ear()
        if E is not None and self.settings.get("ear", True) and \
                getattr(self, "listening_on", True):
            try:
                self.stop_listening()          # the app's own mic stops ...
            except Exception:
                pass
            try:
                E.setLang(self.mic_lang())
                E.setAwakeUntil(int(getattr(self, "_awake_until", 0) * 1000))
                if not E.isRunning():
                    E.start(PythonActivity.mActivity)
                E.setListening(True)            # ... and the ear takes over
            except Exception as e:
                write_crash("ear pause: %s" % e)
        return True

    def on_resume(self):
        E = self._ear()
        said = ""
        if E is not None:
            try:
                E.setListening(False)
                said = str(E.takePending() or "")
            except Exception:
                said = ""
        if said:
            self._p23_said_while_away = said
        try:
            super().on_resume()
        except Exception:
            pass
        if said:
            Clock.schedule_once(lambda dt: self._p23_handle_away(said), 0.8)

    def _p23_handle_away(self, said):
        rest = said
        try:
            r = self._ear().wakeRest(said)
            if r is not None:
                rest = str(r)
        except Exception:
            pass
        try:
            self._wake_up()
        except Exception:
            pass
        rest = rest.strip()
        if not rest:
            self.heard_lbl.text = "> Ji, boliye..."
            self.say("Ji?")
            return
        self.heard_lbl.text = "> " + rest
        self.on_heard(rest)

    # ================= 2. pick the mic guess that has "AFFI" =================
    def on_heard(self, text):
        alts = getattr(self, "_p23_alts", None) or []
        self._p23_alts = []
        try:
            import affi_part17 as p17
            asleep = not self._is_awake()
            if asleep and alts and not p17.strip_wake(text or "")[0]:
                for a in alts[1:]:
                    if p17.strip_wake(a)[0]:
                        text = a
                        break
        except Exception:
            pass
        return super().on_heard(text)

    # ================= commands =================
    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            if self._p23_cmd(t, raw):
                return None
        except Exception as e:
            self._t23("Tool error: " + str(e)[:80])
            return None
        return super().run_command(text, original)

    def _t23(self, text, speak=None):
        def ui(dt):
            try:
                self.heard_lbl.text = "> " + text
            except Exception:
                pass
            try:
                self.say(speak or text)
            except Exception:
                pass
        Clock.schedule_once(ui)

    def _ask(self, title, hint, fn):
        try:
            self._ask_text(title, hint, fn)
        except Exception:
            self._t23(title + " - bol kar batayen")

    def _get(self, url, timeout=12):
        try:
            import certifi
            import ssl
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = None
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 AFFI"})
        with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
            return r.read().decode("utf-8", "ignore")

    def _bg(self, fn):
        def run():
            try:
                fn()
            except Exception as e:
                self._t23("Internet ya service ka masla: " + str(e)[:60])
        threading.Thread(target=run, daemon=True).start()

    def _p23_cmd(self, t, raw):
        # ---------- background mic ----------
        if t in ("background band", "background off", "screen off mic band", "ear off"):
            self.settings["ear"] = False
            self.save_settings()
            E = self._ear()
            if E is not None:
                try:
                    E.stop(PythonActivity.mActivity)
                except Exception:
                    pass
            self._t23("Theek hai, screen band hone par ab nahi sunungi.")
            return True
        if t in ("background on", "background chalu", "screen off mic on", "ear on",
                 "background mic"):
            self.settings["ear"] = True
            self.save_settings()
            self._p23_start_ear()
            self._t23("Ab screen band ho (lock na ho) tab bhi 'AFFI' bolein, main sun lungi. "
                      "Battery saver mein AFFI ko 'Unrestricted' kar dein.")
            return True

        # ---------- memory ----------
        m = re.match(r"^(?:yaad rakho|yaad rakhna|yaad kar lo|remember( that)?|note kar lo)\s*[:,-]?\s*(.+)$", t)
        if not m:
            m = re.match(r"^(.+?)\s+(?:yaad rakhna|yaad rakho|yaad kar lo)$", t)
            fact = m.group(1) if m else None
        else:
            fact = m.group(2)
        if fact:
            fact = fact.strip()
            mem = getattr(self, "memories", [])
            if fact not in mem:
                mem.append(fact)
            self.memories = mem[-80:]
            try:
                self.save_json("affi_memory.json", self.memories)
            except Exception:
                pass
            self._t23("Yaad kar liya: " + fact, "Theek hai, yaad kar liya.")
            return True
        if t in ("kya yaad hai", "tumhe kya yaad hai", "what do you remember", "memory",
                 "yaad dikhao", "meri baatein"):
            mem = getattr(self, "memories", [])
            if not mem:
                self._t23("Abhi kuch yaad nahi. Kahein: 'yaad rakho mera favourite rang neela hai'.")
            else:
                self._t23("Mujhe yaad hai:\n- " + "\n- ".join(mem[-15:]),
                          "Mujhe %d baatein yaad hain." % len(mem))
            return True
        m = re.match(r"^(?:bhool jao|bhul jao|forget)\s+(.+)$", t)
        if m:
            w = m.group(1).strip()
            mem = getattr(self, "memories", [])
            keep = [x for x in mem if w not in x.lower()]
            self.memories = keep
            self.save_json("affi_memory.json", keep)
            self._t23("%d baat bhool gayi." % (len(mem) - len(keep)))
            return True

        # ---------- weather ----------
        m = re.match(r"^(?:mausam|weather|mosam)(?: (?:in|of|ka|kaisa hai))?\s*(.*)$", t)
        if m and len(t.split()) <= 5:
            city = m.group(1).replace("kaisa hai", "").replace("ka", "").strip() or \
                self.settings.get("city", "")

            def go():
                txt = self._get("https://wttr.in/%s?format=%%l:+%%C+%%t,+feels+%%f,+hawa+%%w,+nami+%%h"
                                % urllib.parse.quote(city or ""))
                self._t23("Mausam: " + txt.strip())
            self._bg(go)
            return True

        # ---------- namaz ----------
        m = re.match(r"^(?:namaz|namaz times|prayer times|namaz ka waqt|azan)\s*(.*)$", t)
        if m:
            city = m.group(1).strip() or self.settings.get("city", "Lahore")

            def go():
                url = ("https://api.aladhan.com/v1/timingsByAddress?method=1&school=1&address="
                       + urllib.parse.quote(city + ", Pakistan" if "," not in city else city))
                d = json.loads(self._get(url))["data"]["timings"]
                s = "Namaz (%s): Fajr %s, Zuhr %s, Asr %s, Maghrib %s, Isha %s" % (
                    city.title(), d["Fajr"], d["Dhuhr"], d["Asr"], d["Maghrib"], d["Isha"])
                self._t23(s)
            self._bg(go)
            return True
        m = re.match(r"^(?:mera shehar|my city|city)\s+(.+)$", t)
        if m:
            self.settings["city"] = m.group(1).strip()
            self.save_settings()
            self._t23("Shehar save: " + self.settings["city"])
            return True

        # ---------- currency ----------
        if t.startswith(("currency", "dollar rate", "rate ", "dollar ka rate", "riyal rate",
                         "pound rate", "euro rate", "dirham rate")) or t in ("dollar", "rate"):
            codes = {"dollar": "USD", "usd": "USD", "riyal": "SAR", "sar": "SAR",
                     "pound": "GBP", "gbp": "GBP", "euro": "EUR", "eur": "EUR",
                     "dirham": "AED", "aed": "AED", "dinar": "KWD", "yuan": "CNY",
                     "rupee": "INR", "inr": "INR"}
            want = next((v for k, v in codes.items() if k in t.split()), "USD")
            amt = (_num(t) or [1.0])[0]

            def go():
                d = json.loads(self._get("https://open.er-api.com/v6/latest/" + want))
                pkr = d["rates"]["PKR"]
                self._t23("%g %s = %s PKR  (1 %s = %.2f PKR)" % (
                    amt, want, "{:,.0f}".format(amt * pkr), want, pkr))
            self._bg(go)
            return True

        # ---------- unit convert ----------
        if t == "convert":
            self._ask("Kya convert karna hai?", "jaise: 5 km to mile / 2 kanal to marla",
                      lambda s: self.run_command("convert " + s.lower(), s))
            return True
        m = re.match(r"^(?:convert\s+)?(\d+(?:\.\d+)?)\s*([a-z]+)\s+(?:to|mein|me|ko|in)\s+([a-z]+)", t)
        if m and m.group(2) in UNITS and m.group(3) in UNITS:
            v, a, b = float(m.group(1)), UNITS[m.group(2)], UNITS[m.group(3)]
            if a[0] != b[0]:
                self._t23("Ye do alag cheezein hain, convert nahi ho saktin.")
            else:
                r = v * a[1] / b[1]
                self._t23("%g %s = %s %s" % (v, m.group(2), ("%.4f" % r).rstrip("0").rstrip("."),
                                              m.group(3)))
            return True
        m = re.match(r"^(\d+(?:\.\d+)?)\s*(?:c|celsius)\s+(?:to|mein)\s+(?:f|fahrenheit)", t)
        if m:
            c = float(m.group(1))
            self._t23("%g C = %.1f F" % (c, c * 9 / 5 + 32))
            return True

        # ---------- timer / stopwatch ----------
        if t in ("timer", "timer lagao"):
            self._ask("Kitne minute ka timer?", "jaise: 5", lambda s: self.run_command(
                "timer %s minute" % s, None))
            return True
        m = re.match(r"^(?:timer|timer lagao)\s+(\d+)\s*(second|sec|seconds|minute|min|minutes|ghante|hour|hours)?", t)
        if m:
            n = int(m.group(1))
            unit = m.group(2) or "minute"
            secs = n if unit.startswith("sec") else (n * 3600 if unit.startswith(("hour", "ghant"))
                                                     else n * 60)
            try:
                it = Intent("android.intent.action.SET_TIMER")
                it.putExtra("android.intent.extra.alarm.LENGTH", int(secs))
                it.putExtra("android.intent.extra.alarm.MESSAGE", "AFFI timer")
                it.putExtra("android.intent.extra.alarm.SKIP_UI", True)
                PythonActivity.mActivity.startActivity(it)
                self._t23("Timer laga diya: %d %s" % (n, unit))
            except Exception:
                Clock.schedule_once(lambda dt: self.say("Timer khatam!"), secs)
                self._t23("Timer chal raha hai: %d %s (AFFI khud bolegi)" % (n, unit))
            return True
        if t in ("stopwatch", "stopwatch start", "stopwatch shuru"):
            self._p23_sw = time.time()
            self._t23("Stopwatch shuru. 'stopwatch stop' bolein.")
            return True
        if t in ("stopwatch stop", "stopwatch band", "kitna time hua"):
            st = getattr(self, "_p23_sw", 0)
            if not st:
                self._t23("Stopwatch shuru nahi hua.")
            else:
                d = int(time.time() - st)
                self._t23("Time: %d minute %d second" % (d // 60, d % 60))
                self._p23_sw = 0
            return True

        # ---------- discount / zakat / age ----------
        if t in ("discount", "discount calc"):
            self._ask("Discount", "jaise: 1500 par 20%", lambda s: self.run_command(
                "discount " + s, None))
            return True
        if t.startswith("discount") or ("%" in t and ("off" in t or "discount" in t)):
            n = _num(t)
            if len(n) >= 2:
                price, pc = (n[0], n[1]) if n[0] > n[1] else (n[1], n[0])
                self._t23("%g par %g%% discount = %s bachat, naya price %s" % (
                    price, pc, "{:,.0f}".format(price * pc / 100), "{:,.0f}".format(price * (1 - pc / 100))))
                return True
        if t in ("zakat", "zakat calc", "zakat calculator"):
            self._ask("Kul raqam (cash + sona + chandi ki qeemat)", "jaise: 500000",
                      lambda s: self.run_command("zakat " + s, None))
            return True
        m = re.match(r"^zakat\s+(.+)$", t)
        if m and _num(m.group(1)):
            amt = sum(_num(m.group(1)))
            self._t23("Zakat (2.5%%) on %s = %s" % ("{:,.0f}".format(amt), "{:,.0f}".format(amt * 0.025)))
            return True
        if t in ("age", "umar", "age calculator"):
            self._ask("Paidaish ki tareekh", "jaise: 15-08-1995",
                      lambda s: self.run_command("age " + s, None))
            return True
        m = re.match(r"^(?:age|umar)\s+(\d{1,2})[-/. ](\d{1,2})[-/. ](\d{4})$", t)
        if m:
            d, mo, y = int(m.group(1)), int(m.group(2)), int(m.group(3))
            born = datetime.date(y, mo, d)
            today = datetime.date.today()
            years = today.year - y - ((today.month, today.day) < (mo, d))
            days = (today - born).days
            self._t23("Umar: %d saal (%s din)" % (years, "{:,}".format(days)))
            return True

        # ---------- translate (uses AFFI's AI) ----------
        if t in ("translate", "tarjuma"):
            self._ask("Kya tarjuma karna hai?", "jaise: how are you -> urdu",
                      lambda s: self.ask_ai("Is ka tarjuma karo, sirf tarjuma do: " + s))
            return True
        return False
