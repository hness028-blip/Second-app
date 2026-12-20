# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: NEW LOOK
#   - 5 new color themes; every time AFFI opens she picks a new one
#     ("rang fix karo" keeps the current one, "har baar naya rang" turns it on again)
#   - smaller buttons, 2 neat rows of 4 above the type box:
#       Chat, Coding, Calculator, Tools / Agent, PDF, Notes, Awaaz
#   - floating AFFI bubble over every app (needs Accessibility ON):
#       tap it in YouTube/WhatsApp -> AFFI comes back and listens
#       "bubble band" / "bubble on"
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import random
import affi_base as _base

NEW_THEMES = {
    "Ocean": dict(BG=(0.01, 0.07, 0.10, 1), CARD=(0.03, 0.13, 0.18, 1),
                  BORDER=(0.05, 0.30, 0.38, 1), SHEET=(0.02, 0.10, 0.14, 1),
                  CYAN=(0.10, 0.90, 0.85), BLUE=(0.15, 0.60, 1.00),
                  PURPLE=(0.40, 0.75, 1.00), PINK=(0.30, 1.00, 0.75),
                  TEXT=(0.92, 1, 1, 1), MUTED=(0.50, 0.72, 0.76, 1)),
    "Sunset": dict(BG=(0.09, 0.03, 0.06, 1), CARD=(0.17, 0.06, 0.10, 1),
                   BORDER=(0.45, 0.16, 0.22, 1), SHEET=(0.13, 0.05, 0.08, 1),
                   CYAN=(1.00, 0.55, 0.25), BLUE=(1.00, 0.35, 0.45),
                   PURPLE=(0.85, 0.35, 0.75), PINK=(1.00, 0.80, 0.35),
                   TEXT=(1, 0.95, 0.92, 1), MUTED=(0.82, 0.62, 0.60, 1)),
    "Emerald": dict(BG=(0.01, 0.07, 0.05, 1), CARD=(0.03, 0.13, 0.09, 1),
                    BORDER=(0.08, 0.36, 0.24, 1), SHEET=(0.02, 0.10, 0.07, 1),
                    CYAN=(0.25, 1.00, 0.60), BLUE=(0.15, 0.80, 0.75),
                    PURPLE=(0.60, 1.00, 0.45), PINK=(0.95, 0.95, 0.40),
                    TEXT=(0.93, 1, 0.95, 1), MUTED=(0.52, 0.74, 0.62, 1)),
    "Royal Gold": dict(BG=(0.06, 0.05, 0.02, 1), CARD=(0.12, 0.10, 0.04, 1),
                       BORDER=(0.40, 0.32, 0.10, 1), SHEET=(0.09, 0.08, 0.03, 1),
                       CYAN=(1.00, 0.80, 0.25), BLUE=(1.00, 0.62, 0.20),
                       PURPLE=(0.95, 0.90, 0.55), PINK=(1.00, 0.55, 0.35),
                       TEXT=(1, 0.97, 0.88, 1), MUTED=(0.78, 0.70, 0.50, 1)),
    "Rose": dict(BG=(0.08, 0.03, 0.07, 1), CARD=(0.15, 0.06, 0.13, 1),
                 BORDER=(0.42, 0.16, 0.36, 1), SHEET=(0.12, 0.05, 0.10, 1),
                 CYAN=(1.00, 0.45, 0.75), BLUE=(0.80, 0.45, 1.00),
                 PURPLE=(1.00, 0.65, 0.85), PINK=(0.55, 0.85, 1.00),
                 TEXT=(1, 0.94, 0.98, 1), MUTED=(0.80, 0.60, 0.74, 1)),
}
for _n, _t in NEW_THEMES.items():
    if _n not in _base.THEMES:
        _base.THEMES[_n] = _t
        _base.THEME_NAMES.append(_n)
AUTO_THEMES = list(NEW_THEMES.keys())


class AppPart18:

    # ---------------- a new color every time AFFI opens ----------------
    def load_settings(self):
        d = super().load_settings()
        if d.get("theme_auto", True):
            last = d.get("theme")
            choices = [t for t in AUTO_THEMES if t != last] or AUTO_THEMES
            d["theme"] = random.choice(choices)
        return d

    # ---------------- new button layout ----------------
    def on_start(self):
        self._tools_btn_added = True          # the old single Tools button is not needed
        try:
            super().on_start()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._new_buttons(), 0.6)
        Clock.schedule_once(lambda dt: self._bubble(self.settings.get("bubble", True)), 3)

    def _btn(self, text, fn):
        b = PillButton(text, size_hint_y=None, height=dp(40))
        try:
            b.children[0].font_size = sp(13)
        except Exception:
            pass
        b.bind(on_release=lambda *a: fn())
        return b

    def _new_buttons(self):
        try:
            root = self.input.parent.parent         # typebar -> root
            typebar = self.input.parent
            old = None
            for w in root.children:
                if isinstance(w, BoxLayout) and any(
                        isinstance(c, PillButton) and c.children and
                        getattr(c.children[0], "text", "") == "Calculator"
                        for c in w.children):
                    old = w
                    break
            grid = GridLayout(cols=4, spacing=dp(8), size_hint_y=None, height=dp(88))
            for text, fn in (
                    ("Chat", self.open_chat), ("Coding", self.open_coding),
                    ("Calculator", self.open_calc), ("Tools", self.tools_menu),
                    ("Agent", self._agent_button), ("PDF", self.open_pdf_tools),
                    ("Notes", lambda: self.run_command("notes dikhao")),
                    ("Awaaz", self.open_settings)):
                grid.add_widget(self._btn(text, fn))
            if old is not None:
                root.remove_widget(old)
            root.add_widget(grid, index=root.children.index(typebar) + 1)   # above the type box
            typebar.height = dp(44)
        except Exception as e:
            write_crash("new buttons: " + str(e))

    def _agent_button(self):
        try:
            self._ask_text("Agent ko kaam batao", "jaise: youtube pe naat lagao",
                           lambda s: self.agent_start(s))
        except Exception as e:
            self.heard_lbl.text = "> agent: " + str(e)[:60]

    # ---------------- floating bubble ----------------
    def _bubble(self, on):
        if not ANDROID:
            return False
        try:
            A = autoclass("org.affi.access.AffiAccess")
            return bool(A.setBubble(bool(on)))
        except Exception:
            return False

    def run_command(self, text, original=None):
        t = (text or "").lower().strip()
        if t in ("rang fix karo", "rang fix", "color fix", "theme fix"):
            self.settings["theme_auto"] = False
            self.save_settings()
            self.say("Theek hai, ab yahi rang rahega.")
            return
        if t in ("har baar naya rang", "naya rang", "rang badlo", "random color"):
            self.settings["theme_auto"] = True
            self.save_settings()
            self.say("Theek hai, har baar naya rang. App dobara kholein.")
            return
        if t in ("bubble band", "bubble off", "bulbula band"):
            self.settings["bubble"] = False
            self.save_settings()
            self._bubble(False)
            self.say("Bubble band kar diya.")
            return
        if t in ("bubble on", "bubble chalu", "bubble dikhao"):
            self.settings["bubble"] = True
            self.save_settings()
            ok = self._bubble(True)
            self.say("Bubble on." if ok else "Pehle Accessibility mein AFFI on karein.")
            return
        return super().run_command(text, original)
