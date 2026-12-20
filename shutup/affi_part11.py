# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part:
#  1) FIX Gemini natural voice: the server mode had switched it off.
#     Say/type:  "voice key AIza...."  once (your free Gemini key) -> voice works.
#  2) FIX language: the mic no longer falls back to English by itself.
#     Say/type:  "urdu" / "english" / "hindi" to change the mic language.
#  3) "Built by SHUTUP": welcome message on first open + "tumhe kisne banaya".
#  4) SIM & phone: "sim info", "number info 03001234567",
#     "whatsapp 03001234567" (chat without saving), "packages", "secret codes"
#  (security tools are in affi_part13.py)
#
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import hashlib
import random
import socket
import string
import threading
import time

BUILDER = "SHUTUP"
WELCOME = ("Assalam o Alaikum! ShutUp mein khush aamdeed.\n\n"
           "Ye app %s ne apni mehnat aur shauq se banayi hai - "
           "taa ke aap ka phone aap ki awaaz par chale.\n\n"
           "Bas bolein: \"WhatsApp kholo\", \"PDF tools\", \"tools dikhao\" "
           "ya koi bhi sawal poochein.\n\n"
           "Shukriya ShutUp download karne ka!\n- %s" % (BUILDER, BUILDER))

# Pakistan mobile prefixes (the first network a number was given to;
# if the person moved the number (MNP) it can be on another network now)
PK_PREFIX = [
    (("0300", "0301", "0302", "0303", "0304", "0305", "0306", "0307", "0308",
      "0309", "0320", "0321", "0322", "0323", "0324", "0325", "0326", "0327",
      "0328", "0329"), "Jazz"),
    (("0310", "0311", "0312", "0313", "0314", "0315", "0316", "0317", "0318",
      "0319"), "Zong"),
    (("0330", "0331", "0332", "0333", "0334", "0335", "0336", "0337", "0338",
      "0339"), "Ufone"),
    (("0340", "0341", "0342", "0343", "0344", "0345", "0346", "0347", "0348",
      "0349"), "Telenor"),
    (("0355",), "SCOM (AJK / Gilgit-Baltistan)"),
]

# public Android / GSM codes (open in the dialer, you press call yourself)
SECRET_CODES = [
    ("*#06#", "IMEI number dekhein"),
    ("*#*#4636#*#*", "Phone / battery / WiFi testing info"),
    ("*#07#", "SAR value (radiation level)"),
    ("*#21#", "Call forwarding check - koi aap ki calls aage to nahi bhej raha"),
    ("##002#", "Saari call forwarding band karein (security)"),
    ("*#0*#", "Samsung screen / speaker test (sirf Samsung)"),
]

LANG_WORDS = {"urdu": "ur-PK", "اردو": "ur-PK", "english": "en-IN",
              "angrezi": "en-IN", "hindi": "hi-IN", "farsi": "fa-IR", "persian": "fa-IR"}


def norm_number(text):
    digits = "".join(ch for ch in text if ch.isdigit())
    if digits.startswith("0092"):
        digits = "0" + digits[4:]
    elif digits.startswith("92") and len(digits) == 12:
        digits = "0" + digits[2:]
    elif len(digits) == 10 and digits.startswith("3"):
        digits = "0" + digits
    return digits


