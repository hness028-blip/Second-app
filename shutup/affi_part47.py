# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: OWNER'S USERS SCREEN (only on the owner's phone, owner mode on)
#   "users dikhao" / "devices dikhao" / "active users" / "mere users"
#   -> every phone that uses ShutUp: name, phone model, plan, last seen,
#      green dot = active in the last 10 minutes.
#   Buttons per user: Basic / Pro / Full (plan), Block / Unblock, Delete.
#   The admin password is asked once and kept only on the owner's phone.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import ssl
import threading
import time
import urllib.request

from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.textinput import TextInput

from affi_part43 import DL_SERVER

WORDS = ("users dikhao", "user dikhao", "devices dikhao", "device dikhao", "active users",
         "mere users", "users", "devices", "kaun kaun use kar raha hai", "active devices")


def _api(body, timeout=20):
    try:
        import certifi
        ctx = ssl.create_default_context(cafile=certifi.where())
    except Exception:
        ctx = ssl.create_default_context()
    req = urllib.request.Request(DL_SERVER + "/panel/api", data=json.dumps(body).encode(),
                                 method="POST", headers={"Content-Type": "application/json",
                                                         "User-Agent": "Mozilla/5.0 AFFI-App"})
    with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
        return json.loads(r.read().decode("utf-8", "ignore"))


