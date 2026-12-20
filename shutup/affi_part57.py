# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: APP LOCK (needs ShutUp Accessibility on)
#   "saari apps lock kar do"        -> every app gets a PIN screen (PIN is set the first time)
#   "whatsapp lock karo"            -> lock one app
#   "whatsapp unlock karo"          -> PIN needed, then that app is not locked any more
#   "app lock band karo"            -> PIN needed, all locks removed
#   "locked apps batao"             -> which apps are locked
#   "app lock pin badlo"            -> old PIN, then a new PIN
#   An unlocked app stays open 5 minutes or until the screen turns off.
#   ShutUp, phone/dialer, emergency, Settings, home screen and keyboard are never locked.
import re

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.clock import Clock
from kivy.uix.modalview import ModalView
from kivy.uix.textinput import TextInput

NOT_APPS = ("phone", "mobile", "screen", "fon", "phon", "display")
ALL_RE = re.compile(r"\b(saari|sari|saare|sare|sab|sabhi|tamam|all)\b.*\b(apps?|application|applications|aps)\b.*\block\b")
OFF_RE = re.compile(r"^(app lock|applock|apps lock|lock)\s*(band|off|khatam|hatao|hata do|band karo|band kar do)$|"
                    r"\b(saari|sari|sab|all)\b.*\b(apps?|applications?)\b.*\bunlock\b")
ONE_LOCK = re.compile(r"^(?:yeh |ye )?(.+?) (?:ko )?(?:lock|lok) (?:karo|kar do|kardo|kr do|lagao|laga do)$")
ONE_UNLOCK = re.compile(r"^(.+?) (?:ko )?(?:unlock|anlock) (?:karo|kar do|kardo|kr do)$|^(.+?) ka lock (?:hatao|hata do|khol do|kholo)$")


