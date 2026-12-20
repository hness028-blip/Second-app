# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: SCREEN TEXT + PHONE SETTINGS + APPS + MAPS (works like a human with the phone)
#   SCREEN (Accessibility; never in banking/password apps, never in password boxes):
#     "screen parho" (reads everything aloud, "aage" = next part, "ruko" = stop),
#     "<words> select karo / mark karo", "sab copy karo", "<words> copy karo",
#     "paste karo", "likho <text>", "mita ke likho <text>", "<button> dabao"
#   SETTINGS: "brightness 50 / brightness full / brightness kam", "rotate on/off",
#     "wifi / bluetooth / data / airplane / location on|off" (opens the page and flips the switch),
#     "settings kholo <wifi/bluetooth/display/sound/battery/apps/location/storage/...>"
#   APPS: "<app> uninstall karo" (taps OK for him; never ShutUp/system/banking apps),
#     "<app> install karo" (Play Store + taps Install), "koi achhi editing app download karo"
#     (AI picks a well known app; "koi aur" = another), "apk install karo" (opens Downloads,
#     taps Install after he picks the file). Only Play Store / official apps - no mod / cracked apps.
#   MAPS: "<jagah> ka map lagao / le chalo / rasta dikhao", "copy wali location ka map lagao",
#     "screen wali location lagao", "message khol ke <address words> wala map lagao",
#     "aakhri message wali location lagao". Before navigating it always reads the address
#     (house number clearly) and asks "yahi lagaun?"; several close ones -> he picks "164 wala".
import difflib
import re
import threading
import time
import urllib.parse

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.core.clipboard import Clipboard

YES = ("haan", "han", "ha", "ji", "ji haan", "yes", "haan lagao", "haan ji", "theek hai", "ok", "okay",
       "kar do", "karo", "haan karo", "lagao", "laga do", "yahi", "yahi lagao", "sahi hai")
NO = ("nahi", "nahin", "no", "mat karo", "cancel", "rehne do", "chhodo")
ORD = {"pehla": 0, "pehle": 0, "first": 0, "ek": 0, "doosra": 1, "dusra": 1, "second": 1, "do": 1,
       "teesra": 2, "tisra": 2, "third": 2, "teen": 2, "chautha": 3, "chotha": 3}

STREET = (r"Drive|Dr|Street|St|Road|Rd|Avenue|Ave|Boulevard|Blvd|Lane|Ln|Way|Court|Ct|Crescent|Cres|"
          r"Place|Pl|Circle|Cir|Trail|Trl|Parkway|Pkwy|Highway|Hwy|Terrace|Gate|Square|Sq|Close|Grove|"
          r"Heights|Hts|Row|Path|Line|Sideroad|Concession|Block|Sector|Phase|Colony|Town|Bazar|Bazaar")
ADDR_RE = re.compile(r"\b\d{1,6}[A-Za-z]?\s+(?:[A-Za-z0-9.'-]+\s+){0,5}?(?:%s)\b\.?"
                     r"(?:\s*(?:,|\s)\s*(?:unit|apt|suite|#)\s*\w+)?"
                     r"(?:\s*,\s*[A-Za-z .'-]{2,30})?(?:\s*,?\s*[A-Z]{2}\b)?"
                     r"(?:\s*,?\s*[A-Z]\d[A-Z]\s?\d[A-Z]\d)?" % STREET, re.I)
LINK_RE = re.compile(r"https?://\S*(?:maps\.app\.goo\.gl|goo\.gl/maps|google\.[a-z.]+/maps|maps\.google|"
                     r"waze\.com|maps\.apple)\S*", re.I)
GEO_RE = re.compile(r"(-?\d{1,2}\.\d{3,})\s*,\s*(-?\d{1,3}\.\d{3,})")
PIRATE_RE = re.compile(r"\b(mod apk|modded|mod wala|crack|cracked|hacked|hack wala|patched|premium free|"
                       r"free premium|pirated|nulled)\b")

