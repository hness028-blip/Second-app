# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: PLANS - what each user may use (set by the owner on his panel)
#   Owner panel:  https://shutup.hness028.workers.dev/panel  (ADMIN password)
#   On start the app asks the server  /perm?id=<this phone>  and gets:
#       plan (Basic / Pro / Full), features, apps allowed, daily limits, blocked
#   Features: chat, live, tools, pdf, termux, code, github, agent
#   - A switched-off feature: its button/command says "aap ke plan mein nahi hai".
#   - Apps: AFFI only opens the apps in the list ("*" = all).
#   - Daily limits: questions per day, Live minutes per day (0 = no limit).
#   - The owner's own phone (owner mode on) always has everything.
#   - If the server can't be reached, the last saved plan is used.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import threading
import time
import urllib.parse

from affi_part43 import DL_SERVER, _get

FULL = {"plan": "Full", "features": ["chat", "live", "tools", "pdf", "termux", "code", "github",
                                     "agent"], "apps": "*", "chat_limit": 0, "live_limit": 0,
        "blocked": False}
NO_MSG = "Yeh feature aap ke plan mein nahi hai. Owner se baat karein."
# words in a command -> which feature it needs
WORDS = [("termux", "termux"), ("github", "github"), ("code run", "code"), ("code runner", "code"),
         ("code chala", "code"), ("pdf", "pdf"), ("calculator", "tools"), ("all tools", "tools"),
         ("tools", "tools")]