class AppPart11:

    # ================= 1) Gemini voice in server mode =================
    def _voice_key(self):
        """The phone's own Gemini key (server mode keeps the chat key on the server)."""
        try:
            from affi_part2 import AppPart2
            k = AppPart2.get_key(self) or ""
        except Exception:
            k = ""
        return k if (k.startswith("AIza") and len(k) > 30) else ""

    def _speak_now(self, text, queue_mode):
        key = self._voice_key()
        if not key or not hasattr(self, "_gv_worker") or not self._gv_on() \
                or not (text or "").strip():
            return super()._speak_now(text, queue_mode)
        if not hasattr(self, "_gv_queue"):
            self._gv_queue = []
            self._gv_lock = threading.Lock()
            self._gv_busy = False
            self._gv_player = None
        with self._gv_lock:
            if queue_mode == 0:
                self._gv_queue = []
                self._gv_stop_player()
            self._gv_queue.append(text)
            if not self._gv_busy:
                self._gv_busy = True
                threading.Thread(target=self._gv_worker, args=(key,), daemon=True).start()

    # ================= start: welcome + language fix =================
    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        # the old mic code switched to English by itself; go back to the user's choice
        try:
            want = self.settings.get("lang_fixed")
            if not want and not self.settings.get("p11_lang_done"):
                want = "ur-PK"
                self.settings["lang_fixed"] = want
            self.settings["p11_lang_done"] = True
            if want and self.settings.get("lang") != want:
                self.settings["lang"] = want
            self.save_settings()
        except Exception:
            pass
        if not self.settings.get("welcome_seen"):
            Clock.schedule_once(lambda dt: self.show_welcome(), 2.5)

    def show_welcome(self):
        self.settings["welcome_seen"] = True
        try:
            self.save_settings()
        except Exception:
            pass
        sheet = ModalView(size_hint=(0.9, 0.62), background_color=(0, 0, 0, 0.75),
                          background="")
        box = Card(orientation="vertical", radius=24, fill=SHEET,
                   padding=(dp(18), dp(16)), spacing=dp(10))
        box.add_widget(make_label(gradient_text("AFFI"), 34, TEXT, bold=True,
                                  halign="center", markup=True, height=48))
        box.add_widget(make_label("Built by %s" % BUILDER, 15, MUTED, halign="center",
                                  height=24))
        box.add_widget(make_label(WELCOME, 15, TEXT, halign="center"))
        ok = PillButton("Shuru karein", size_hint_y=None, height=dp(52))
        ok.bind(on_release=lambda *a: sheet.dismiss())
        box.add_widget(ok)
        sheet.add_widget(box)
        sheet.open()
        try:
            self.say("ShutUp mein khush aamdeed. Ye app %s ne banayi hai." % BUILDER)
        except Exception:
            pass

    def on_mic_error(self, code):
        # 12/13 = "language not available": keep the user's language, just try again
        if code in (12, 13):
            want = self.settings.get("lang_fixed") or self.settings.get("lang", "ur-PK")
            try:
                self.mic_state_lbl.text = "Mic zabaan load ho rahi hai..."
                self.heard_lbl.text = ("> mic ko %s nahi mili - Google app update karein, "
                                       "ya 'english' bolein" % want)
            except Exception:
                pass
            try:
                self.recognizer.destroy()
            except Exception:
                pass
            self.recognizer = None
            Clock.schedule_once(lambda dt: self.restart_listening(), 2.0)
            return
        return super().on_mic_error(code)

    def _set_lang(self, lang):
        self.settings["lang"] = lang
        self.settings["lang_fixed"] = lang
        self.save_settings()
        try:
            self.language_changed(lang)
        except Exception:
            pass
        names = {"ur-PK": "Urdu", "en-IN": "English", "hi-IN": "Hindi", "fa-IR": "Farsi"}
        self._t11("Mic ki zabaan: %s" % names.get(lang, lang),
                  "Theek hai, ab main %s sunungi." % names.get(lang, lang))

    # ================= commands =================
    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = (text or "").lower().strip()
        try:
            if self._p11_handle(t, raw):
                return
        except Exception as e:
            self._t11("Tool error: " + str(e)[:70], "Tool mein masla aaya.")
            return
        return super().run_command(text, original)

    def _t11(self, text, speak=None):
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

    def _p11_handle(self, t, raw):
        words = t.split()
        # --- Gemini voice key ---
        if t.startswith("voice key") or t.startswith("awaaz key") or t.startswith("gemini key"):
            key = "".join(raw.split()[2:]) if len(raw.split()) > 2 else ""
            if not key.startswith("AIza"):
                self._t11("Aise likhein: voice key AIza.....  (Gemini ki free key)")
                return True
            from affi_part2 import AppPart2
            AppPart2.save_key(self, key)
            self.settings["gemini_voice"] = True
            self._gv_off_until = 0
            self.save_settings()
            self._t11("Key save ho gayi. Ab Gemini wali natural awaaz.",
                      "Theek hai, ab main Gemini ki awaaz mein bolungi.")
            return True
        # --- mic language ---
        if len(words) <= 3 and any(w in LANG_WORDS for w in words) and \
                ("mic" in t or "zabaan" in t or "zaban" in t or "language" in t
                 or len(words) == 1):
            for w in words:
                if w in LANG_WORDS:
                    self._set_lang(LANG_WORDS[w])
                    return True
        # --- who built AFFI ---
        if any(w in t for w in ("kisne banaya", "kis ne banaya", "who made you",
                                "who built you", "kisne banai", "kis ne banai",
                                "تمہیں کس نے بنایا", "کس نے بنایا", "developer kaun")):
            self._t11("ShutUp ko %s ne banaya hai." % BUILDER,
                      "Mujhe %s ne banaya hai. Wohi mere developer hain." % BUILDER)
            return True
        if t in ("welcome", "about", "about affi", "affi ke baare mein"):
            self.show_welcome()
            return True
        # --- SIM & number ---
        if t in ("sim info", "sim details", "sim detail", "meri sim", "sim"):
            self.sim_info()
            return True
        if t.startswith("number info") or t.startswith("number check") \
                or t.startswith("ye number") or t.startswith("number "):
            num = norm_number(t)
            if len(num) >= 10:
                self.number_info(num)
                return True
        if t.startswith("whatsapp ") and len(norm_number(t)) >= 10:
            self.whatsapp_direct(norm_number(t))
            return True
        if t in ("packages", "package", "sim packages", "network packages", "bundles",
                 "package dikhao"):
            self.network_packages()
            return True
        if t in ("meri sims", "meri sim kitni", "sim owner", "sim owner details",
                 "cnic sims", "cnic par sims", "sims check", "meri sim check"):
            self.my_sims()
            return True
        if t in ("secret codes", "secret code", "hidden codes", "codes", "khufia codes"):
            self.secret_codes()
            return True
        return False

    # ================= SIM & phone =================
    def sim_info(self):
        if not ANDROID:
            self._t11("Ye sirf phone par chalta hai.")
            return
        tm = PythonActivity.mActivity.getSystemService("phone")
        lines = []
        try:
            lines.append("SIM company: %s" % (tm.getSimOperatorName() or "SIM nahi"))
            lines.append("Network: %s" % (tm.getNetworkOperatorName() or "-"))
            lines.append("Country: %s" % (tm.getSimCountryIso() or "-").upper())
            lines.append("Roaming: %s" % ("haan" if tm.isNetworkRoaming() else "nahi"))
        except Exception:
            pass
        try:
            lines.append("SIM slots: %d" % tm.getPhoneCount())
        except Exception:
            pass
        try:
            ss = tm.getSignalStrength()
            if ss is not None:
                lvl = ss.getLevel()
                lines.append("Signal: %s (%d/4)" % (["koi nahi", "kamzor", "theek", "acha",
                                                      "bohat acha"][max(0, min(4, lvl))], lvl))
        except Exception:
            pass
        msg = "\n".join(lines) or "SIM ki maloomat nahi mili."
        self._t11(msg, msg.split("\n")[0] + ". " + (lines[-1] if len(lines) > 1 else ""))

    def number_info(self, num):
        net = "Pata nahi (Pakistan ka mobile number nahi lagta)"
        for prefixes, name in PK_PREFIX:
            if num[:4] in prefixes:
                net = name
                break
        ok = len(num) == 11 and num.startswith("03")
        saved = ""
        try:
            for label, phone in (self.find_contact_list(num) or []):
                saved = label
                break
        except Exception:
            pass
        msg = ("Number: %s (+92 %s)\nNetwork (shuru wala): %s\nSahi number: %s%s\n"
               "Note: number doosri company pe port ho sakta hai."
               % (num, num[1:], net, "haan" if ok else "nahi - 11 digit hone chahiye",
                  ("\nAap ke contacts mein: " + saved) if saved else ""))
        self._t11(msg, "Ye %s ka number lagta hai." % net.split(" (")[0])

    def find_contact_list(self, num):
        """Is this number in the user's own contacts? -> [(name, number)]"""
        if not ANDROID:
            return []
        Phone = autoclass("android.provider.ContactsContract$CommonDataKinds$Phone")
        res = PythonActivity.mActivity.getContentResolver()
        cur = res.query(Phone.CONTENT_URI, None, None, None, None)
        out = []
        if cur is None:
            return out
        try:
            ni = cur.getColumnIndex("display_name")
            pi = cur.getColumnIndex("data1")
            tail = num[-10:]
            while cur.moveToNext():
                p = norm_number(cur.getString(pi) or "")
                if p[-10:] == tail:
                    out.append((cur.getString(ni), p))
                    break
        finally:
            cur.close()
        return out

    def whatsapp_direct(self, num):
        self.open_url("https://wa.me/92" + num[1:])
        self._t11("WhatsApp chat khol raha hoon (number save kiye baghair).")

    def network_packages(self):
        name = ""
        if ANDROID:
            try:
                name = PythonActivity.mActivity.getSystemService("phone").getSimOperatorName()
            except Exception:
                pass
        q = (name or "Jazz Zong Ufone Telenor") + " call sms internet packages"
        self.open_url("https://www.google.com/search?q=" + urllib.parse.quote(q))
        self._t11("%s ke packages Google par dikha raha hoon." % (name or "SIM"))

    def my_sims(self):
        """PTA's official check: how many SIMs are on YOUR CNIC (SMS to 668).
        The CNIC is only put in the SMS; AFFI does not save it."""
        def go(cnic):
            digits = "".join(ch for ch in cnic if ch.isdigit())
            if len(digits) != 13:
                self._t11("CNIC 13 digit ka hota hai, dobara likhein.")
                return
            if not ANDROID:
                return
            Uri = autoclass("android.net.Uri")
            it = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:668"))
            it.putExtra("sms_body", digits)
            self.start_intent(it)
            self._t11("SMS tayyar hai 668 par - Send dabayein. PTA jawab mein batayega "
                      "aap ke CNIC par kitni aur kaunsi company ki SIMs hain.",
                      "SMS tayyar hai, send dabayein.")
        sheet = ModalView(size_hint=(0.92, 0.5), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label("Meri SIMs (PTA 668)", 20, TEXT, bold=True, height=32))
        box.add_widget(make_label("Apna CNIC likhein (dash ke baghair). PTA ka official "
                                  "SMS 668 par jayega. Ya website: cnic.sims.pk",
                                  13, MUTED, height=54))
        ti = TextInput(hint_text="3520212345671", multiline=False, input_filter="int",
                       font_size=sp(18), size_hint_y=None, height=dp(48),
                       background_color=(0.02, 0.03, 0.06, 1),
                       foreground_color=TEXT, hint_text_color=MUTED)
        box.add_widget(ti)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        ok = PillButton("SMS bhejo")

        def do(*a):
            sheet.dismiss()
            go(ti.text)
        ok.bind(on_release=do)
        web = PillButton("Website")

        def do_web(*a):
            sheet.dismiss()
            self.open_url("https://cnic.sims.pk/")
        web.bind(on_release=do_web)
        close = PillButton("Close")
        close.bind(on_release=lambda *a: sheet.dismiss())
        row.add_widget(ok)
        row.add_widget(web)
        row.add_widget(close)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()

    def secret_codes(self):
        sheet = ModalView(size_hint=(0.95, 0.8), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label("Secret Codes", 22, TEXT, bold=True, height=34))
        box.add_widget(make_label("Tap karein - dialer khulega, call aap khud dabayein.",
                                  13, MUTED, height=28))
        sv = ScrollView()
        col = GridLayout(cols=1, spacing=dp(8), size_hint_y=None)
        col.bind(minimum_height=col.setter("height"))
        for code, desc in SECRET_CODES:
            b = PillButton("%s   %s" % (code, desc), size_hint_y=None, height=dp(64))
            b.bind(on_release=lambda _b, c=code: self._dial(c))
            col.add_widget(b)
        sv.add_widget(col)
        box.add_widget(sv)
        close = PillButton("Close", size_hint_y=None, height=dp(50))
        close.bind(on_release=lambda *a: sheet.dismiss())
        box.add_widget(close)
        sheet.add_widget(box)
        sheet.open()

    def _dial(self, code):
        if not ANDROID:
            return
        Uri = autoclass("android.net.Uri")
        self.start_intent(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + Uri.encode(code))))

    def _detach(self):
        try:
            from jnius import detach
            detach()
        except Exception:
            pass