SETTINGS = {
    "wifi": "android.settings.WIFI_SETTINGS", "wi-fi": "android.settings.WIFI_SETTINGS",
    "bluetooth": "android.settings.BLUETOOTH_SETTINGS", "display": "android.settings.DISPLAY_SETTINGS",
    "screen": "android.settings.DISPLAY_SETTINGS", "sound": "android.settings.SOUND_SETTINGS",
    "awaaz": "android.settings.SOUND_SETTINGS", "battery": "android.intent.action.POWER_USAGE_SUMMARY",
    "apps": "android.settings.APPLICATION_SETTINGS", "location": "android.settings.LOCATION_SOURCE_SETTINGS",
    "storage": "android.settings.INTERNAL_STORAGE_SETTINGS", "notifications": "android.settings.ALL_APPS_NOTIFICATION_SETTINGS",
    "security": "android.settings.SECURITY_SETTINGS", "date": "android.settings.DATE_SETTINGS",
    "time": "android.settings.DATE_SETTINGS", "language": "android.settings.LOCALE_SETTINGS",
    "accessibility": "android.settings.ACCESSIBILITY_SETTINGS",
    "developer": "android.settings.APPLICATION_DEVELOPMENT_SETTINGS", "about": "android.settings.DEVICE_INFO_SETTINGS",
    "data": "android.settings.DATA_ROAMING_SETTINGS", "mobile data": "android.settings.DATA_ROAMING_SETTINGS",
    "airplane": "android.settings.AIRPLANE_MODE_SETTINGS", "hotspot": "android.settings.WIRELESS_SETTINGS",
    "nfc": "android.settings.NFC_SETTINGS", "vpn": "android.settings.VPN_SETTINGS",
}
TOGGLE_PAGES = {
    "wifi": ("android.settings.panel.action.WIFI", "android.settings.WIFI_SETTINGS"),
    "bluetooth": ("android.settings.BLUETOOTH_SETTINGS", None),
    "data": ("android.settings.DATA_ROAMING_SETTINGS", None),
    "airplane": ("android.settings.AIRPLANE_MODE_SETTINGS", None),
    "location": ("android.settings.LOCATION_SOURCE_SETTINGS", None),
    "hotspot": ("android.settings.WIRELESS_SETTINGS", None),
    "nfc": ("android.settings.NFC_SETTINGS", None),
}
TOGGLE_WORDS = {"wifi": "wifi", "wi-fi": "wifi", "wai fai": "wifi", "bluetooth": "bluetooth",
                "blutooth": "bluetooth", "data": "data", "mobile data": "data", "internet": "data",
                "airplane": "airplane", "airplane mode": "airplane", "flight mode": "airplane",
                "location": "location", "gps": "location", "hotspot": "hotspot", "nfc": "nfc"}
ON_W = r"(on|chalu|chala do|on karo|on kar do|kholo|enable)"
OFF_W = r"(off|band|band karo|band kar do|off karo|off kar do|disable)"


def find_place(text):
    """Best place in a message: ('link', url) / ('geo', 'lat,lng') / ('addr', address) / None."""
    if not text:
        return None
    m = LINK_RE.search(text)
    if m:
        return ("link", m.group(0).rstrip(").,"))
    m = GEO_RE.search(text)
    if m:
        return ("geo", "%s,%s" % (m.group(1), m.group(2)))
    m = ADDR_RE.search(text)
    if m:
        addr = " ".join(m.group(0).split()).strip(" ,.")
        return ("addr", re.sub(r"\s+[A-Za-z]$", "", addr))
    return None


def _words(s):
    return re.findall(r"[a-z0-9]+", (s or "").lower())


def _score(query_words, text):
    """How well the spoken words fit a message (numbers count a lot, spelling can be off)."""
    tw = _words(text)
    if not tw:
        return 0.0
    sc = 0.0
    for q in query_words:
        if q.isdigit():
            if q in tw:
                sc += 3
            elif any(w.isdigit() and abs(int(w) - int(q)) <= 10 and len(w) == len(q) for w in tw):
                sc += 1.2          # 160 vs 162 - same street, near number
        elif len(q) >= 3:
            best = max(difflib.SequenceMatcher(None, q, w).ratio() for w in tw)
            if best >= 0.72:
                sc += best
    return sc


