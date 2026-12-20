# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: MIC BUTTON IN THE NOTIFICATION BAR
# From any app: pull down the notification bar -> tap "Bolo" under AFFI
# -> AFFI comes to the front and starts listening at once.
# (Android does not let a normal app keep the mic open while you are inside
#  other apps, so this one-tap button is the safe way.)
# Also: Gemini voice key box ("voice key"), and
# ACCESSIBILITY - AFFI presses buttons and types inside other apps:
#   "accessibility"                 -> opens the page to turn AFFI on
#   "termux kholo aur likho ls"     -> opens Termux, types ls, presses Enter
#   "chrome mein likho cricket"     -> same, any app
#   "whatsapp kholo aur Ali dabao"  -> opens WhatsApp, taps "Ali"
#   "back", "recent apps", "notifications", "screenshot lo", "screen lock"
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import time

MIC_EXTRA = "affi_mic"

GLOBAL_WORDS = {
    "back": "back", "peeche": "back", "wapas": "back", "peechay": "back",
    "recent apps": "recents", "recents": "recents", "recent": "recents",
    "notifications": "notifications", "notification": "notifications",
    "quick settings": "quicksettings", "screenshot": "screenshot",
    "screenshot lo": "screenshot", "screen shot": "screenshot",
    "screen lock": "lock", "lock karo": "lock", "phone lock": "lock",
    "scroll down": "scrolldown", "neeche karo": "scrolldown",
    "scroll up": "scrollup", "upar karo": "scrollup",
}
TYPE_RE = [
    re.compile(r"^(.+?)\s+(?:kholo|khol do|open karo|open)\s+(?:aur|phir|and|then)\s+"
               r"(?:likho|type karo|type|likh do)\s+(.+)$", re.I | re.S),
    re.compile(r"^(.+?)\s+(?:mein|me|main|par|pe)\s+(?:likho|type karo|type|likh do)\s+(.+)$",
               re.I | re.S),
]
CLICK_RE = re.compile(r"^(.+?)\s+(?:kholo|khol do|open karo|open)\s+(?:aur|phir|and|then)\s+"
                      r"(.+?)\s+(?:dabao|daba do|click karo|click|press karo|press|par click karo)$",
                      re.I | re.S)

# ---- open ANY app when the mic gives Urdu script ("کیلکولیٹر کھولو") ----
# Urdu and English names are turned into a consonant "skeleton" and compared,
# so کیلکولیٹر == calculator, ٹرمکس == termux, انسٹاگرام == instagram.
_LAT = {"c": "k", "k": "k", "q": "k", "g": "g", "s": "s", "z": "s", "x": "ks", "t": "t",
        "d": "d", "p": "p", "b": "b", "f": "f", "m": "m", "n": "n", "l": "l", "r": "r",
        "j": "j"}
_UR = {"ک": "k", "ق": "k", "گ": "g", "س": "s", "ص": "s", "ث": "s", "ز": "s", "ذ": "s",
       "ض": "s", "ظ": "s", "ت": "t", "ٹ": "t", "ط": "t", "د": "d", "ڈ": "d", "پ": "p",
       "ب": "b", "ف": "f", "م": "m", "ن": "n", "ں": "n", "ل": "l", "ر": "r", "ڑ": "r",
       "ج": "j", "چ": "ch", "ش": "sh", "خ": "k", "غ": "g"}
_UR_VERBS = ("کھول دو", "کھولیں", "کھولو", "کھول", "اوپن کرو", "اوپن کریں", "اوپن",
             "چلا دو", "چلاؤ", "ایپلیکیشن", "ایپ", "کو", "ذرا", "پلیز", "میری", "میرا",
             "کر دو", "کرو", "دو")


def name_skeleton(text):
    s = text.lower().replace("chr", "kr").replace("ph", "f").replace("sh", "\x01") \
        .replace("ch", "\x02")
    out = ""
    for ch in s:
        if ch == "\x01":
            out += "sh"
        elif ch == "\x02":
            out += "ch"
        else:
            out += _LAT.get(ch, _UR.get(ch, ""))
    res = ""
    for ch in out:
        if not res or res[-1] != ch:
            res += ch
    return res


