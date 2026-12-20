# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
# This part: tools by voice or typing -
#   To-do list : "todo add doodh lana", "todo list", "todo done 2", "todo clear"
#   WiFi check : "wifi check"
#   App check  : "permissions whatsapp"
#   Phone scan : "security check"
# Also: mic hears URDU, Urdu-script words become commands,
# a notification keeps AFFI one tap away, and the mic restarts
# by itself when you come back to AFFI.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import os
import sys

MIC_LANG = "ur-PK"          # change to "hi-IN" or "en-US" if you want

# ---------- make every speech Intent ask for Urdu ----------
_SPEECH_ACTIONS = ("android.speech.action.RECOGNIZE_SPEECH",
                   "android.speech.action.VOICE_SEARCH_HANDS_FREE",
                   "android.speech.action.WEB_SEARCH")


class _IntentProxy(object):
    def __init__(self, real):
        self._real = real

    def __getattr__(self, name):
        return getattr(self._real, name)

    def __call__(self, *args):
        it = self._real(*args)
        try:
            if args and str(args[0]) in _SPEECH_ACTIONS:
                it.putExtra("android.speech.extra.LANGUAGE", MIC_LANG)
                it.putExtra("android.speech.extra.LANGUAGE_PREFERENCE", MIC_LANG)
                it.putExtra("android.speech.extra.ONLY_RETURN_LANGUAGE_PREFERENCE", MIC_LANG)
        except Exception:
            pass
        return it


try:
    if ANDROID and not isinstance(Intent, _IntentProxy):
        _proxy = _IntentProxy(Intent)
        for _n, _m in list(sys.modules.items()):
            if _n.startswith("affi") and _m is not None and \
                    getattr(_m, "Intent", None) is _proxy._real:
                _m.Intent = _proxy
        Intent = _proxy
except Exception:
    pass

# ---------- Urdu script words -> words AFFI already knows ----------
URDU_WORDS = [
    ("کھول دو", "kholo"), ("کھولیں", "kholo"), ("کھولو", "kholo"), ("کھول", "kholo"),
    ("چلاؤ", "chalao"), ("چلا دو", "chalao"), ("بند کرو", "band karo"), ("بند", "band"),
    ("واٹس ایپ", "whatsapp"), ("واٹس اپ", "whatsapp"), ("یوٹیوب", "youtube"),
    ("یو ٹیوب", "youtube"), ("فیس بک", "facebook"), ("انسٹاگرام", "instagram"),
    ("ٹک ٹاک", "tiktok"), ("ٹک ٹوک", "tiktok"), ("اسنیپ چیٹ", "snapchat"),
    ("سنیپ چیٹ", "snapchat"), ("اسنیپ", "snapchat"), ("کروم", "chrome"),
    ("گوگل", "google"), ("ٹیلی گرام", "telegram"), ("میسنجر", "messenger"),
    ("کیمرہ", "camera"), ("کیمرا", "camera"), ("گیلری", "gallery"),
    ("تصویریں", "photos"), ("سیٹنگز", "settings"), ("سیٹنگ", "settings"),
    ("میسجز", "messages"), ("میسج", "messages"), ("پیغام", "messages"),
    ("کانٹیکٹس", "contacts"), ("رابطے", "contacts"), ("فون", "phone"),
    ("ہوم اسکرین", "home"), ("ہوم", "home"), ("کیلکولیٹر", "calculator app"),
    ("گھڑی", "clock"), ("الارم", "alarms"), ("گانے", "songs"), ("میوزک", "music"),
    ("ای میل", "email"), ("فائلیں", "files"), ("ٹرمکس", "termux"),
    ("وائی فائی چیک", "wifi check"), ("سیکیورٹی چیک", "security check"),
    ("ایپ", "app"), ("کو", "ko"), ("پر", "par"), ("جاؤ", "jao"),
]


def urdu_to_roman_command(text):
    """Only for short commands: turns known Urdu words into Roman ones.
    Returns None when the text is not a known command."""
    t = text.strip()
    if not any("\u0600" <= ch <= "\u06ff" for ch in t):
        return None
    out = " " + t + " "
    hit = False
    for ur, ro in URDU_WORDS:
        if ur in out:
            out = out.replace(ur, " " + ro + " ")
            hit = True
    out = " ".join(out.split())
    if not hit or any("\u0600" <= ch <= "\u06ff" for ch in out):
        return None          # still has unknown Urdu words: let the AI handle it
    return out