class AppPart57:

    def _p57_cls(self):
        return autoclass("org.affi.access.AffiLock")

    def _p57_ctx(self):
        return autoclass("org.kivy.android.PythonActivity").mActivity

    def _p57_access_ok(self):
        try:
            return bool(autoclass("org.affi.access.AffiAccess").isOn())
        except Exception:
            return False

    def _p57_need_access(self):
        if self._p57_access_ok():
            return True
        self.say("App lock ke liye ShutUp ki Accessibility on karni hogi. Settings khol rahi hoon, "
                 "wahan ShutUp ko on kar dein, phir dobara bolein.")
        try:
            Intent = autoclass("android.content.Intent")
            it = Intent("android.settings.ACCESSIBILITY_SETTINGS")
            it.addFlags(0x10000000)
            self._p57_ctx().startActivity(it)
        except Exception:
            pass
        return False

    # ------------------------------------------------------------------ PIN box
    def _p57_pin_box(self, title, done, confirm=False):
        """Ask for a PIN on screen (never by voice). done(pin) is called with the PIN."""
        sheet = ModalView(size_hint=(0.9, None), height=dp(300 if confirm else 250),
                          background_color=(0, 0, 0, 0.75), background="", auto_dismiss=True)
        box = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
        box.add_widget(make_label(title, 17, TEXT, bold=True, halign="center"))
        p1 = TextInput(hint_text="PIN (4-8 number)", password=True, multiline=False, input_filter="int",
                       font_size=sp(20), size_hint_y=None, height=dp(50), halign="center")
        box.add_widget(p1)
        p2 = None
        if confirm:
            p2 = TextInput(hint_text="PIN dobara", password=True, multiline=False, input_filter="int",
                           font_size=sp(20), size_hint_y=None, height=dp(50), halign="center")
            box.add_widget(p2)
        msg = make_label("", 13, (1, 0.5, 0.5, 1), halign="center", height=22)
        box.add_widget(msg)
        ok = PillButton("OK", size_hint_y=None, height=dp(46))
        box.add_widget(ok)
        sheet.add_widget(box)

        def go(*a):
            pin = (p1.text or "").strip()
            if not (4 <= len(pin) <= 8) or not pin.isdigit():
                msg.text = "4 se 8 number ka PIN"
                return
            if p2 is not None and (p2.text or "").strip() != pin:
                msg.text = "Dono PIN ek jaise nahi"
                return
            sheet.dismiss()
            done(pin)
        ok.bind(on_release=go)
        p1.bind(on_text_validate=go)
        sheet.open()

    def _p57_with_pin(self, then):
        """Run then() after the right PIN (or after setting a new PIN the first time)."""
        L, ctx = self._p57_cls(), self._p57_ctx()
        if not L.hasPin(ctx):
            def made(pin):
                L.setPin(ctx, pin)
                self.say("PIN set ho gaya. Isse yaad rakhein.")
                then()
            self._p57_pin_box("App lock ka naya PIN banayein", made, confirm=True)
            return

        def check(pin):
            if L.checkPin(ctx, pin):
                then()
            else:
                self.say("PIN ghalat hai.")
        self._p57_pin_box("ShutUp app lock PIN", check)

    # ------------------------------------------------------------------ actions
    def _p57_apps(self):
        try:
            if not getattr(self, "app_list", None):
                self.app_list = self.load_apps()
        except Exception:
            pass
        return dict(getattr(self, "app_list", None) or {})

    def _p57_lock_all(self):
        if not self._p57_need_access():
            return
        L, ctx = self._p57_cls(), self._p57_ctx()

        def go():
            pkgs = [p for p in self._p57_apps().values() if p and not bool(L.exempt(ctx, p))]
            n = L.lock(ctx, ",".join(pkgs))
            self.say("%d apps lock kar di hain. Kholne pe PIN maangegi. "
                     "Phone, Settings aur ShutUp lock nahi hote." % n)
        if L.hasPin(ctx):
            go()
        else:
            self._p57_with_pin(go)

    def _p57_lock_one(self, name):
        if not self._p57_need_access():
            return True
        hit = self._p54_find_app(name) if hasattr(self, "_p54_find_app") else None
        if not hit:
            self.say("%s naam ki app nahi mili." % name)
            return True
        label, pkg = hit
        L, ctx = self._p57_cls(), self._p57_ctx()
        if bool(L.exempt(ctx, pkg)):
            self.say("%s ko lock nahi kar sakti, ye zaroori app hai." % label)
            return True

        def go():
            L.lock(ctx, pkg)
            self.say("%s lock kar di." % label)
        if L.hasPin(ctx):
            go()
        else:
            self._p57_with_pin(go)
        return True

    def _p57_unlock_one(self, name):
        hit = self._p54_find_app(name) if hasattr(self, "_p54_find_app") else None
        if not hit:
            self.say("%s naam ki app nahi mili." % name)
            return True
        label, pkg = hit
        L, ctx = self._p57_cls(), self._p57_ctx()
        if pkg not in str(L.lockedCsv(ctx)).split(","):
            self.say("%s pehle se lock nahi hai." % label)
            return True

        def go():
            L.unlock(ctx, pkg)
            self.say("%s ka lock hata diya." % label)
        self._p57_with_pin(go)
        return True

    def _p57_off(self):
        L, ctx = self._p57_cls(), self._p57_ctx()
        if not str(L.lockedCsv(ctx)):
            self.say("Koi app lock nahi hai.")
            return

        def go():
            L.clearAll(ctx)
            self.say("App lock band kar diya. Ab koi app lock nahi.")
        self._p57_with_pin(go)

    def _p57_list(self):
        L, ctx = self._p57_cls(), self._p57_ctx()
        pkgs = [p for p in str(L.lockedCsv(ctx)).split(",") if p]
        if not pkgs:
            self.say("Koi app lock nahi hai.")
            return
        names = {v: k for k, v in self._p57_apps().items()}
        shown = [names.get(p, p.split(".")[-1]) for p in pkgs]
        more = " aur %d aur" % (len(shown) - 12) if len(shown) > 12 else ""
        self.say("%d apps lock hain: %s%s." % (len(shown), ", ".join(shown[:12]), more))

    def _p57_change_pin(self):
        L, ctx = self._p57_cls(), self._p57_ctx()

        def new():
            def made(pin):
                L.setPin(ctx, pin)
                self.say("Naya PIN set ho gaya.")
            Clock.schedule_once(lambda dt: self._p57_pin_box("Naya PIN", made, confirm=True), 0.3)
        self._p57_with_pin(new)

    # ------------------------------------------------------------------ commands
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            done = self._p57_cmd(t)
        except Exception as e:
            try:
                self.heard_lbl.text = "> app lock error: " + str(e)[:80]
            except Exception:
                pass
            done = False
        if done:
            return None
        return super().run_command(text, original)

    def _p57_cmd(self, t):
        if not t or "lock" not in t and "lok" not in t:
            return False
        if t in ("locked apps batao", "lock apps batao", "kaun si apps lock hain", "kon si apps lock hain",
                 "lock wali apps batao", "locked apps"):
            self._p57_list()
            return True
        if re.search(r"\b(app lock|applock)\b.*\b(pin|code)\b.*\b(badlo|change|badal do)\b", t):
            self._p57_change_pin()
            return True
        if OFF_RE.search(t):
            self._p57_off()
            return True
        if ALL_RE.search(t):
            self._p57_lock_all()
            return True
        m = ONE_UNLOCK.match(t)
        if m:
            name = (m.group(1) or m.group(2) or "").strip()
            if name and name not in NOT_APPS:
                return self._p57_unlock_one(name)
        m = ONE_LOCK.match(t)
        if m:
            name = m.group(1).strip()
            if name and name not in NOT_APPS and not name.startswith(("phone", "screen", "mobile")):
                return self._p57_lock_one(name)
        return False