class AppPart46:

    # ------------------------------------------------------------ plan data
    def _p46_perm(self):
        if hasattr(self, "is_owner") and self.is_owner():
            return FULL
        p = getattr(self, "_p46_p", None) or self.settings.get("plan_cache")
        return p or FULL

    def can(self, feature):
        return feature in (self._p46_perm().get("features") or [])

    def _p46_no(self, feature):
        if self.can(feature):
            return False
        try:
            self.say(NO_MSG)
        except Exception:
            pass
        try:
            self.show_answer(NO_MSG) if hasattr(self, "show_answer") else None
        except Exception:
            pass
        return True

    # home buttons that need a feature: hidden when the plan doesn't have it
    BTN_FEATURE = {"Coding": "code", "Code run": "code", "Agent": "agent", "Calculator": "tools",
                   "PDF": "pdf", "All tools": "tools", "Termux": "termux"}

    def _p41_btn(self, text, fn, h=34):
        b = super()._p41_btn(text, fn, h)
        f = self.BTN_FEATURE.get(text)
        if f:
            if not hasattr(self, "_p46_btns"):
                self._p46_btns = []
            self._p46_btns.append((b, f))
            Clock.schedule_once(lambda dt: self._p46_btn_upd(), 0)
        return b

    def _p46_btn_upd(self):
        for b, f in getattr(self, "_p46_btns", []):
            ok = self.can(f)
            b.opacity = 1 if ok else 0
            b.disabled = not ok

    def open_coding(self, *a, **k):
        if self._p46_no("code"):
            return None
        return super().open_coding(*a, **k)

    def open_calc(self, *a, **k):
        if self._p46_no("tools"):
            return None
        return super().open_calc(*a, **k)

    def on_resume(self):
        try:
            r = super().on_resume()
        except Exception:
            r = True
        threading.Thread(target=self._p46_fetch, daemon=True).start()
        return True if r is None else r

    def _p46_apply(self):
        p = self._p46_perm()
        try:
            self._p46_btn_upd()
        except Exception:
            pass
        try:
            D = autoclass("org.affi.access.AffiDo")
            D.allowApps = str(p.get("apps") if p.get("apps") is not None else "*") or "-"
            D.agentOn = "agent" in (p.get("features") or [])
        except Exception:
            pass
        if p.get("blocked") and not (hasattr(self, "is_owner") and self.is_owner()) \
                and not getattr(self, "_p46_locked", False):
            self._p46_locked = True
            try:
                self.show_lock("Aap ka access band hai. Owner se baat karein.")
            except Exception:
                pass

    def _p46_fetch(self):
        try:
            did = self.device_id() if hasattr(self, "device_id") else ""
            info = self.device_info() if hasattr(self, "device_info") else {}
            q = urllib.parse.urlencode({"id": did, "name": self.settings.get("name", ""),
                                        "phone": info.get("phone", ""),
                                        "v": info.get("version", "")})
            p = json.loads(_get(DL_SERVER + "/perm?" + q, timeout=15))
            if isinstance(p, dict) and p.get("features") is not None:
                self._p46_p = p
                self.settings["plan_cache"] = p
                self.save_settings()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._p46_apply())

    def on_start(self):
        r = super().on_start()
        self._p46_apply()
        threading.Thread(target=self._p46_fetch, daemon=True).start()
        Clock.schedule_interval(lambda dt: threading.Thread(target=self._p46_fetch,
                                                            daemon=True).start(), 60)
        return r

    # ------------------------------------------------------------ daily limits
    def _p46_count(self, key, add=1):
        day = time.strftime("%Y-%m-%d")
        c = self.settings.get("plan_count") or {}
        if c.get("day") != day:
            c = {"day": day}
        c[key] = c.get(key, 0) + add
        self.settings["plan_count"] = c
        return c[key]

    def _p46_over(self, key, limit):
        if not limit or (hasattr(self, "is_owner") and self.is_owner()):
            return False
        c = self.settings.get("plan_count") or {}
        return c.get("day") == time.strftime("%Y-%m-%d") and c.get(key, 0) >= limit

    # ------------------------------------------------------------ gates
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().split())
        for w, f in WORDS:
            if w in t and not self.can(f):
                return self._p46_no(f)
        p = self._p46_perm()
        if self._p46_over("chat", p.get("chat_limit")):
            msg = "Aaj ke sawal poore ho gaye. Kal phir baat karte hain."
            self.say(msg)
            return None
        self._p46_count("chat")
        return super().run_command(text, original)

    def _p31_open(self):
        if not self.can("live"):
            return self._p46_no("live")
        p = self._p46_perm()
        lim = p.get("live_limit") or 0
        if self._p46_over("live_min", lim):
            self.say("Aaj ke Live call ke minute poore ho gaye.")
            return None
        self._p46_live_t = time.time()
        if lim:
            def tick(dt):
                if not getattr(self, "_p46_live_t", None):
                    return False
                self._p46_count("live_min", 1)
                if self._p46_over("live_min", lim):
                    try:
                        self._live().stop()
                    except Exception:
                        pass
                    self.say("Aaj ke Live call ke minute poore ho gaye.")
                    return False
            Clock.schedule_interval(tick, 60)
        return super()._p31_open()

    def termux_screen(self, *a, **k):
        if self._p46_no("termux"):
            return None
        return super().termux_screen(*a, **k)

    def termux_bg(self, *a, **k):
        if not self.can("termux"):
            cb = a[1] if len(a) > 1 else k.get("cb")
            try:
                cb and cb(NO_MSG, False)
            except Exception:
                pass
            return None
        return super().termux_bg(*a, **k)

    def github_screen(self, *a, **k):
        if self._p46_no("github"):
            return None
        return super().github_screen(*a, **k)

    def code_runner(self, *a, **k):
        if self._p46_no("code"):
            return None
        return super().code_runner(*a, **k)

    def run_code(self, *a, **k):
        if self._p46_no("code"):
            return None
        return super().run_code(*a, **k)

    def open_pdf_tools(self, *a, **k):
        if self._p46_no("pdf"):
            return None
        return super().open_pdf_tools(*a, **k)

    def tools_menu(self, *a, **k):
        if self._p46_no("tools"):
            return None
        return super().tools_menu(*a, **k)

    def open_app(self, name, package):
        try:
            D = autoclass("org.affi.access.AffiDo")
            if not (D.appAllowed(name or "") or D.appAllowed(package or "")):
                self.say("Is app ki ijazat aap ke plan mein nahi hai.")
                return False
        except Exception:
            pass
        return super().open_app(name, package)