class AppPart8:

    # ---------------- helpers ----------------
    def _tool_show(self, text, speak=None):
        try:
            self.heard_lbl.text = "> " + text
        except Exception:
            pass
        try:
            self.say(speak or text)
        except Exception:
            pass

    def _todo_path(self):
        return os.path.join(self.user_data_dir, "affi_todo.json")

    def _todo_load(self):
        try:
            with open(self._todo_path()) as f:
                return json.load(f)
        except Exception:
            return []

    def _todo_save(self, items):
        try:
            with open(self._todo_path(), "w") as f:
                json.dump(items, f)
        except Exception:
            pass

    # ---------------- commands ----------------
    def run_command(self, text, original=None):
        roman = urdu_to_roman_command(text or "")
        if roman:
            original = original or text
            text = roman
        t = (text or "").lower().strip()
        try:
            if self._tools_handle(t):
                return
        except Exception as e:
            self._tool_show("Tool error: " + str(e)[:60], "Tool mein error aaya.")
            return
        return super().run_command(text, original)

    def _tools_handle(self, t):
        # ----- to-do list -----
        for w in ("todo add ", "to do add ", "kaam add ", "list mein daalo "):
            if t.startswith(w):
                item = t[len(w):].strip()
                if not item:
                    return False
                items = self._todo_load()
                items.append(item)
                self._todo_save(items)
                self._tool_show("Add ho gaya: %s (%d kaam)" % (item, len(items)),
                                "Theek hai, list mein daal diya.")
                return True
        if t in ("todo", "todo list", "to do list", "kaam dikhao", "meri list", "list dikhao"):
            items = self._todo_load()
            if not items:
                self._tool_show("List khaali hai.")
            else:
                lines = ["%d. %s" % (i + 1, x) for i, x in enumerate(items)]
                self._tool_show("\n".join(lines), "Aapke %d kaam hain. " % len(items) +
                                ", ".join(items[:5]))
            return True
        for w in ("todo done ", "to do done ", "kaam khatam ", "kaam ho gaya "):
            if t.startswith(w):
                rest = t[len(w):].strip()
                items = self._todo_load()
                idx = None
                if rest.isdigit():
                    idx = int(rest) - 1
                else:
                    for i, x in enumerate(items):
                        if rest and rest in x:
                            idx = i
                            break
                if idx is None or idx < 0 or idx >= len(items):
                    self._tool_show("Ye kaam list mein nahi mila.")
                    return True
                done = items.pop(idx)
                self._todo_save(items)
                self._tool_show("Khatam: " + done, "Shabash, ye kaam ho gaya.")
                return True
        if t in ("todo clear", "to do clear", "list saaf karo", "list clear"):
            self._todo_save([])
            self._tool_show("List saaf kar di.")
            return True

        # ----- WiFi check -----
        if "wifi" in t and any(w in t for w in ("check", "security", "safe", "status")):
            self.wifi_check()
            return True

        # ----- one app's permissions -----
        if t.startswith("permissions ") or t.endswith(" ki permissions") \
                or t.endswith(" permissions"):
            name = t.replace("permissions", " ").replace(" ki ", " ").strip()
            self.app_permissions(name)
            return True

        # ----- phone security scan -----
        if t in ("security check", "phone scan", "phone check", "security scan",
                 "phone security"):
            self.security_scan()
            return True
        return False

    # ---------------- WiFi ----------------
    def wifi_check(self):
        if not ANDROID:
            self._tool_show("WiFi check sirf phone par chalta hai.")
            return
        ctx = PythonActivity.mActivity
        wm = ctx.getApplicationContext().getSystemService("wifi")
        if wm is None or not wm.isWifiEnabled():
            self._tool_show("WiFi band hai.")
            return
        info = wm.getConnectionInfo()
        if info is None or info.getNetworkId() == -1:
            self._tool_show("WiFi on hai lekin kisi network se juda nahi.")
            return
        rssi = info.getRssi()
        if rssi >= -55:
            sig = "bohat acha"
        elif rssi >= -70:
            sig = "theek"
        else:
            sig = "kamzor"
        speed = info.getLinkSpeed()
        sec = "pata nahi"
        try:
            st = info.getCurrentSecurityType()   # Android 12+
            sec = {0: "KHULA (password nahi) - khatarnak", 1: "WEP - purana, kamzor",
                   2: "WPA2 - theek", 3: "EAP - office wala", 4: "WPA3 - bohat mehfooz",
                   5: "WPA3 enterprise", 6: "OWE", 7: "WAPI", 8: "WAPI"}.get(st, str(st))
        except Exception:
            pass
        msg = "WiFi: signal %s (%d dBm), speed %d Mbps\nSecurity: %s" % (sig, rssi, speed, sec)
        self._tool_show(msg, "WiFi signal %s hai. Security %s." % (sig, sec.split(" -")[0]))

    # ---------------- permissions ----------------
    RISKY = {
        "CAMERA": "camera", "RECORD_AUDIO": "mic", "ACCESS_FINE_LOCATION": "location",
        "ACCESS_COARSE_LOCATION": "location", "READ_CONTACTS": "contacts",
        "READ_SMS": "SMS", "SEND_SMS": "SMS", "READ_CALL_LOG": "call log",
        "CALL_PHONE": "calls", "READ_EXTERNAL_STORAGE": "files",
        "READ_MEDIA_IMAGES": "photos", "BODY_SENSORS": "body sensors",
    }

    def _granted_risky(self, pm, pkg):
        info = pm.getPackageInfo(pkg, 4096)          # GET_PERMISSIONS
        perms = info.requestedPermissions
        flags = info.requestedPermissionsFlags
        found = []
        if perms is None:
            return found
        for i in range(len(perms)):
            p = str(perms[i]).split(".")[-1]
            granted = flags is not None and (int(flags[i]) & 2) != 0
            if granted and p in self.RISKY and self.RISKY[p] not in found:
                found.append(self.RISKY[p])
        return found

    def app_permissions(self, name):
        if not ANDROID:
            self._tool_show("Ye sirf phone par chalta hai.")
            return
        if not getattr(self, "app_list", None):
            self.app_list = self.load_apps()
        pkg = None
        for label, p in (self.app_list or {}).items():
            if label == name or (name and name in label):
                pkg, name = p, label
                break
        if not pkg:
            self._tool_show("'%s' app nahi mili." % name)
            return
        pm = PythonActivity.mActivity.getPackageManager()
        found = self._granted_risky(pm, pkg)
        if found:
            self._tool_show("%s ke paas: %s" % (name, ", ".join(found)),
                            "%s ke paas %s ki ijazat hai." % (name, ", ".join(found)))
        else:
            self._tool_show("%s ke paas koi khaas ijazat nahi." % name)

    def security_scan(self):
        if not ANDROID:
            self._tool_show("Ye sirf phone par chalta hai.")
            return
        if not getattr(self, "app_list", None):
            self.app_list = self.load_apps()
        pm = PythonActivity.mActivity.getPackageManager()
        heavy = []
        for label, pkg in (self.app_list or {}).items():
            try:
                f = self._granted_risky(pm, pkg)
                if "camera" in f and "mic" in f and "location" in f:
                    heavy.append(label)
            except Exception:
                pass
        if heavy:
            self._tool_show("Camera + mic + location teeno wali apps (%d):\n%s"
                            % (len(heavy), ", ".join(sorted(heavy)[:25])),
                            "%d apps ke paas camera, mic aur location teeno hain. "
                            "List screen par hai." % len(heavy))
        else:
            self._tool_show("Koi app teeno ijazat ke saath nahi mili. Phone theek lag raha hai.")

    # ---------------- stay one tap away ----------------
    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self.affi_notification(), 3)

    def on_resume(self):
        try:
            super().on_resume()
        except Exception:
            pass
        # back in AFFI: start listening again
        def _again(dt):
            try:
                if not getattr(self, "listening_on", False):
                    self._resume_mic(0)
            except Exception:
                pass
        Clock.schedule_once(_again, 1.0)

    def affi_notification(self):
        if not ANDROID:
            return
        try:
            from jnius import autoclass as _ac
            ctx = PythonActivity.mActivity
            sdk = _ac("android.os.Build$VERSION").SDK_INT
            if sdk >= 33:
                try:
                    from android.permissions import request_permissions
                    request_permissions(["android.permission.POST_NOTIFICATIONS"])
                except Exception:
                    pass
            nm = ctx.getSystemService("notification")
            if sdk >= 26:
                ch = _ac("android.app.NotificationChannel")("affi", "AFFI", 2)
                nm.createNotificationChannel(ch)
                b = _ac("android.app.Notification$Builder")(ctx, "affi")
            else:
                b = _ac("android.app.Notification$Builder")(ctx)
            b.setSmallIcon(ctx.getApplicationInfo().icon)
            b.setContentTitle("AFFI tayyar hai")
            b.setContentText("Tap karo aur bolo")
            b.setOngoing(True)
            it = ctx.getPackageManager().getLaunchIntentForPackage(ctx.getPackageName())
            it.addFlags(0x20000000 | 0x00020000)   # SINGLE_TOP | REORDER_TO_FRONT
            pi = _ac("android.app.PendingIntent").getActivity(
                ctx, 0, it, 0x04000000 | 0x08000000)  # IMMUTABLE | UPDATE_CURRENT
            b.setContentIntent(pi)
            nm.notify(7, b.build())
        except Exception as e:
            try:
                self.heard_lbl.text = "> notification error: " + str(e)[:50]
            except Exception:
                pass


