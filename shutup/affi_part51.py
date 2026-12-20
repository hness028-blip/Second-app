# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: TERMUX LIVE SCREEN inside ShutUp
#   Every Termux command now writes its output to ~/.affi/live.log (inside Termux),
#   and ShutUp reads that file every 1.5 s while the command runs. So the command,
#   the live output and the install progress show right here on screen - no need
#   to open the Termux app.
#   Voice: "scanning dikhao", "installation dikhao", "output dikhao", "show karo",
#          "kya chal raha hai", "termux live" -> opens the live screen.
#   In show mode (Settings / "show karo") the live screen opens by itself for every command.
#   Buttons: Copy, Termux kholo, Rok do (stop), Close.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import re
import time

from kivy.core.clipboard import Clipboard
from kivy.uix.modalview import ModalView
from kivy.uix.textinput import TextInput

LOG = "$HOME/.affi/live.log"
SHOW_RE = re.compile(r"\b(show|dikhao|dikha do|dikhaao|dikhaiye|screen par|screen pe)\b")
WHAT_RE = re.compile(r"\b(scan\w*|install\w*|installation|output|result|progress|termux|command|"
                     r"chal raha|chalta|live|download\w*|update)\b")


def _wrap(cmd):
    # run his command, keep everything it prints in the live log, keep its exit code
    return ("mkdir -p $HOME/.affi; : > %s; { %s\n} 2>&1 | tee -a %s; "
            "echo \"[exit ${PIPESTATUS[0]}]\" >> %s; exit ${PIPESTATUS[0]}" % (LOG, cmd, LOG, LOG))


