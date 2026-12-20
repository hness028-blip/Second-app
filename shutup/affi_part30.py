# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: MYRA-STYLE VOICE SETTINGS
#   - all 30 Gemini voices (Aoede is the new default, like MYRA)
#   - "Pause wait": how long AFFI waits after you stop talking (0.5 - 2.5 s)
#   - "Mic sensitivity": Low / Normal / High
#   All in Settings, under "AFFI ki awaaz". Voice commands too:
#   "pause kam karo" / "pause zyada karo", "mic tez karo" / "mic halka karo".
from affi_base import *  # noqa
from affi_widgets import *  # noqa

ALL_VOICES = [
    ("Aoede", "Aoede (larki, saaf)"), ("Kore", "Kore (larki, naram)"),
    ("Leda", "Leda (larki, jawan)"), ("Zephyr", "Zephyr (larki, khush)"),
    ("Autonoe", "Autonoe (larki, meethi)"), ("Despina", "Despina (larki, mulaim)"),
    ("Callirrhoe", "Callirrhoe (larki, aaram)"), ("Erinome", "Erinome (larki, saaf)"),
    ("Laomedeia", "Laomedeia (larki, khushmizaj)"), ("Achernar", "Achernar (larki, naram)"),
    ("Gacrux", "Gacrux (aurat, pukhta)"), ("Pulcherrima", "Pulcherrima (larki, tez)"),
    ("Vindemiatrix", "Vindemiatrix (aurat, narm)"), ("Sulafat", "Sulafat (larki, garam)"),
    ("Puck", "Puck (larka, khush)"), ("Charon", "Charon (larka, gehri)"),
    ("Fenrir", "Fenrir (larka, josh)"), ("Orus", "Orus (larka, pukhta)"),
    ("Enceladus", "Enceladus (larka, saans)"), ("Iapetus", "Iapetus (larka, saaf)"),
    ("Umbriel", "Umbriel (larka, aaram)"), ("Algieba", "Algieba (larka, mulaim)"),
    ("Algenib", "Algenib (larka, bhari)"), ("Rasalgethi", "Rasalgethi (larka, maloomat)"),
    ("Alnilam", "Alnilam (larka, mazboot)"), ("Schedar", "Schedar (larka, barabar)"),
    ("Achird", "Achird (larka, dostana)"), ("Zubenelgenubi", "Zubenelgenubi (larka, casual)"),
    ("Sadachbia", "Sadachbia (larka, zinda)"), ("Sadaltager", "Sadaltager (larka, samajhdar)"),
]

try:
    import affi_part16 as _p16
    have = {v for v, _ in _p16.VOICES}
    for v, label in ALL_VOICES:
        if v not in have:
            _p16.VOICES.append((v, label))
except Exception:
    pass

PAUSES = [500, 800, 1200, 1800, 2500]
SENS = [(0, "Halka"), (1, "Normal"), (2, "Tez")]


class AppPart30:

    def on_start(self):
        if "voice_name" not in self.settings:
            self.settings["voice_name"] = "Aoede"
        try:
            r = super().on_start()
        except Exception:
            r = None
        self._p30_apply()
        Clock.schedule_once(lambda dt: self._p30_hook_settings(), 2)
        return r

    def _p30_apply(self):
        try:
            import affi_part29 as p29
            p29.SILENCE_MS = int(self.settings.get("pause_ms", 1200))
        except Exception:
            pass
        if ANDROID:
            try:
                autoclass("org.affi.access.AffiRec").setSensitivity(
                    int(self.settings.get("mic_sens", 1)))
            except Exception:
                pass

    # ---------- settings screen rows ----------
    def _p30_hook_settings(self):
        orig = getattr(self, "open_settings", None)
        if orig is None or getattr(self, "_p30_hooked", False):
            return
        self._p30_hooked = True

        def wrapped(*a, **k):
            r = orig(*a, **k)
            Clock.schedule_once(lambda dt: self._p30_add_rows(), 0.3)
            return r
        self.open_settings = wrapped

    def _p30_add_rows(self):
        from kivy.core.window import Window
        body = None
        for w in Window.children:
            for c in w.walk(restrict=True):
                if getattr(c, "_voice_added", False):
                    body = c
                    break
            if body:
                break
        if body is None or getattr(body, "_p30_added", False):
            return
        body._p30_added = True
        body.add_widget(make_label("Ruk kar intezar (Pause wait)", 15, TEXT, bold=True, height=26))
        prow = GridLayout(cols=len(PAUSES), spacing=dp(6), size_hint_y=None, height=dp(48))
        pbtns = []
        for ms in PAUSES:
            b = PillButton("%.1fs" % (ms / 1000.0), size_hint_y=None, height=dp(44))
            pbtns.append((b, ms))
            b.bind(on_release=lambda _b, ms=ms: pick_p(ms))
            prow.add_widget(b)
        body.add_widget(prow)
        body.add_widget(make_label("Mic sensitivity", 15, TEXT, bold=True, height=26))
        srow = GridLayout(cols=3, spacing=dp(6), size_hint_y=None, height=dp(48))
        sbtns = []
        for lv, nm in SENS:
            b = PillButton(nm, size_hint_y=None, height=dp(44))
            sbtns.append((b, lv))
            b.bind(on_release=lambda _b, lv=lv: pick_s(lv))
            srow.add_widget(b)
        body.add_widget(srow)

        def paint():
            for b, ms in pbtns:
                b.border_color.rgba = (*CYAN, 1) if ms == self.settings.get("pause_ms", 1200) else BORDER
            for b, lv in sbtns:
                b.border_color.rgba = (*CYAN, 1) if lv == self.settings.get("mic_sens", 1) else BORDER

        def pick_p(ms):
            self.settings["pause_ms"] = ms
            self.save_settings()
            self._p30_apply()
            paint()

        def pick_s(lv):
            self.settings["mic_sens"] = lv
            self.save_settings()
            self._p30_apply()
            paint()
        paint()

    # ---------- voice commands ----------
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        cur = int(self.settings.get("pause_ms", 1200))
        if t in ("pause kam karo", "jaldi jawab do", "kam intezar karo"):
            self.settings["pause_ms"] = max(PAUSES[0], cur - 400)
        elif t in ("pause zyada karo", "pause ziada karo", "zyada intezar karo", "ruk kar suno"):
            self.settings["pause_ms"] = min(PAUSES[-1], cur + 400)
        elif t in ("mic tez karo", "mic sensitive karo"):
            self.settings["mic_sens"] = 2
        elif t in ("mic halka karo", "mic kam karo"):
            self.settings["mic_sens"] = 0
        elif t in ("mic normal karo",):
            self.settings["mic_sens"] = 1
        else:
            return super().run_command(text, original)
        self.save_settings()
        self._p30_apply()
        self.say("Theek hai. Intezar %.1f second, mic %s." % (
            self.settings.get("pause_ms", 1200) / 1000.0,
            dict(SENS)[int(self.settings.get("mic_sens", 1))]))
        return None