# ================= FONT SIZE (chota / bada) =================
# Say or type: "font chota karo", "font bada karo", "font normal"
_FONT_FILE = os.path.join(os.environ.get("ANDROID_PRIVATE", "."), "affi_font.txt")


def _font_read():
    try:
        with open(_FONT_FILE) as f:
            return float(f.read().strip())
    except Exception:
        return 0.85          # a bit smaller than before by default


def _font_apply(scale):
    try:
        from kivy.metrics import Metrics
        Metrics.fontscale = scale
    except Exception:
        pass


_font_apply(_font_read())

_old_tools_handle = AppPart8._tools_handle


def _tools_with_font(self, t):
    small = ("font chota", "font chhota", "chota font", "chhota font", "font small",
             "فونٹ چھوٹا", "چھوٹا فونٹ")
    big = ("font bada", "font bara", "bada font", "bara font", "font big",
           "فونٹ بڑا", "بڑا فونٹ")
    normal = ("font normal", "font theek", "نارمل فونٹ")
    scale = _font_read()
    if any(w in t for w in small):
        scale = max(0.6, round(scale - 0.1, 2))
    elif any(w in t for w in big):
        scale = min(1.4, round(scale + 0.1, 2))
    elif any(w in t for w in normal):
        scale = 1.0
    else:
        return _old_tools_handle(self, t)
    try:
        with open(_FONT_FILE, "w") as f:
            f.write(str(scale))
    except Exception:
        pass
    _font_apply(scale)
    self._tool_show("Font size %d%%. Poora asar app dobara kholne par." % int(scale * 100),
                    "Font badal diya. App band karke dobara kholein.")
    return True


