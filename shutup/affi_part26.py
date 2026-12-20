# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: OPEN ANY APP, IN ANY WAY YOU SAY IT
#   The Urdu mic writes app names in Urdu letters ("یوٹیوب کھولو"), and the old
#   search only knew English names, so AFFI said "app nahi mili".
#   Now:
#     - Urdu / Hindi names of common apps are turned into English names.
#     - extra words ("kholo", "open", "app", "zara", "please" ...) are removed.
#     - spaces and small spelling differences don't matter
#       ("whats app", "you tube", "insta", "fb").
#     - "X kholo" / "X کھولو" / "open X" opens at once, without asking Gemini.
#     - if it still can't find it, AFFI says the name she looked for.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import difflib
import re

URDU_APPS = {
    "یوٹیوب": "youtube", "یو ٹیوب": "youtube", "یوٹیوپ": "youtube",
    "واٹس ایپ": "whatsapp", "واٹس اپ": "whatsapp", "وٹس ایپ": "whatsapp", "واٹساپ": "whatsapp",
    "فیس بک": "facebook", "فیسبک": "facebook", "انسٹاگرام": "instagram", "انسٹا": "instagram",
    "ٹک ٹاک": "tiktok", "ٹکٹاک": "tiktok", "اسنیپ چیٹ": "snapchat", "سنیپ چیٹ": "snapchat",
    "ٹیلیگرام": "telegram", "ٹیلی گرام": "telegram", "میسنجر": "messenger",
    "کروم": "chrome", "گوگل": "google", "جی میل": "gmail", "میپس": "maps", "نقشہ": "maps",
    "کیمرہ": "camera", "کیمرا": "camera", "گیلری": "gallery", "تصویریں": "gallery",
    "سیٹنگ": "settings", "سیٹنگز": "settings", "ترتیبات": "settings",
    "کیلکولیٹر": "calculator", "گھڑی": "clock", "الارم": "clock", "کلاک": "clock",
    "میسج": "messages", "میسجز": "messages", "پیغامات": "messages",
    "فون": "phone", "ڈائلر": "phone", "کانٹیکٹ": "contacts", "رابطے": "contacts",
    "پلے سٹور": "play store", "پلے اسٹور": "play store", "ایمیزون": "amazon",
    "والمارٹ": "walmart", "اسپاٹیفائی": "spotify", "نیٹ فلکس": "netflix",
    "ٹرمکس": "termux", "کیلنڈر": "calendar", "فائلز": "files", "فائل": "files",
    "ریکارڈر": "recorder", "ٹارچ": "torch", "ایزی پیسہ": "easypaisa", "جاز کیش": "jazzcash",
    "یوٹیوب میوزک": "youtube music", "ٹویٹر": "x", "چیٹ جی پی ٹی": "chatgpt", "کلاڈ": "claude",
    # Hindi letters
    "यूट्यूब": "youtube", "व्हाट्सएप": "whatsapp", "फेसबुक": "facebook", "इंस्टाग्राम": "instagram",
    "कैमरा": "camera", "गैलरी": "gallery", "सेटिंग": "settings", "क्रोम": "chrome",
}

SHORT_NAMES = {
    "insta": "instagram", "fb": "facebook", "yt": "youtube", "wa": "whatsapp",
    "whats app": "whatsapp", "you tube": "youtube", "face book": "facebook",
    "tik tok": "tiktok", "snap": "snapchat", "gallary": "gallery", "galary": "gallery",
    "setting": "settings", "calculater": "calculator", "massage": "messages",
    "message": "messages", "sms": "messages", "playstore": "play store",
    "dialer": "phone", "contact": "contacts", "photos": "gallery",
}

FILLER = ("kholo", "khol do", "khol", "kholna", "open karo", "open kar do", "open", "karo",
          "kar do", "do", "app", "application", "ko", "ki", "ka", "zara", "please", "plz",
          "mera", "meri", "mere", "the", "my", "ek", "wali", "wala", "affi",
          "کھولو", "کھول دو", "کھول", "اوپن کرو", "اوپن", "کرو", "کر دو", "ایپ", "ایپلیکیشن",
          "کو", "کی", "کا", "ذرا", "پلیز", "میرا", "میری", "والی", "والا", "آفی", "افی",
          "खोलो", "खोल दो", "ओपन", "करो", "ऐप", "को")

OPEN_WORDS = ("kholo", "khol do", "open", "کھولو", "کھول دو", "اوپن", "खोलो", "ओपन")


def _squash(s):
    return re.sub(r"[^0-9a-z\u0600-\u06ff\u0900-\u097f]+", "", (s or "").lower())


def clean_app_name(text):
    t = " " + " ".join((text or "").lower().split()) + " "
    for ur, en in sorted(URDU_APPS.items(), key=lambda x: -len(x[0])):
        t = t.replace(ur, " " + en + " ")
    for w in sorted(FILLER, key=len, reverse=True):
        t = re.sub(r"(?<!\S)" + re.escape(w) + r"(?!\S)", " ", t)
    t = " ".join(t.split())
    for short, full in SHORT_NAMES.items():
        if t == short or _squash(t) == _squash(short):
            t = full
    return t.strip(" .،!?")


class AppPart26:

    def open_any_app(self, name):
        raw = str(name or "")
        clean = clean_app_name(raw)
        if not clean:
            return False
        try:
            if super().open_any_app(clean):
                return True
        except Exception:
            pass
        # fuzzy: ignore spaces and small spelling mistakes
        try:
            if not self.app_list:
                self.app_list = self.load_apps()
            want = _squash(clean)
            best, score = None, 0.0
            for label, pkg in (self.app_list or {}).items():
                lab = _squash(label)
                if not lab:
                    continue
                if want == lab:
                    best, score = (label, pkg), 1.0
                    break
                if len(want) >= 3 and (want in lab or lab in want):
                    sc = 0.9 - abs(len(lab) - len(want)) * 0.01
                else:
                    sc = difflib.SequenceMatcher(None, want, lab).ratio()
                if sc > score:
                    best, score = (label, pkg), sc
            if best and score >= 0.72:
                self.open_app(best[0], best[1])
                return True
        except Exception as e:
            write_crash("p26 open: %s" % e)
        self._p26_missing = clean
        return False

    def do_action(self, a):
        try:
            if str(a.get("a", "")).lower() == "open_app":
                nm = str(a.get("name", ""))
                if not self.open_any_app(nm):
                    self.say("'%s' naam ki app phone mein nahi mili." % clean_app_name(nm))
                return None
        except Exception:
            pass
        return super().do_action(a)

    def run_command(self, text, original=None):
        raw = original or text or ""
        low = " " + " ".join(raw.lower().split()) + " "
        if len(low.split()) <= 6 and any(" " + w + " " in low or low.strip().endswith(w)
                                         for w in OPEN_WORDS):
            name = clean_app_name(raw)
            if name and self.open_any_app(name):
                return None
        return super().run_command(text, original)
