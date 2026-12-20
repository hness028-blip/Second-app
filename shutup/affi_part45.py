# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: HIDDEN OWNER MODE
#   - On other people's phones the owner features (links, admin pages, PIN) do not
#     exist at all: "mere links", "admin page kholo" etc. just go to the normal AI,
#     no PIN box, no button, nothing that shows there is more.
#   - Only the owner can switch it on, once per phone: type or say the secret words
#     "shutup owner" -> a password box -> he types his ShutUp ADMIN password
#     (the one for affi.hness028.workers.dev/admin). The app checks it with the
#     server; only if the server says OK is owner mode switched on for this phone.
#   - "owner mode band" -> switches it off again on this phone.
import threading

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.uix.modalview import ModalView
from kivy.uix.textinput import TextInput

from affi_part44 import AppPart44

SECRET_WORDS = ("shutup owner", "shut up owner", "shutupowner")


class AppPart45:

    def is_owner(self):
        return bool(self.settings.get("owner_ok"))

    def _p45_check(self, password, done):
        """Ask the affi server if this is the admin password. done(ok, reason)."""
        def run():
            tries = [password]
            if password[:1].isalpha():      # phone keyboards often capitalise the first letter
                tries.append(password[:1].swapcase() + password[1:])
            reason = ""
            import urllib.parse
            for p in tries:
                # 1) the ShutUp download server (secret ADMIN_PASS) - always has /owner
                try:
                    from affi_part43 import DL_SERVER, _get
                    if _get(DL_SERVER + "/owner?pass=" + urllib.parse.quote(p), timeout=15) == "ok":
                        Clock.schedule_once(lambda dt: done(True, ""))
                        return
                    reason = "ghalat password"
                except Exception as e:
                    reason = "download server: " + str(e)[:80]
                # 2) the old control server, if it has an admin api
                try:
                    r = self._server_post("/admin/api", {"pass": p, "action": "list"}, timeout=15)
                    code = getattr(r, "status", None) or r.getcode()
                    if code == 200:
                        Clock.schedule_once(lambda dt: done(True, ""))
                        return
                except Exception:
                    pass
            Clock.schedule_once(lambda dt: done(False, reason))
        threading.Thread(target=run, daemon=True).start()

    def _p45_activate(self):
        sheet = ModalView(size_hint=(0.9, None), height=dp(270), background_color=(0, 0, 0, 0.7),
                          background="", auto_dismiss=True)
        box = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
        box.add_widget(make_label("Password", 18, TEXT, bold=True, halign="center"))
        pw = TextInput(hint_text="", password=True, multiline=False, font_size=sp(20),
                       size_hint_y=None, height=dp(52), halign="center")
        box.add_widget(pw)
        msg = make_label("", 13, (1, 0.5, 0.5, 1), halign="center", height=24)
        box.add_widget(msg)
        ok = PillButton("OK", size_hint_y=None, height=dp(48))
        box.add_widget(ok)
        sheet.add_widget(box)

        def result(good, reason=""):
            if good:
                self.settings["owner_ok"] = True
                self.save_settings()
                sheet.dismiss()
                self.say("Owner mode on.")
                self._p44_unlock(self.owner_links_screen)
            else:
                low = (reason or "").lower()
                if "401" in low or "403" in low or "pass" in low or "wrong" in low:
                    msg.text = "Password ghalat hai"
                elif not reason:
                    msg.text = "Nahi hua"
                else:
                    msg.text = "Server: " + reason[:60]
                pw.text = ""
                ok.disabled = False

        def go(*a):
            p = (pw.text or "").strip()
            if not p:
                return
            ok.disabled = True
            msg.text = "..."
            self._p45_check(p, result)
        ok.bind(on_release=go)
        pw.bind(on_text_validate=go)
        sheet.open()

    def run_command(self, text, original=None):
        t = (text or "").lower().strip(" .!?،")
        if t in SECRET_WORDS:
            if self.is_owner():
                return self._p44_unlock(self.owner_links_screen)
            return self._p45_activate()
        if t in ("owner mode band", "owner mode off") and self.is_owner():
            self.settings["owner_ok"] = False
            self._p44_ok = False
            self.save_settings()
            self.say("Owner mode band.")
            return
        if self.is_owner():
            return super().run_command(text, original)
        # not the owner: skip the owner part completely, as if it was never there
        return super(AppPart44, self).run_command(text, original)