class AppPart54:

    # ================================================================ small helpers
    def _A(self):
        return autoclass("org.affi.access.AffiText")

    def _p54_access(self):
        try:
            return bool(self._A().on())
        except Exception:
            return False

    def _p54_need_access(self):
        self.say("Iske liye ShutUp ki Accessibility on honi chahiye: Settings, Accessibility, ShutUp/AFFI on karein.")

    def _p54_speak(self, text):
        """Speak in Gemini's voice if the Live call is on, else the phone voice."""
        if getattr(self, "_p32_cap", None) is not None:
            return self.say(text)
        live = False
        try:
            live = bool(self._p34_mute_phone())
        except Exception:
            pass
        if live:
            try:
                self._live().sendText("Ye text bilkul waise hi parh kar sunao, kuch mat badlo, "
                                      "koi comment mat do:\n" + text)
                return None
            except Exception:
                pass
        return self.say(text)

    def _p54_intent(self, action, data=None, pkg=None):
        Intent = autoclass("android.content.Intent")
        Uri = autoclass("android.net.Uri")
        PA = autoclass("org.kivy.android.PythonActivity")
        it = Intent(action, Uri.parse(data)) if data else Intent(action)
        if pkg:
            it.setPackage(pkg)
        it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        PA.mActivity.startActivity(it)

    def _p54_steps(self, steps):
        try:
            return bool(autoclass("org.affi.access.AffiAccess").run(steps))
        except Exception:
            return False

    def _p54_ask(self, kind, options, question):
        self._p54_pending = {"kind": kind, "options": options, "until": time.time() + 90}
        self._p54_speak(question)
        try:
            self.heard_lbl.text = "> " + question[:200]
        except Exception:
            pass

    # ================================================================ screen text
    def _p54_read_screen(self):
        if not self._p54_access():
            return self._p54_need_access()
        A = self._A()
        if A.blocked():
            return self.say("Ye banking/password app hai - is ki screen main nahi parhti.")
        txt = str(A.allText() or "")
        if not txt:
            return self.say("Screen par parhne ko kuch nahi mila.")
        parts, cur = [], ""
        for line in txt.split("\n"):
            if len(cur) + len(line) > 450 and cur:
                parts.append(cur)
                cur = ""
            cur += line.strip() + ". "
        if cur:
            parts.append(cur)
        self._p54_parts = parts
        self._p54_idx = 0
        self._p54_next_part(auto=True)

    def _p54_next_part(self, auto=False):
        parts = getattr(self, "_p54_parts", None) or []
        i = getattr(self, "_p54_idx", 0)
        ev = getattr(self, "_p54_ev", None)
        if ev is not None:
            ev.cancel()
            self._p54_ev = None
        if i >= len(parts):
            self._p54_parts = None
            return self.say("Screen poori parh li.")
        chunk = parts[i]
        self._p54_idx = i + 1
        more = self._p54_idx < len(parts)
        live = getattr(self, "_p32_cap", None) is not None
        self._p54_speak(chunk + (" ... aage parhun? 'aage' bolein." if more and live else ""))
        if more and not live:
            # phone voice: carry on by itself (about 14 letters a second); "ruko" stops
            self._p54_ev = Clock.schedule_once(lambda dt: self._p54_next_part(auto=True),
                                               max(4.0, len(chunk) / 14.0 + 1.0))

    def _p54_stop_read(self):
        ev = getattr(self, "_p54_ev", None)
        if ev is not None:
            ev.cancel()
        self._p54_ev = None
        had = bool(getattr(self, "_p54_parts", None))
        try:
            self.stop_speaking()
        except Exception:
            pass
        return had

    def _p54_text_cmd(self, t, raw):
        r = None
        m = re.match(r"^(?:select karo|mark karo|highlight karo)\s+(.+)$", t) or \
            re.match(r"^(.+?)\s+(?:ko\s+)?(?:select|mark|highlight)\s+(?:karo|kar do)$", t)
        if m:
            r = ("select", m.group(1))
        elif t in ("sab copy karo", "sara copy karo", "saara copy karo", "poori screen copy karo",
                   "screen copy karo", "sab kuch copy karo"):
            r = ("copy", "")
        else:
            m = re.match(r"^copy karo\s+(.+)$", t) or re.match(r"^(.+?)\s+copy\s+(?:karo|kar do|kar lo)$", t)
            if m and m.group(1) not in ("ye", "isko", "is", "yeh"):
                r = ("copy", m.group(1))
            elif t in ("paste karo", "yahan paste karo", "paste kar do", "is mein paste karo", "idhar paste karo"):
                r = ("paste", "")
            else:
                m = re.match(r"^(?:mita ke likho|mita kar likho|replace karo)\s+(.+)$", t)
                if m:
                    r = ("write_new", m.group(1))
                else:
                    m = re.match(r"^(?:likho|box mein likho|yahan likho|type karo)\s+(.+)$", t)
                    if m:
                        r = ("write", m.group(1))
                    else:
                        m = re.match(r"^(.+?)\s+(?:dabao|daba do|pe click karo|par click karo|pe tap karo|par tap karo)$", t)
                        if m and len(m.group(1)) <= 40:
                            r = ("tap", m.group(1))
        if not r:
            return False
        if not self._p54_access():
            self._p54_need_access()
            return True
        A = self._A()
        kind, arg = r
        # keep the user's own capital letters for writing
        if kind in ("write", "write_new"):
            mm = re.search(r"(?i)(?:likho|type karo|replace karo)\s+(.+)$", raw or "")
            if mm:
                arg = mm.group(1).strip()
        try:
            if kind == "select":
                res = str(A.select(arg))
            elif kind == "copy":
                res = str(A.copy(arg))
            elif kind == "paste":
                res = str(A.paste())
            elif kind == "write":
                res = str(A.write(arg, False))
            elif kind == "write_new":
                res = str(A.write(arg, True))
            else:
                res = str(A.tap(arg))
        except Exception as e:
            res = "error " + str(e)[:60]
        msgs = {"ok": {"select": "Mark kar diya: %s" % arg, "copy": "Copy ho gaya." if not arg else "'%s' copy ho gaya." % arg,
                       "paste": "Paste kar diya.", "write": "Likh diya.", "write_new": "Mita ke likh diya.",
                       "tap": "'%s' daba diya." % arg},
                "private": "Ye banking/password app hai - is mein main kuch nahi karti.",
                "password": "Ye password ka box hai - is mein main nahi likhti.",
                "not found": "'%s' screen par nahi mila." % arg, "no box": "Screen par likhne ka box nahi mila.",
                "off": "Accessibility on nahi hai."}
        out = msgs.get(res)
        if isinstance(out, dict):
            out = out.get(kind)
        self.say(out or ("Nahi ho saka (%s)." % res))
        return True

    # ================================================================ settings
    def _p54_ctx(self):
        return autoclass("org.kivy.android.PythonActivity").mActivity

    def _p54_can_write(self):
        S = autoclass("android.provider.Settings$System")
        ctx = self._p54_ctx()
        if S.canWrite(ctx):
            return True
        self._p54_intent("android.settings.action.MANAGE_WRITE_SETTINGS", "package:" + ctx.getPackageName())
        self.say("Pehle ShutUp ko 'Modify system settings' ki ijazat de dein, phir dobara bolein.")
        return False

    def _p54_brightness(self, level):
        if not ANDROID or not self._p54_can_write():
            return
        S = autoclass("android.provider.Settings$System")
        cr = self._p54_ctx().getContentResolver()
        try:
            cur = S.getInt(cr, S.SCREEN_BRIGHTNESS)
        except Exception:
            cur = 128
        if level == "up":
            v = min(255, cur + 60)
        elif level == "down":
            v = max(5, cur - 60)
        else:
            v = max(5, min(255, int(int(level) * 255 / 100)))
        S.putInt(cr, S.SCREEN_BRIGHTNESS_MODE, S.SCREEN_BRIGHTNESS_MODE_MANUAL)
        S.putInt(cr, S.SCREEN_BRIGHTNESS, v)
        self.say("Brightness %d percent." % int(v * 100 / 255))

    def _p54_rotate(self, on):
        if not ANDROID or not self._p54_can_write():
            return
        S = autoclass("android.provider.Settings$System")
        S.putInt(self._p54_ctx().getContentResolver(), S.ACCELEROMETER_ROTATION, 1 if on else 0)
        self.say("Auto rotate on." if on else "Auto rotate band.")

    def _p54_toggle(self, what, on):
        page, alt = TOGGLE_PAGES[what]
        try:
            self._p54_intent(page)
        except Exception:
            if alt:
                self._p54_intent(alt)
            else:
                return self.say("Ye settings page nahi khula.")
        if not self._p54_access():
            return self.say("Page khol diya - switch khud daba dein (Accessibility on ho to main daba deti hoon).")

        def flip(dt):
            try:
                r = str(self._A().setSwitch(bool(on)))
            except Exception as e:
                r = "error " + str(e)[:40]
            name = {"wifi": "WiFi", "data": "Mobile data", "airplane": "Airplane mode", "location": "Location",
                    "bluetooth": "Bluetooth", "hotspot": "Hotspot", "nfc": "NFC"}[what]
            if r in ("on", "off"):
                self.say("%s %s kar diya." % (name, "on" if on else "band"))
            elif r == "same":
                self.say("%s pehle se %s hai." % (name, "on" if on else "band"))
            else:
                self.say("%s ka page khol diya, switch nahi mila - khud daba dein." % name)
        Clock.schedule_once(flip, 2.0)

    def _p54_settings_cmd(self, t):
        m = re.match(r"^brightness\s+(\d{1,3})(?:\s*(?:percent|%))?(?:\s+karo)?$", t)
        if m:
            self._p54_brightness(m.group(1))
            return True
        if re.match(r"^(brightness|roshni)\s+(full|max|poori|zyada|zyada karo|badha do|barha do|up|tez karo)$", t):
            self._p54_brightness("100" if re.search(r"full|max|poori", t) else "up")
            return True
        if re.match(r"^(brightness|roshni)\s+(kam|kam karo|ghata do|down|halki karo|low)$", t):
            self._p54_brightness("down")
            return True
        m = re.match(r"^(?:auto\s*)?rotate\s+(on|off|band|chalu)(?:\s+karo)?$", t) or \
            re.match(r"^(?:screen\s+)?rotation\s+(on|off|band|chalu)(?:\s+karo)?$", t)
        if m:
            self._p54_rotate(m.group(1) in ("on", "chalu"))
            return True
        m = re.match(r"^(?:settings|setting)\s+(?:kholo|khol do|open karo)\s+(.+)$", t) or \
            re.match(r"^(.+?)\s+(?:settings|setting)\s+(?:kholo|khol do|open karo)$", t)
        if m:
            page = m.group(1).strip()
            action = SETTINGS.get(page) or next((v for k, v in SETTINGS.items() if k in page), None)
            if action:
                try:
                    self._p54_intent(action)
                except Exception:
                    self._p54_intent("android.settings.SETTINGS")
                self.say("%s ki settings khol di." % page)
                return True
        for word, what in sorted(TOGGLE_WORDS.items(), key=lambda x: -len(x[0])):
            if re.match(r"^%s\s+%s$" % (re.escape(word), ON_W), t):
                self._p54_toggle(what, True)
                return True
            if re.match(r"^%s\s+%s$" % (re.escape(word), OFF_W), t):
                self._p54_toggle(what, False)
                return True
        return False

    # ================================================================ apps
    def _p54_find_app(self, name):
        from affi_part26 import clean_app_name, _squash
        try:
            if not getattr(self, "app_list", None):
                self.app_list = self.load_apps()
        except Exception:
            pass
        want = _squash(clean_app_name(name))
        best, score = None, 0.0
        for label, pkg in (getattr(self, "app_list", None) or {}).items():
            lab = _squash(label)
            if not lab or not want:
                continue
            if lab == want:
                return label, pkg
            sc = 0.9 if (len(want) >= 3 and (want in lab or lab in want)) else \
                difflib.SequenceMatcher(None, want, lab).ratio()
            if sc > score:
                best, score = (label, pkg), sc
        return best if score >= 0.72 else None

    def _p54_uninstall(self, name):
        hit = self._p54_find_app(name)
        if not hit:
            return self.say("'%s' naam ki app phone mein nahi mili." % name)
        label, pkg = hit
        ctx = self._p54_ctx()
        if pkg == ctx.getPackageName():
            return self.say("ShutUp ko main khud nahi hata sakti.")
        try:
            if bool(autoclass("org.affi.access.AffiDo").isPrivate(pkg)):
                return self.say("Ye banking/wallet app hai - isay main nahi chhooti. Khud hata sakte hain.")
        except Exception:
            pass
        try:
            ai = ctx.getPackageManager().getApplicationInfo(pkg, 0)
            if ai.flags & 1:           # FLAG_SYSTEM
                return self.say("%s phone ki system app hai - isay hatana theek nahi." % label.title())
        except Exception:
            pass
        self._p54_ask("uninstall", [(label, pkg)], "%s ko phone se hata doon? 'haan' bolein." % label.title())

    def _p54_do_uninstall(self, label, pkg):
        try:
            self._p54_intent("android.intent.action.DELETE", "package:" + pkg)
        except Exception as e:
            return self.say("Uninstall nahi khula: " + str(e)[:60])
        self._p54_steps("wait:1300\nclick:OK\nclick:Uninstall")
        self.say("%s hata rahi hoon." % label.title())

    def _p54_install(self, name):
        q = urllib.parse.quote(name)
        try:
            self._p54_intent("android.intent.action.VIEW", "market://search?q=%s&c=apps" % q, "com.android.vending")
        except Exception:
            self.open_url("https://play.google.com/store/search?q=%s&c=apps" % q)
        if self._p54_steps("wait:4500\nclick:Install"):
            self.say("Play Store mein %s dhoond kar Install daba rahi hoon. Agar sahi app na ho to bata dein." % name)
        else:
            self.say("Play Store mein %s khol diya - Install daba dein." % name)

    def _p54_suggest(self, category):
        shown = getattr(self, "_p54_shown", [])
        self.say("Achhi %s dhoond rahi hoon..." % category)

        def run():
            ask = ("Suggest ONE well-known, highly rated, free-to-download Android app from the official "
                   "Google Play Store for: %s. Not these: %s. Reply exactly as: NAME | one short reason in "
                   "Roman Urdu. Nothing else." % (category, ", ".join(shown) or "none"))
            try:
                out = self.ask_gemini_text(ask)
            except Exception as e:
                out = "ERR|" + str(e)[:80]

            def ui(dt):
                if out.startswith("ERR|"):
                    return self.say("Abhi suggest nahi ho saka: " + out[4:])
                nm, _, why = out.strip().strip("*").partition("|")
                nm = nm.strip().strip("*\"' ")[:40]
                if not nm:
                    return self.say("Koi app samajh nahi aayi.")
                self._p54_shown = shown + [nm]
                self._p54_last_cat = category
                self._p54_ask("install", [nm], "%s - %s. Install karun?" % (nm, why.strip()[:120]))
            Clock.schedule_once(ui)
        threading.Thread(target=run, daemon=True).start()

    def _p54_apps_cmd(self, t):
        if PIRATE_RE.search(t):
            self.say("Mod ya crack wali apps main nahi laati - un mein virus ka khatra hota hai aur ye ghalat "
                     "bhi hai. Official app Play Store se install kar deti hoon, naam batayein.")
            return True
        m = re.match(r"^uninstall\s+(?:karo|kar do)\s+(.+)$", t) or \
            re.match(r"^(.+?)\s+(?:app\s+)?(?:ko\s+)?uninstall\s*(?:karo|kar do|do|de)?$", t) or \
            re.match(r"^(.+?)\s+app\s+(?:ko\s+)?(?:delete|hata|nikal)\s*(?:karo|kar do|do|de)$", t) or \
            re.match(r"^(.+?)\s+(?:app\s+)?(?:ko\s+)?phone se\s+(?:hata|nikal|delete)\s*(?:karo|kar do|do|de)$", t)
        if m and not re.search(r"\b(reminder|reminders|shopping|notes|message|photo|file|kharcha)\b", m.group(1)):
            self._p54_uninstall(m.group(1).replace(" app", "").strip())
            return True
        if t in ("apk install karo", "is apk ko install karo", "apk install kar do", "download wali apk install karo"):
            try:
                self._p54_intent("android.intent.action.VIEW_DOWNLOADS")
            except Exception:
                pass
            self._p54_steps("wait:5000\nclick:Install\nwait:4000\nclick:Install\nwait:4000\nclick:Install")
            self.say("Downloads khol diye. APK file par tap karein, Install main daba dungi. "
                     "Pehli dafa 'Allow from this source' on karna pad sakta hai.")
            return True
        m = re.match(r"^(?:play store (?:khol ke|se)\s+)?(?:mujhe\s+)?(?:koi|ek)\s+(?:achhi|acchi|achi|badhiya|best)?\s*"
                     r"(?:si\s+)?(.+?)\s+(?:app|application)\s+(?:download|install)\s*(?:karo|kar do|kardo|de do)?$", t)
        if m:
            self._p54_suggest(m.group(1).strip() + " app")
            return True
        if t in ("koi aur", "koi aur dikhao", "aur dikhao", "doosri dikhao", "koi aur app") and \
                getattr(self, "_p54_last_cat", None):
            self._p54_suggest(self._p54_last_cat)
            return True
        m = re.match(r"^(?:play store (?:se|khol ke|mein)\s+)?(.+?)\s+(?:app\s+)?install\s*(?:karo|kar do|kardo|kar de)$", t) or \
            re.match(r"^(?:play store (?:se|khol ke|mein)\s+)(.+?)\s+(?:app\s+)?download\s*(?:karo|kar do|kardo|kar de)$", t) or \
            re.match(r"^(.+?)\s+app\s+download\s*(?:karo|kar do|kardo|kar de)$", t) or \
            re.match(r"^install karo\s+(.+)$", t)
        if m:
            name = m.group(1).replace(" app", "").strip()
            if name and name not in ("ye", "isko", "is", "apk"):
                self._p54_install(name)
                return True
        return False

    # ================================================================ maps
    def _p54_nav(self, kind, value):
        try:
            if kind == "link":
                self._p54_intent("android.intent.action.VIEW", value)
            else:
                uri = "google.navigation:q=" + urllib.parse.quote(value)
                try:
                    self._p54_intent("android.intent.action.VIEW", uri, "com.google.android.apps.maps")
                except Exception:
                    self._p54_intent("android.intent.action.VIEW", "geo:0,0?q=" + urllib.parse.quote(value))
            self.say("Map laga diya.")
        except Exception as e:
            self.open_url("https://www.google.com/maps/dir/?api=1&destination=" + urllib.parse.quote(value))
            self.say("Map khol diya.")

    def _p54_say_place(self, kind, value):
        if kind == "addr":
            return value
        if kind == "geo":
            return "location (%s)" % value
        return "map ka link"

    def _p54_offer(self, found, where):
        """found = list of (kind, value). Always confirm before navigating."""
        uniq = []
        for f in found:
            if f not in uniq:
                uniq.append(f)
        if not uniq:
            return self.say("%s mein koi address ya location nahi mili." % where)
        if len(uniq) == 1:
            k, v = uniq[0]
            return self._p54_ask("nav", uniq, "%s mein ye mila: %s. Yahi map lagaun?" % (where, self._p54_say_place(k, v)))
        lines = ["%s) %s" % (i + 1, self._p54_say_place(k, v)) for i, (k, v) in enumerate(uniq[:4])]
        self._p54_ask("nav", uniq[:4], "%s mein ye mile: %s. Kaun sa lagaun? Number bolein, jaise '164 wala' ya 'pehla'."
                      % (where, "; ".join(lines)))

    def _p54_sms(self, n=300):
        if not ANDROID:
            return []
        ctx = self._p54_ctx()
        try:
            if ctx.checkSelfPermission("android.permission.READ_SMS") != 0:
                from android.permissions import request_permissions
                request_permissions(["android.permission.READ_SMS"])
                return None
        except Exception:
            pass
        Uri = autoclass("android.net.Uri")
        out = []
        cur = ctx.getContentResolver().query(Uri.parse("content://sms/inbox"), ["address", "body"],
                                             None, None, "date DESC")
        if cur is not None:
            while cur.moveToNext() and len(out) < n:
                out.append((str(cur.getString(0) or ""), str(cur.getString(1) or "")))
            cur.close()
        return out

    def _p54_sms_place(self, words):
        msgs = self._p54_sms()
        if msgs is None:
            return self.say("Messages parhne ki ijazat de dein, phir dobara bolein.")
        if not msgs:
            return self.say("Koi message nahi mila.")
        qw = [w for w in _words(words) if w not in ("wala", "wali", "wale", "ka", "ki", "ke", "map", "location",
                                                    "mein", "message", "khol", "jo", "hai", "padi", "pada")]
        found = []
        if not qw:                                   # "aakhri message wali location"
            for a, b in msgs:
                p = find_place(b)
                if p:
                    return self._p54_offer([p], "Aakhri message (%s)" % a)
            return self.say("Haal ke messages mein koi address nahi mila.")
        scored = []
        for a, b in msgs:
            p = find_place(b)
            if not p:
                continue
            s = _score(qw, b)
            if s >= 1.5:
                scored.append((s, p))
        scored.sort(key=lambda x: -x[0])
        if not scored:
            return self.say("'%s' wala address messages mein nahi mila." % words)
        top = scored[0][0]
        found = [p for s, p in scored if s >= top - 2.5][:4]
        self._p54_offer(found, "Messages")

    def _p54_maps_cmd(self, t, raw):
        m = re.match(r"^(?:message|messages|sms|msg)\s+(?:khol ke|kholo aur|mein se|mein)\s+(.+?)\s+"
                     r"(?:wala|wali|wale|ka|ki)?\s*(?:map|location|address|rasta)\s*(?:lagao|laga do|chalao|dikhao)?$", t) or \
            re.match(r"^(?:message|messages|sms)\s+(?:mein|me)\s+jo\s+(.+?)\s+(?:hai|pada hai|padi hai)\s*"
                     r"(?:uska|us ka|wo|woh)?\s*(?:map|location)\s*(?:lagao|laga do)?$", t)
        if m:
            self._p54_sms_place(m.group(1))
            return True
        if re.match(r"^(?:aakhri|akhri|last|naye|naya)\s+(?:message|msg|sms)\s+(?:wali|wala|ki|ka)\s+"
                    r"(?:location|map|address)\s*(?:lagao|laga do)?$", t):
            self._p54_sms_place("")
            return True
        if re.match(r"^(?:copy wali|copy ki hui|jo copy ki hai|jo copy kiya hai)\s*(?:us ka|uska)?\s*"
                    r"(?:location|link|address)?\s*(?:ka|ki)?\s*(?:map|location)\s*(?:lagao|laga do)?$", t):
            p = find_place(Clipboard.paste() or "")
            if not p:
                txt = (Clipboard.paste() or "").strip()
                p = ("addr", txt[:120]) if 3 <= len(txt) <= 120 else None
            if not p:
                self.say("Clipboard mein koi location nahi mili.")
            else:
                self._p54_offer([p], "Copy ki hui cheez")
            return True
        if re.match(r"^(?:screen|is chat|chat|yahan)\s+(?:wali|wala|ki|par|pe|mein)\s+(?:jo\s+)?(?:location|address|map)\s*"
                    r"(?:hai)?\s*(?:uska map)?\s*(?:lagao|laga do)?$", t):
            if not self._p54_access():
                self._p54_need_access()
                return True
            txt = str(self._A().allText() or "")
            lines = [ln for ln in txt.split("\n") if find_place(ln)]
            found = [find_place(ln) for ln in lines[-4:]][::-1]
            self._p54_offer(found, "Screen")
            return True
        m = re.match(r"^(\w+)\s+(?:mein|me)\s+(.+?)\s+(?:ne)\s+jo\s+(?:location|address|map)\s+(?:bheji|bheja|share ki)\s+"
                     r"(?:hai|thi)?\s*(?:wo|woh|us ka|uska)?\s*(?:map)?\s*(?:lagao|laga do)$", t)
        if m:
            app, person = m.group(1), m.group(2)
            if app in ("message", "messages", "sms"):
                self._p54_sms_place(person)
                return True
            if not self.open_any_app(app):
                self.say("%s app nahi khuli." % app)
                return True
            try:
                self.do_action({"a": "app_search", "q": person})
            except Exception:
                pass

            def later(dt):
                try:
                    self.do_action({"a": "tap_item", "count": 1})
                except Exception:
                    pass
                Clock.schedule_once(lambda dt: self._p54_maps_cmd("screen wali location lagao", ""), 3.5)
            Clock.schedule_once(later, 3.5)
            self.say("%s mein %s ki chat khol rahi hoon..." % (app, person))
            return True
        m = re.match(r"^(.+?)\s+(?:ka|ki|ke)\s+(?:map|rasta|raasta|location)\s+(?:lagao|laga do|dikhao|chalao)$", t) or \
            re.match(r"^(.+?)\s+le chalo$", t) or \
            re.match(r"^(?:navigate to|navigation)\s+(.+)$", t)
        if m:
            place = m.group(1).strip()
            if place and place not in ("ghar ka", "is", "us", "ye", "wahan"):
                mm = re.search(r"(?i)^(.+?)\s+(?:ka|ki|ke|le chalo)\b", raw or "")
                self._p54_nav("place", (mm.group(1) if mm else place).strip())
                return True
        return False

    # ================================================================ answers to my questions
    def _p54_answer(self, t):
        p = getattr(self, "_p54_pending", None)
        if not p or time.time() > p["until"]:
            self._p54_pending = None
            return False
        opts = p["options"]
        pick = None
        if t in NO:
            self._p54_pending = None
            self.say("Theek hai, nahi kiya.")
            return True
        if t in YES and len(opts) == 1:
            pick = opts[0]
        if pick is None:
            nums = re.findall(r"\d+", t)
            for n in nums:
                for o in opts:
                    if p["kind"] == "nav" and re.search(r"\b%s\b" % n, str(o[1])):
                        pick = o
                        break
                if pick is None and len(n) == 1 and 1 <= int(n) <= len(opts):
                    pick = opts[int(n) - 1]
                if pick:
                    break
        if pick is None:
            for w, i in ORD.items():
                if re.search(r"\b%s\b" % w, t) and i < len(opts):
                    pick = opts[i]
                    break
        if pick is None:
            if t in YES:
                self.say("Kaun sa? Number bolein, jaise 'pehla' ya '164 wala'.")
                return True
            return False
        self._p54_pending = None
        if p["kind"] == "nav":
            self._p54_nav(pick[0], pick[1])
        elif p["kind"] == "uninstall":
            self._p54_do_uninstall(pick[0], pick[1])
        elif p["kind"] == "install":
            self._p54_install(pick)
        return True

    def _p31_system(self):
        s = super()._p31_system()
        return s + (" If AFFI asked him something (yahi lagaun? / kaun sa? / install karun? / hata doon?), "
                    "send his reply to affi_tool as the command, e.g. 'haan', 'nahi', '164 wala', 'pehla'.")

    # ================================================================ commands
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        raw = (original or text or "").strip()
        try:
            if self._p54_answer(t):
                return None
            if t in ("ruko", "ruk jao", "bas karo", "chup", "stop") and self._p54_stop_read():
                self.say("Theek hai.")
                return None
            if t in ("aage", "aage parho", "aur parho", "agla", "next") and getattr(self, "_p54_parts", None):
                self._p54_next_part()
                return None
            if t in ("screen parho", "screen padho", "screen parh ke sunao", "screen padh ke sunao",
                     "sab parho", "ye screen parho", "screen read karo", "read screen", "screen par kya hai",
                     "screen pe kya likha hai", "parh ke sunao", "padh ke sunao"):
                self._p54_read_screen()
                return None
            if self._p54_text_cmd(t, raw) or self._p54_settings_cmd(t) or self._p54_apps_cmd(t) \
                    or self._p54_maps_cmd(t, raw):
                return None
        except Exception as e:
            try:
                self.heard_lbl.text = "> p54 error: " + str(e)[:80]
            except Exception:
                pass
        return super().run_command(text, original)