def _ago(iso):
    try:
        t = time.mktime(time.strptime(iso[:19], "%Y-%m-%dT%H:%M:%S")) - time.timezone
        s = max(0, time.time() - t)
    except Exception:
        return 1e9, "?"
    if s < 60:
        return s, "abhi"
    if s < 3600:
        return s, "%d min pehle" % (s // 60)
    if s < 86400:
        return s, "%d ghante pehle" % (s // 3600)
    return s, "%d din pehle" % (s // 86400)


class AppPart47:

    def _p47_pass(self, then):
        pw = self.settings.get("owner_pass")
        if pw:
            return then(pw)
        sheet = ModalView(size_hint=(0.9, None), height=dp(250), background_color=(0, 0, 0, 0.7),
                          background="")
        box = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
        box.add_widget(make_label("Admin password (ek dafa)", 17, TEXT, bold=True, halign="center"))
        ti = TextInput(password=True, multiline=False, font_size=sp(20), size_hint_y=None,
                       height=dp(52), halign="center")
        box.add_widget(ti)
        ok = PillButton("OK", size_hint_y=None, height=dp(48))
        box.add_widget(ok)
        sheet.add_widget(box)

        def go(*a):
            p = ti.text.strip()
            if p:
                self.settings["owner_pass"] = p
                self.save_settings()
                sheet.dismiss()
                then(p)
        ok.bind(on_release=go)
        ti.bind(on_text_validate=go)
        sheet.open()

    def users_screen(self):
        self._p47_pass(self._p47_open)

    def _p47_open(self, pw):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="", auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        title = make_label("Users", 20, TEXT, bold=True, halign="center")
        head.add_widget(title)
        ref = PillButton("Refresh", size_hint_x=None, width=dp(100))
        head.add_widget(ref)
        box.add_widget(head)
        allb = PillButton("Sab ko update bhejo", size_hint_y=None, height=dp(44))

        def push_all(*a):
            def run():
                try:
                    _api({"pass": pw, "action": "pushall"})
                    Clock.schedule_once(lambda dt: self.say("Sab users ko update bhej diya."))
                except Exception as e:
                    err = str(e)[:60]
                    Clock.schedule_once(lambda dt: self.say("Update nahi gaya: " + err))
            threading.Thread(target=run, daemon=True).start()
        allb.bind(on_release=push_all)
        box.add_widget(allb)
        lst = BoxLayout(orientation="vertical", size_hint_y=None, spacing=dp(8))
        lst.bind(minimum_height=lst.setter("height"))
        sv = ScrollView(do_scroll_x=False)
        sv.add_widget(lst)
        box.add_widget(sv)
        sheet.add_widget(box)

        def act(uid, data):
            def run():
                try:
                    _api({"pass": pw, "action": "set", "id": uid, "data": data})
                except Exception:
                    pass
                Clock.schedule_once(lambda dt: load())
            threading.Thread(target=run, daemon=True).start()

        def delete(uid):
            def run():
                try:
                    _api({"pass": pw, "action": "del", "id": uid})
                except Exception:
                    pass
                Clock.schedule_once(lambda dt: load())
            threading.Thread(target=run, daemon=True).start()

        def note(uid, old):
            nv = ModalView(size_hint=(0.92, None), height=dp(240), background_color=(0, 0, 0, 0.7),
                           background="")
            nb = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
            nb.add_widget(make_label("Is user ka note (jaise: Ali, Lahore)", 16, TEXT, bold=True,
                                     halign="center"))
            ti = TextInput(text=old or "", multiline=False, font_size=sp(18), size_hint_y=None,
                           height=dp(52))
            nb.add_widget(ti)
            okb = PillButton("Save", size_hint_y=None, height=dp(48))
            nb.add_widget(okb)
            nv.add_widget(nb)

            def go(*a):
                nv.dismiss()
                act(uid, {"note": ti.text.strip()})
            okb.bind(on_release=go)
            ti.bind(on_text_validate=go)
            nv.open()

        try:
            mine = self.device_id() if hasattr(self, "device_id") else ""
        except Exception:
            mine = ""

        def show(users, err=""):
            lst.clear_widgets()
            if err:
                lst.add_widget(make_label(err, 14, (1, 0.5, 0.5, 1), height=60))
                return
            active = 0
            for u in users:
                secs, ago = _ago(u.get("last", ""))
                on = secs < 600
                active += on
                uid = u.get("id", "")
                me = bool(mine) and uid == mine
                c = BoxLayout(orientation="vertical", size_hint_y=None, height=dp(226),
                              padding=dp(8), spacing=dp(4))
                nt = (u.get("note") or "").strip()
                c.add_widget(make_label(("[color=ffd54a]YEH AAP KA PHONE[/color]   " if me else "")
                                        + ("[color=ffd54a]Note: %s[/color]" % nt if nt else
                                           "[color=888888]Note: (khaali - Note dabayein)[/color]"),
                                        14, TEXT, bold=True, markup=True, height=24))
                c.add_widget(make_label(("[color=33ff77]●[/color] " if on else "[color=777777]●[/color] ")
                                        + "%s  -  %s" % (u.get("name") or "?", u.get("phone") or ""),
                                        15, TEXT, bold=True, markup=True, height=26))
                c.add_widget(make_label("Plan: %s   |   %s%s" % (u.get("plan", "Full"), ago,
                                                                 "   |   BLOCKED" if u.get("blocked") else ""),
                                        13, CYAN, height=22))
                c.add_widget(make_label("ID: " + u.get("id", ""), 11, MUTED, height=18))
                r = BoxLayout(size_hint_y=None, height=dp(44), spacing=dp(4))
                for pl in ("Basic", "Pro", "Full"):
                    b = PillButton(pl + (" *" if u.get("plan") == pl else ""))
                    b.bind(on_release=lambda w, pl=pl, uid=uid: act(uid, {"plan": pl, "features": None,
                                                                          "apps": None}))
                    r.add_widget(b)
                nbt = PillButton("Note", size_hint_x=None, width=dp(64))
                nbt.bind(on_release=lambda w, uid=uid, nt=nt: note(uid, nt))
                r.add_widget(nbt)
                if not me:      # never block/delete the owner's own phone by mistake
                    bl = PillButton("Unblock" if u.get("blocked") else "Block")
                    bl.bind(on_release=lambda w, uid=uid, b=u.get("blocked"): act(uid, {"blocked": not b}))
                    r.add_widget(bl)
                    dl = PillButton("Del", size_hint_x=None, width=dp(56))
                    dl.bind(on_release=lambda w, uid=uid: delete(uid))
                    r.add_widget(dl)
                c.add_widget(r)
                r2 = BoxLayout(size_hint_y=None, height=dp(44), spacing=dp(4))
                upb = PillButton("Update bhejo")
                upb.bind(on_release=lambda w, uid=uid: (act(uid, {"push": int(time.time() * 1000)}),
                                                        self.say("Is user ko update bhej diya.")))
                r2.add_widget(upb)
                c.add_widget(r2)
                lst.add_widget(c)
            title.text = "Users: %d  (active %d)" % (len(users), active)
            if not users:
                lst.add_widget(make_label("Abhi koi user nahi.", 14, MUTED, height=40))

        def load(*a):
            title.text = "Users..."

            def run():
                try:
                    try:
                        d = _api({"pass": pw, "action": "list"})
                    except Exception as e0:
                        # phone keyboards often make the first letter capital: try the other case
                        if "403" in str(e0) and pw[:1].isalpha():
                            alt = pw[:1].swapcase() + pw[1:]
                            d = _api({"pass": alt, "action": "list"})
                            self.settings["owner_pass"] = alt
                            self.save_settings()
                        else:
                            raise
                    us = d.get("users", [])
                    err = "" if not d.get("error") else ("Server par KV binding nahi hai: " + d["error"])
                except ValueError:
                    us, err = [], ("Server par naya code (215 line) abhi Deploy nahi hua - "
                                   "Cloudflare mein shutup worker ka code dobara paste karke Deploy dabayein.")
                except Exception as e:
                    us, err = [], ("Password ghalat ya server masla: " + str(e)[:80])
                    if "403" in str(e):
                        self.settings["owner_pass"] = ""
                        self.save_settings()
                Clock.schedule_once(lambda dt: show(us, err))
            threading.Thread(target=run, daemon=True).start()
        ref.bind(on_release=load)
        sheet.open()
        load()

    def run_command(self, text, original=None):
        t = (text or "").lower().strip(" .!?،")
        if t in WORDS and hasattr(self, "is_owner") and self.is_owner():
            return self.users_screen()
        return super().run_command(text, original)
