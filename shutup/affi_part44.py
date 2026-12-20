# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: OWNER LINKS (only for the owner, locked with his own PIN)
#   - "mere links" / "links do" / "owner links"  -> PIN -> list of all his links with
#     Open, Copy and Share buttons.
#   - "<name> ka link do" e.g. "api key ka link do", "admin page ka link do"
#        -> PIN -> that link with Open / Copy / Share.
#   - "<name> kholo" e.g. "admin page kholo", "voice chat admin kholo", "agora kholo"
#        -> PIN -> opens it in the browser (he types the admin password there).
#   - "link save karo <name> <url>" -> adds his own link.   "link hatao <name>" -> removes.
#   - First time he is asked to set a NEW PIN (4+ digits). It is kept only on his phone
#     (as a hash). Other people's phones have no links saved and no PIN.
#     "links pin badlo" -> change the PIN.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import hashlib
import re

from kivy.core.clipboard import Clipboard
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.textinput import TextInput

DEFAULT_LINKS = [
    # ---- SHUTUP ----
    ("SHUTUP - download page", "https://shutup.hness028.workers.dev"),
    ("SHUTUP - plans panel", "https://shutup.hness028.workers.dev/panel"),
    ("SHUTUP - admin page", "https://affi.hness028.workers.dev/admin"),
    ("SHUTUP - GitHub", "https://github.com/hness028-blip/affi"),
    ("SHUTUP - Gemini API key page", "https://aistudio.google.com/apikey"),
    # ---- SECOND (voice + live app) ----
    ("SECOND - download page", "https://shutup.hness028.workers.dev/second"),
    ("SECOND - direct APK", "https://shutup.hness028.workers.dev/second/apk"),
    ("SECOND - APK old phones", "https://shutup.hness028.workers.dev/second/old"),
    ("SECOND - GitHub", "https://github.com/hness028-blip/Second-"),
    ("SECOND - GitHub builds", "https://github.com/hness028-blip/Second-/releases"),
    ("SECOND - Firebase", "https://console.firebase.google.com/project/second-641ea"),
    ("SECOND - Firebase login methods", "https://console.firebase.google.com/project/second-641ea/authentication/providers"),
    ("SECOND - AI server", "https://second-ai.hness028.workers.dev"),
    # ---- VIBE WORLD (voice chat app) ----
    ("VIBE WORLD - admin page", "https://voicechat.hness028.workers.dev/admin"),
    ("VIBE WORLD - download page", "https://shutup.hness028.workers.dev/vibe"),
    ("VIBE WORLD - direct APK", "https://shutup.hness028.workers.dev/vibe/apk"),
    ("VIBE WORLD - GitHub", "https://github.com/hness028-blip/Voice-chat-app"),
    # ---- SERVERS / ACCOUNTS ----
    ("SERVERS - Cloudflare dashboard", "https://dash.cloudflare.com"),
    ("SERVERS - Cloudflare workers", "https://dash.cloudflare.com/?to=/:account/workers-and-pages"),
    ("SERVERS - GitHub new token", "https://github.com/settings/personal-access-tokens/new"),
    ("SERVERS - GitHub tokens", "https://github.com/settings/personal-access-tokens"),
    ("SERVERS - Agora console", "https://console.agora.io"),
    ("SERVERS - Google Play Console", "https://play.google.com/console"),
    ("SERVERS - Facebook developers", "https://developers.facebook.com/apps"),
    ("SERVERS - Shutup worker settings", "https://dash.cloudflare.com/?to=/:account/workers/services/view/shutup/production/settings"),
    # ---- CODES (not secret: IDs to copy; passwords and tokens are never kept here) ----
    ("CODES - Owner ID (both apps)", "143"),
    ("CODES - Agora App ID", "c9f3ba0fb7904dbc95249f297f237b20"),
    ("CODES - Second Firebase project", "second-641ea"),
    ("CODES - Second app package", "com.shutup.second"),
    ("CODES - Google web client ID", "101628795280-c3n07mvhajpsn6la7e73sijurqngk50p.apps.googleusercontent.com"),
    ("CODES - App signing SHA1", "5B:F6:5F:0D:4F:7C:D5:B1:C7:07:1E:85:BE:08:A2:BB:B8:CC:89:45"),
    ("CODES - Cloudflare secret names", "shutup: GH_TOKEN, SECOND_TOKEN, GEMINI_KEY, ADMIN_PASS | voicechat: ADMIN_PASS, AGORA_CERT | second-ai: CLAUDE_KEY, OWNER_PASS"),
]
# spoken words -> which link
ALIASES = [
    (("api", "key", "aistudio", "ai studio", "چابی", "کی"), "SHUTUP - Gemini API key page"),
    (("token",), "SERVERS - GitHub new token"),
    (("firebase",), "SECOND - Firebase"),
    (("second download", "second ka link", "second app"), "SECOND - download page"),
    (("vibe world", "vibe", "voice chat admin", "voicechat admin", "chat admin", "voice chat server"), "VIBE WORLD - admin page"),
    (("plan", "panel", "features"), "SHUTUP - plans panel"),
    (("download", "share", "app ka link"), "SHUTUP - download page"),
    (("admin", "server", "control"), "SHUTUP - admin page"),
    (("agora", "اگورا", "अगोरा"), "SERVERS - Agora console"),
    (("cloudflare", "worker"), "SERVERS - Cloudflare dashboard"),
    (("voice chat github",), "VIBE WORLD - GitHub"),
    (("voice chat download", "voice chat app"), "VIBE WORLD - download page"),
    (("github",), "SHUTUP - GitHub"),
    (("play store", "play console", "playstore"), "SERVERS - Google Play Console"),
]
LIST_WORDS = ("mere links", "meray links", "links do", "owner links", "saare links", "sare links",
              "all links", "links dikhao", "میرے لنکس", "मेरे लिंक")