class AppPart51:

    # ------------------------------------------------------------- running
    def termux_bg(self, cmd, cb, timeout=600, fallback=True):
        if not ANDROID or cmd == "echo affi_ok" or cmd.startswith("tail -c") or "affi_live" in cmd:
            return super().termux_bg(cmd, cb, timeout, fallback)
        show = bool(self.settings.get("tx_show", False))
        run = {"cmd": cmd, "start": time.time(), "done": False, "out": "", "ok": True}
        self._p51_run = run

        def done(txt, ok):
            run["done"] = True
            run["ok"] = ok
            if txt and len(txt) >= len(run["out"]):
                run["out"] = txt
            self._p51_refresh()
            cb(txt, ok)

        # part 42 would send show-mode commands to the Termux window (often not
        # visible); here they always run in the background and show in ShutUp
        old = self.settings.get("tx_show", False)
        self.settings["tx_show"] = False
        try:
            r = super().termux_bg(_wrap(cmd), done, timeout, fallback)
        finally:
            self.settings["tx_show"] = old
        if show:
            Clock.schedule_once(lambda dt: self.termux_live(), 0.2)
        return r

    def _p51_quick(self, cmd, cb):
        """Small background command straight to Termux (no logging). cb(text)."""
        try:
            rid = str(self._D().termuxBg(cmd))
        except Exception as e:
            cb("")
            return
        if rid.startswith("failed"):
            cb("")
            return
        st = {"t": 0.0}

        def poll(dt):
            st["t"] += 0.3
            try:
                r = str(self._D().termuxResult(rid))
            except Exception:
                r = ""
            if r:
                try:
                    o = json.loads(r)
                except Exception:
                    o = {"stdout": r}
                cb((o.get("stdout") or "").rstrip())
                return False
            if st["t"] > 8:
                cb("")
                return False
        Clock.schedule_interval(poll, 0.3)

    # ------------------------------------------------------------- live screen
    def termux_live(self):
        if getattr(self, "_p51_sheet", None) is not None:
            return
        run = getattr(self, "_p51_run", None)
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="", auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        head.add_widget(make_label("Termux LIVE", 20, TEXT, bold=True))
        close = PillButton("Close", size_hint_x=None, width=dp(90))
        head.add_widget(close)
        box.add_widget(head)
        cmd_lbl = make_label("$ " + (run["cmd"][:300] if run else "(abhi koi command nahi)"), 13, CYAN,
                             height=40, font=MONO)
        box.add_widget(cmd_lbl)
        status = make_label("", 13, MUTED, height=24)
        box.add_widget(status)
        out = TextInput(text="", readonly=True, font_name=MONO, font_size=sp(12),
                        background_color=(0, 0, 0, 1), foreground_color=(0.5, 1, 0.6, 1))
        box.add_widget(out)
        row = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(6))
        cp = PillButton("Copy")
        tx = PillButton("Termux kholo")
        stop = PillButton("Rok do")
        for w in (cp, tx, stop):
            row.add_widget(w)
        box.add_widget(row)
        sheet.add_widget(box)
        self._p51_sheet = sheet
        self._p51_w = {"cmd": cmd_lbl, "status": status, "out": out}

        def bye(*a):
            ev = getattr(self, "_p51_ev", None)
            if ev is not None:
                ev.cancel()
            self._p51_ev = None
            self._p51_sheet = None
            sheet.dismiss()
        close.bind(on_release=bye)
        cp.bind(on_release=lambda *a: (Clipboard.copy(out.text), self.toast("Copy ho gaya")
                                       if hasattr(self, "toast") else None))
        tx.bind(on_release=lambda *a: self.termux_front() if hasattr(self, "termux_front") else None)
        stop.bind(on_release=lambda *a: self._p51_stop())
        sheet.open()
        self._p51_refresh()
        self._p51_busy = False
        self._p51_ev = Clock.schedule_interval(lambda dt: self._p51_tick(), 1.5)

    def _p51_tick(self):
        run = getattr(self, "_p51_run", None)
        if getattr(self, "_p51_sheet", None) is None or run is None:
            return
        if run["done"] or getattr(self, "_p51_busy", False):
            self._p51_refresh()
            return

        def got(txt):
            self._p51_busy = False
            if txt and not run["done"]:
                run["out"] = txt
            self._p51_refresh()
        self._p51_busy = True
        self._p51_quick("tail -c 30000 %s 2>/dev/null # affi_live" % LOG, got)

    def _p51_refresh(self):
        w = getattr(self, "_p51_w", None)
        run = getattr(self, "_p51_run", None)
        if not w or getattr(self, "_p51_sheet", None) is None or run is None:
            return
        w["cmd"].text = "$ " + run["cmd"][:300]
        secs = int(time.time() - run["start"])
        if run["done"]:
            w["status"].text = ("Mukammal  (%ds)" % secs) if run["ok"] else ("Error / ruk gaya  (%ds)" % secs)
            w["status"].color = CYAN if run["ok"] else (1, 0.45, 0.45, 1)
        else:
            w["status"].text = "Chal raha hai...  %ds" % secs
            w["status"].color = (1, 0.8, 0.3, 1)
        txt = run["out"] or "... output ka intezar ..."
        if w["out"].text != txt:
            w["out"].text = txt[-30000:]
            w["out"].cursor = (0, len(w["out"]._lines))      # scroll to the bottom

    def _p51_stop(self):
        run = getattr(self, "_p51_run", None)
        if not run or run["done"]:
            return
        word = run["cmd"].split()[0] if run["cmd"].split() else ""
        if word:
            self._p51_quick("pkill -f %s; echo stopped # affi_live" % json.dumps(word), lambda t: None)
            if "out" in run:
                run["out"] += "\n[ShutUp: rokne ka hukum bheja]"
            self._p51_refresh()

    # ------------------------------------------------------------- voice
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?،").split())
        try:
            want = (SHOW_RE.search(t) and WHAT_RE.search(t)) or t in (
                "kya chal raha hai", "termux live", "live output", "scanning", "installation")
            if want and not re.search(r"\b(background|peeche|chupke)\b", t):
                self.settings["tx_show"] = True
                try:
                    self.save_settings()
                except Exception:
                    pass
                if getattr(self, "_p51_run", None) is not None:
                    self.say("Ye lo, screen par dikha rahi hoon.")
                    self.termux_live()
                else:
                    self.say("Theek hai. Ab har Termux command ka input, output aur installation "
                             "yahin screen par dikhega.")
                    self.termux_live()
                return None
        except Exception as e:
            try:
                self.heard_lbl.text = "> termux live error: " + str(e)[:60]
            except Exception:
                pass
            return None
        return super().run_command(text, original)

    # Live (Gemini call) asking to show output
    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        if c.get("name") == "termux_show_output" and getattr(self, "_p51_run", None) is not None:
            Clock.schedule_once(lambda dt: self.termux_live(), 0)
        return super()._p31_tool(raw)