def urdu_open_name(text):
    """'کیلکولیٹر کھولو' -> 'کیلکولیٹر' ; None if it is not an open-app command."""
    if not any("\u0600" <= c <= "\u06ff" for c in text):
        return None
    if not any(v in text for v in ("کھول", "اوپن", "چلا")):
        return None
    name = " " + text + " "
    for v in _UR_VERBS:
        name = name.replace(" " + v + " ", " ")
    name = " ".join(name.split())
    return name if 1 <= len(name.split()) <= 3 else None


try:
    import affi_part8 as _p8
    _p8.URDU_WORDS.extend([("لکھو", "likho"), ("لکھ دو", "likho"), ("اور", "aur"),
                           ("پھر", "phir"), ("میں", "mein"), ("دباؤ", "dabao"),
                           ("دبا دو", "dabao"), ("پیچھے", "back"), ("واپس", "back"),
                           ("اسکرین شاٹ", "screenshot"), ("نوٹیفیکیشن", "notifications")])
except Exception:
    pass


class AppPart15:

    # ---------- Gemini voice key: easy paste box ----------
    # Type just "voice key" (or "key") -> a box opens -> Paste -> Save
    def run_command(self, text, original=None):
        t = (text or "").lower().strip()
        raw = (original or text or "").strip()
        if t.startswith("voice key") or t.startswith("awaaz key") or t.startswith("gemini key") \
                or t in ("key", "voice", "awaaz"):
            parts = raw.split()
            key = "".join(parts[2:]) if len(parts) > 2 else ""
            if len(key) >= 30:
                self._p15_save_key(key)
            else:
                self._p15_key_box()
            return
        try:
            if self._open_by_sound(raw):
                return
        except Exception as e:
            write_crash("urdu open: " + str(e))
        try:
            if self._acc_handle(t, raw):
                return
        except Exception as e:
            self.heard_lbl.text = "> accessibility error: " + str(e)[:60]
            return
        return super().run_command(text, original)

    def _open_by_sound(self, raw):
        name = urdu_open_name(raw)
        if not name or not ANDROID:
            return False
        want = name_skeleton(name)
        if len(want) < 2:
            return False
        if not self.app_list:
            self.app_list = self.load_apps()
        import difflib
        best, score = None, 0.0
        for label, pkg in (self.app_list or {}).items():
            sk = name_skeleton(label)
            if not sk:
                continue
            r = difflib.SequenceMatcher(None, want, sk).ratio()
            if len(want) >= 3 and (want in sk or sk in want):
                r = max(r, 0.85)
            if r > score:
                best, score = (label, pkg), r
        if best and score >= 0.8:
            self.heard_lbl.text = "> %s khol rahi hoon" % best[0]
            self.open_app(best[0], best[1])
            return True
        return False

    # ---------- accessibility: work inside other apps ----------
    def _acc(self):
        if not ANDROID:
            return None
        try:
            return autoclass("org.affi.access.AffiAccess")
        except Exception:
            return None

    def _acc_ready(self):
        A = self._acc()
        if A is None:
            self.heard_lbl.text = "> Accessibility wala hissa is APK mein nahi hai."
            return None
        if not A.isOn():
            self.heard_lbl.text = ("> Pehle AFFI ko Accessibility mein On karein - "
                                   "likhein: accessibility")
            self.say("Pehle Accessibility mein AFFI ko on karein.")
            return None
        return A

    def _acc_handle(self, t, raw):
        if t in ("accessibility", "access on", "accessibility on", "permission do",
                 "accessibility kholo", "accessibility settings"):
            if ANDROID:
                self.start_intent(Intent("android.settings.ACCESSIBILITY_SETTINGS"))
            self.heard_lbl.text = ("> Accessibility mein 'AFFI' chunein aur On karein. "
                                   "Band ho to pehle App info > 3 dots > Allow restricted settings.")
            self.say("Accessibility mein AFFI ko on kar dein.")
            return True
        if t in GLOBAL_WORDS and len(t.split()) <= 3:
            A = self._acc_ready()
            if A:
                A.run("wait:500\n" + GLOBAL_WORDS[t])
                self.heard_lbl.text = "> theek hai: " + t
            return True
        for rx in TYPE_RE:
            m = rx.match(raw)
            if m:
                app, words = m.group(1).strip(), m.group(2).strip()
                return self._acc_open_then(app, ["wait:2500", "type:" + words, "wait:400", "enter"],
                                           "%s mein likh rahi hoon: %s" % (app, words))
        m = CLICK_RE.match(raw)
        if m:
            app, target = m.group(1).strip(), m.group(2).strip()
            return self._acc_open_then(app, ["wait:2500", "click:" + target],
                                       "%s khol ke %s daba rahi hoon" % (app, target))
        return False

    def _acc_open_then(self, app, steps, msg):
        A = self._acc_ready()
        if not A:
            return True
        name = app.lower().replace(" app", "").strip()
        opened = False
        try:
            opened = self.open_any_app(name)
        except Exception:
            opened = False
        if not opened:
            for label, pkg in APPS.items():
                if label in name:
                    self.open_app(label, pkg)
                    opened = True
                    break
        if not opened:
            self.heard_lbl.text = "> '%s' app nahi mili." % app
            return True
        A.run("\n".join(steps))
        self.heard_lbl.text = "> " + msg
        return True

    def _voice_key(self):
        try:
            from affi_part2 import AppPart2
            k = (AppPart2.get_key(self) or "").strip()
        except Exception:
            k = ""
        return k if (len(k) >= 30 and " " not in k and k != "server") else ""

    def _p15_save_key(self, key):
        key = "".join(key.split()).strip("\"'")
        try:
            from affi_part2 import AppPart2
            AppPart2.save_key(self, key)
        except Exception as e:
            self.heard_lbl.text = "> key save nahi hui: " + str(e)[:50]
            return
        self.settings["gemini_voice"] = True
        self._gv_off_until = 0
        self.save_settings()
        self.heard_lbl.text = "> Key save ho gayi (%s...%s). Ab Gemini wali awaaz." % (key[:4], key[-4:])
        self.say("Theek hai, ab main Gemini ki awaaz mein bolungi.")

    def _p15_key_box(self):
        sheet = ModalView(size_hint=(0.92, 0.45), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label("Gemini awaaz ki key", 19, TEXT, bold=True, height=30))
        box.add_widget(make_label("Key copy karein, phir Paste dabayein, phir Save.",
                                  13, MUTED, height=26))
        ti = TextInput(hint_text="AIza...", multiline=False, font_size=sp(15),
                       size_hint_y=None, height=dp(48),
                       background_color=(0.02, 0.03, 0.06, 1),
                       foreground_color=TEXT, hint_text_color=MUTED)
        box.add_widget(ti)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        paste = PillButton("Paste")
        paste.bind(on_release=lambda *a: setattr(ti, "text", (Clipboard.paste() or "").strip()))
        save = PillButton("Save")

        def do_save(*a):
            k = "".join(ti.text.split())
            if len(k) < 30:
                ti.text = ""
                ti.hint_text = "Ye key poori nahi - dobara paste karein"
                return
            sheet.dismiss()
            self._p15_save_key(k)
        save.bind(on_release=do_save)
        close = PillButton("Close")
        close.bind(on_release=lambda *a: sheet.dismiss())
        row.add_widget(paste)
        row.add_widget(save)
        row.add_widget(close)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()

    # ---------- the notification with a "Bolo" button ----------
    def affi_notification(self):
        if not ANDROID:
            return
        try:
            ctx = PythonActivity.mActivity
            sdk = autoclass("android.os.Build$VERSION").SDK_INT
            if sdk >= 33:
                try:
                    from android.permissions import request_permissions
                    request_permissions(["android.permission.POST_NOTIFICATIONS"])
                except Exception:
                    pass
            nm = ctx.getSystemService("notification")
            PendingIntent = autoclass("android.app.PendingIntent")
            Builder = autoclass("android.app.Notification$Builder")
            if sdk >= 26:
                ch = autoclass("android.app.NotificationChannel")("affi_bolo", "AFFI Bolo", 3)
                ch.setSound(None, None)
                nm.createNotificationChannel(ch)
                b = Builder(ctx, "affi_bolo")
                b.setOnlyAlertOnce(True)
            else:
                b = Builder(ctx)
            icon = ctx.getApplicationInfo().icon
            b.setSmallIcon(icon)
            b.setContentTitle("AFFI tayyar hai")
            b.setContentText("Bolo dabao aur baat karo")
            b.setOngoing(True)
            pm = ctx.getPackageManager()
            flags = 0x04000000 | 0x08000000            # IMMUTABLE | UPDATE_CURRENT

            # tap on the notification: just open AFFI
            it = pm.getLaunchIntentForPackage(ctx.getPackageName())
            it.addFlags(0x20000000 | 0x00020000)       # SINGLE_TOP | REORDER_TO_FRONT
            b.setContentIntent(PendingIntent.getActivity(ctx, 0, it, flags))

            # "Bolo" button: open AFFI and start the mic
            it2 = pm.getLaunchIntentForPackage(ctx.getPackageName())
            it2.addFlags(0x20000000 | 0x00020000)
            it2.putExtra(MIC_EXTRA, True)
            pi2 = PendingIntent.getActivity(ctx, 77, it2, flags)
            act = autoclass("android.app.Notification$Action$Builder")(
                icon, autoclass("java.lang.String")("Bolo"), pi2).build()
            b.addAction(act)
            nm.notify(7, b.build())
            if not nm.areNotificationsEnabled():
                self._p15_ask_notif()
        except Exception as e:
            write_crash("notification mic: " + str(e))
            try:
                return super().affi_notification()
            except Exception:
                pass

    def _p15_ask_notif(self):
        """Notifications are off for AFFI: open the page to turn them on (once)."""
        if self.settings.get("p15_notif_asked"):
            try:
                self.heard_lbl.text = "> Notification band hai: Settings > Apps > AFFI > Notifications On"
            except Exception:
                pass
            return
        self.settings["p15_notif_asked"] = True
        self.save_settings()
        try:
            it = Intent("android.settings.APP_NOTIFICATION_SETTINGS")
            it.putExtra("android.provider.extra.APP_PACKAGE",
                        PythonActivity.mActivity.getPackageName())
            it.addFlags(0x10000000)
            PythonActivity.mActivity.startActivity(it)
            self.say("AFFI ke notification on kar dein, taa ke Bolo button aaye.")
        except Exception:
            pass

    def on_resume(self):
        try:
            super().on_resume()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self.affi_notification(), 1.5)

    # ---------- the same steady Gemini voice every time ----------
    def _gv_on(self):
        if time.time() < getattr(self, "_gv_rest_until", 0):
            return False
        return super()._gv_on()

    def _gv_fetch(self, key, text):
        # no style words in front: some Gemini voice models read them out loud
        try:
            return super()._gv_fetch(key, text)
        except Exception:
            # free Gemini voice limit is over: use the phone voice for 3 hours,
            # so the voice does not keep switching back and forth
            self._gv_rest_until = time.time() + 3 * 3600
            raise

    # ---------- when AFFI is opened by the "Bolo" button ----------
    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        if not ANDROID:
            return
        try:
            from android import activity
            activity.bind(on_new_intent=self._p15_new_intent)
        except Exception:
            pass
        try:                                   # AFFI was closed and the button opened it
            self._p15_new_intent(PythonActivity.mActivity.getIntent())
        except Exception:
            pass

    def _p15_new_intent(self, intent):
        try:
            if intent is not None and intent.getBooleanExtra(MIC_EXTRA, False):
                intent.removeExtra(MIC_EXTRA)
                Clock.schedule_once(lambda dt: self._p15_mic_now(), 0.8)
        except Exception:
            pass

    def _p15_mic_now(self):
        try:
            if not self.listening_on:
                self.listening_on = True
                try:
                    self.mic_btn.set_active(True)
                except Exception:
                    pass
            self.mic_state_lbl.text = "Boliye, sun rahi hoon..."
            self.stop_listening()
            Clock.schedule_once(lambda dt: self.start_listening(), 0.6)
        except Exception as e:
            write_crash("notification mic start: " + str(e))
            