AppPart8._tools_handle = _tools_with_font
# ================= FIX: Roman voice + more Urdu words =================
# Mic hears Urdu, but AFFI's answers are written in Roman Urdu,
# so she speaks them with the en-IN / hi-IN voice (an Urdu voice can't read them).
def _tts_roman_voice(self):
    if self.tts is None:
        return
    for lang, country in (("en", "IN"), ("hi", "IN"), ("en", "US")):
        try:
            if self.tts.setLanguage(Locale(lang, country)) >= 0:
                self.tts_lang = "%s-%s" % (lang, country)
                return
        except Exception:
            pass
    self.tts_lang = "default"



URDU_WORDS[0:0] = [
("اوپن کرو", "open"), ("اوپن کریں", "open"), ("اوپن کر دو", "open"), ("اوپن", "open"),
    ("کھول کر", "kholo"), ("کھولنا", "kholo"), ("چلانا", "chalao"),
    ("کر دو", ""), ("کر دیں", ""), ("کریں", ""), ("کرو", ""), ("دیں", ""), ("دو", ""),
    ("پلیز", "please"), ("ذرا", "zara"), ("میرا", ""), ("میری", ""), ("میرے", ""),
    ("ایپلیکیشن", "app"), ("ایپلی کیشن", "app"), ("اپلیکیشن", "app"),
    ("واٹس ایپ", "whatsapp"), ("وٹس ایپ", "whatsapp"), ("واٹسپ", "whatsapp"),
    ("فیسبک", "facebook"), ("پلے اسٹور", "play store"), ("پلے سٹور", "play store"),
    ("جی میل", "gmail"), ("میپس", "maps"), ("نقشہ", "maps"), ("ٹویٹر", "twitter"),
    ("ایکس", "x"), ("اسپاٹیفائی", "spotify"), ("نیٹ فلکس", "netflix"), ("ایمو", "imo"),
    ("لائیکی", "likee"), ("کیپ کٹ", "capcut"), ("ٹرو کالر", "truecaller"),
    ("ڈائلر", "dialer"), ("کال", "phone"), ("گوگل کروم", "chrome"),
    ("سیلف ٹیسٹ", "self test"), ("ٹو ڈو", "todo"),
]