def _h(pin):
    return hashlib.sha256(("affi-owner-" + pin).encode()).hexdigest()


class AppPart44:

    # ------------------------------------------------------------ data
    def _p44_links(self):
        own = self.settings.get("owner_links") or []
        names = {n for n, u in own}
        return [(n, u) for n, u in DEFAULT_LINKS if n not in names] + [tuple(x) for x in own]

    def _p44_find(self, text):
        t = text.lower()
        for n, u in self._p44_links():          # his own saved names first
            if n.lower() in t:
                return n, u
        for words, name in ALIASES:
            if any(w in t for w in words):
                for n, u in self._p44_links():
                    if n == name:
                        return n, u
        return None

    # ------------------------------------------------------------ PIN
    def _p44_unlock(self, then):
        if getattr(self, "_p44_ok", False):     # unlocked until the app closes
            return then()
        has = bool(self.settings.get("owner_pin"))
        sheet = ModalView(size_hint=(0.9, None), height=dp(260), background_color=(0, 0, 0, 0.7),
                          background="", auto_dismiss=True)
        box = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
        box.add_widget(make_label("Owner links" if has else "Naya PIN banayein (4+ digit)",
                                  18, TEXT, bold=True, halign="center"))
        pin = TextInput(hint_text="PIN", password=True, multiline=False, input_filter="int",
                        font_size=sp(22), size_hint_y=None, height=dp(52), halign="center")
        box.add_widget(pin)
        msg = make_label("", 13, (1, 0.5, 0.5, 1), halign="center", height=24)
        box.add_widget(msg)
        ok = PillButton("Kholo" if has else "PIN save karo", size_hint_y=None, height=dp(48))
        box.add_widget(ok)
        sheet.add_widget(box)

        def go(*a):
            p = (pin.text or "").strip()
            if len(p) < 4:
                msg.text = "Kam se kam 4 digit"
                return
            if not has:
                self.settings["owner_pin"] = _h(p)
                self.save_settings()
            elif _h(p) != self.settings.get("owner_pin"):
                msg.text = "Ghalat PIN"
                pin.text = ""
                return
            self._p44_ok = True
            sheet.dismiss()
            then()
        ok.bind(on_release=go)
        pin.bind(on_text_validate=go)
        sheet.open()

    # ------------------------------------------------------------ actions
    def _p44_share(self, name, url):
        txt = "%s:\n%s" % (name, url)
        if ANDROID:
            try:
                Intent = autoclass("android.content.Intent")
                PythonActivity = autoclass("org.kivy.android.PythonActivity")
                String = autoclass("java.lang.String")
                i = Intent(Intent.ACTION_SEND)
                i.setType("text/plain")
                i.putExtra(Intent.EXTRA_TEXT, String(txt))
                PythonActivity.mActivity.startActivity(Intent.createChooser(i, String("Share link")))
                return
            except Exception:
                pass
        Clipboard.copy(txt)
        self.say("Link copy ho gaya.")

    def _p44_one(self, name, url, open_it=False):
        if open_it:
            self.open_url(url)
            self.say("%s khol rahi hoon." % name + (" Password wahan daal dein." if "admin" in name.lower() else ""))
            return
        sheet = ModalView(size_hint=(0.92, None), height=dp(230), background_color=(0, 0, 0, 0.7),
                          background="", auto_dismiss=True)
        box = BoxLayout(orientation="vertical", padding=dp(14), spacing=dp(8))
        box.add_widget(make_label(name, 18, TEXT, bold=True, halign="center"))
        box.add_widget(make_label(url, 13, CYAN, halign="center", height=44))
        row = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        for t, fn in (("Kholo", lambda: self.open_url(url)),
                      ("Copy", lambda: (Clipboard.copy(url), self.say("Copy ho gaya."))),
                      ("Share", lambda: self._p44_share(name, url))):
            b = PillButton(t)
            b.bind(on_release=lambda w, fn=fn: fn())
            row.add_widget(b)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()
        self.say("Yeh raha %s ka link." % name)

    def owner_links_screen(self):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="", auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("Mere Links", 20, TEXT, bold=True, halign="center"))
        if hasattr(self, "claude_chat"):
            ai = PillButton("Claude AI", size_hint_x=None, width=dp(110))
            ai.bind(on_release=lambda *a: self.claude_chat())
            head.add_widget(ai)
        box.add_widget(head)
        lst = BoxLayout(orientation="vertical", size_hint_y=None, spacing=dp(6))
        lst.bind(minimum_height=lst.setter("height"))
        for n, u in self._p44_links():
            r = BoxLayout(size_hint_y=None, height=dp(56), spacing=dp(6))
            r.add_widget(make_label(n, 14, TEXT, bold=True))
            for t, fn in (("Kholo", lambda n=n, u=u: self.open_url(u)),
                          ("Copy", lambda u=u: (Clipboard.copy(u), self.say("Copy ho gaya."))),
                          ("Share", lambda n=n, u=u: self._p44_share(n, u))):
                b = PillButton(t, size_hint_x=None, width=dp(72))
                b.bind(on_release=lambda w, fn=fn: fn())
                r.add_widget(b)
            lst.add_widget(r)
        sv = ScrollView(do_scroll_x=False)
        sv.add_widget(lst)
        box.add_widget(sv)
        add = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(6))
        nm = TextInput(hint_text="naam", multiline=False, size_hint_x=0.35)
        ur = TextInput(hint_text="https://...", multiline=False)
        sv_b = PillButton("Add", size_hint_x=None, width=dp(70))

        def do_add(*a):
            if nm.text.strip() and ur.text.strip().startswith("http"):
                own = self.settings.get("owner_links") or []
                own = [x for x in own if x[0] != nm.text.strip()] + [[nm.text.strip(), ur.text.strip()]]
                self.settings["owner_links"] = own
                self.save_settings()
                sheet.dismiss()
                self.owner_links_screen()
        sv_b.bind(on_release=do_add)
        for w in (nm, ur, sv_b):
            add.add_widget(w)
        box.add_widget(add)
        sheet.add_widget(box)
        sheet.open()

    # ------------------------------------------------------------ voice / text
    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = (text or "").lower().strip(" .!?،")
        if t in LIST_WORDS:
            return self._p44_unlock(self.owner_links_screen)
        if t in ("links pin badlo", "pin badlo", "owner pin badlo"):
            def change():
                self.settings["owner_pin"] = ""
                self._p44_ok = False
                self.save_settings()
                self._p44_unlock(lambda: self.say("Naya PIN save ho gaya."))
            return self._p44_unlock(change)
        m = re.match(r"^link (?:save|add) (?:karo|kar do)?\s*(.+?)\s+(https?://\S+)$", raw, re.I)
        if m:
            def save():
                own = self.settings.get("owner_links") or []
                own = [x for x in own if x[0] != m.group(1)] + [[m.group(1), m.group(2)]]
                self.settings["owner_links"] = own
                self.save_settings()
                self.say("%s ka link save ho gaya." % m.group(1))
            return self._p44_unlock(save)
        m = re.match(r"^link (?:hatao|delete karo|remove karo)\s+(.+)$", t)
        if m:
            def rem():
                own = [x for x in (self.settings.get("owner_links") or []) if x[0].lower() != m.group(1)]
                self.settings["owner_links"] = own
                self.save_settings()
                self.say("Link hata diya.")
            return self._p44_unlock(rem)
        wants_link = "link" in t or "لنک" in t or "लिंक" in t
        wants_open = (t.endswith("kholo") or t.endswith("khol do") or t.endswith("open karo")
                      or t.endswith("open") or t.endswith("کھولو"))
        if wants_link or (wants_open and ("admin" in t or "agora" in t or "cloudflare" in t
                                          or "console" in t or "play store" in t
                                          or "download page" in t)):
            hit = self._p44_find(t)
            if hit:
                n, u = hit
                return self._p44_unlock(lambda: self._p44_one(n, u, open_it=wants_open and not wants_link))
        return super().run_command(text, original)
