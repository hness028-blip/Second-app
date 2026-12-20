# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: ONE CLEAN SETTINGS LIST + MORE COLORS + MORE LANGUAGES
#   - Settings is now one list, like a phone's Settings: one row per setting,
#     the row shows the current value; tap a row to change it (or switch it
#     on/off). Sections: Awaaz aur baat-cheet, Dikhawa, Aap aur yaadein, Tools.
#   - 6 new color themes (Aurora, Cherry, Graphite, Lava, Mint Light, Sky Light).
#   - 18 more languages for listening and answering (French, German, Italian,
#     Korean, Chinese, Thai, Vietnamese, Tamil, Telugu, Marathi, Gujarati,
#     Malayalam, Kannada, Dutch, Swahili, Ukrainian, Polish, Malay).
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import affi_base as _base
from kivy.uix.behaviors import ButtonBehavior

# ------------------------------------------------------------------ more colors
NEW_THEMES33 = {
    "Aurora": dict(BG=(0.02, 0.05, 0.10, 1), CARD=(0.04, 0.10, 0.17, 1),
                   BORDER=(0.10, 0.34, 0.40, 1), SHEET=(0.03, 0.08, 0.14, 1),
                   CYAN=(0.30, 1.00, 0.80), BLUE=(0.35, 0.65, 1.00),
                   PURPLE=(0.70, 0.45, 1.00), PINK=(0.45, 1.00, 0.55),
                   TEXT=(0.94, 1, 1, 1), MUTED=(0.55, 0.74, 0.78, 1)),
    "Cherry": dict(BG=(0.07, 0.01, 0.03, 1), CARD=(0.14, 0.03, 0.07, 1),
                   BORDER=(0.46, 0.08, 0.20, 1), SHEET=(0.10, 0.02, 0.05, 1),
                   CYAN=(1.00, 0.28, 0.45), BLUE=(1.00, 0.45, 0.60),
                   PURPLE=(0.90, 0.35, 0.70), PINK=(1.00, 0.70, 0.75),
                   TEXT=(1, 0.94, 0.95, 1), MUTED=(0.80, 0.55, 0.62, 1)),
    "Graphite": dict(BG=(0.07, 0.07, 0.08, 1), CARD=(0.12, 0.12, 0.14, 1),
                     BORDER=(0.28, 0.28, 0.32, 1), SHEET=(0.10, 0.10, 0.12, 1),
                     CYAN=(1.00, 0.62, 0.20), BLUE=(0.75, 0.75, 0.82),
                     PURPLE=(0.90, 0.80, 0.55), PINK=(1.00, 0.50, 0.30),
                     TEXT=(0.96, 0.96, 0.97, 1), MUTED=(0.62, 0.62, 0.68, 1)),
    "Lava": dict(BG=(0.06, 0.02, 0.00, 1), CARD=(0.13, 0.05, 0.01, 1),
                 BORDER=(0.46, 0.18, 0.04, 1), SHEET=(0.10, 0.04, 0.01, 1),
                 CYAN=(1.00, 0.45, 0.05), BLUE=(1.00, 0.70, 0.10),
                 PURPLE=(1.00, 0.30, 0.15), PINK=(1.00, 0.85, 0.30),
                 TEXT=(1, 0.95, 0.88, 1), MUTED=(0.80, 0.60, 0.45, 1)),
    "Mint Light": dict(BG=(0.93, 0.98, 0.96, 1), CARD=(1, 1, 1, 1),
                       BORDER=(0.76, 0.90, 0.84, 1), SHEET=(0.96, 0.99, 0.98, 1),
                       CYAN=(0.05, 0.62, 0.45), BLUE=(0.10, 0.50, 0.75),
                       PURPLE=(0.45, 0.35, 0.80), PINK=(0.85, 0.30, 0.50),
                       TEXT=(0.06, 0.14, 0.12, 1), MUTED=(0.36, 0.50, 0.46, 1)),
    "Sky Light": dict(BG=(0.92, 0.96, 1.00, 1), CARD=(1, 1, 1, 1),
                      BORDER=(0.76, 0.85, 0.96, 1), SHEET=(0.96, 0.98, 1.00, 1),
                      CYAN=(0.10, 0.55, 0.95), BLUE=(0.25, 0.40, 0.90),
                      PURPLE=(0.55, 0.35, 0.90), PINK=(0.95, 0.40, 0.60),
                      TEXT=(0.07, 0.11, 0.18, 1), MUTED=(0.38, 0.46, 0.58, 1)),
}
for _n, _t in NEW_THEMES33.items():
    if _n not in _base.THEMES:
        _base.THEMES[_n] = _t
        _base.THEME_NAMES.append(_n)
try:
    import affi_part18 as _p18
    for _n in ("Aurora", "Cherry", "Graphite", "Lava"):       # dark ones join the auto-rotation
        if _n not in _p18.AUTO_THEMES:
            _p18.AUTO_THEMES.append(_n)
except Exception:
    pass

# ------------------------------------------------------------------ more languages
LANG_OPTIONS = [
    ("auto", "Auto (khud pehchane)"), ("en-IN", "Roman Urdu"), ("ur-PK", "Urdu (script)"),
    ("hinglish", "Hinglish"), ("en-US", "English"), ("hi-IN", "Hindi"),
    ("pa-IN", "Punjabi"), ("ps-AF", "Pashto"), ("fa-IR", "Farsi"), ("ar-SA", "Arabic"),
    ("bn-IN", "Bengali"), ("ne-NP", "Nepali"), ("es-ES", "Spanish"), ("ru-RU", "Russian"),
    ("pt-BR", "Portuguese"), ("ja-JP", "Japanese"), ("tr-TR", "Turkish"),
    ("id-ID", "Indonesian"),
    ("fr-FR", "French"), ("de-DE", "German"), ("it-IT", "Italian"), ("ko-KR", "Korean"),
    ("zh-CN", "Chinese"), ("th-TH", "Thai"), ("vi-VN", "Vietnamese"), ("ta-IN", "Tamil"),
    ("te-IN", "Telugu"), ("mr-IN", "Marathi"), ("gu-IN", "Gujarati"),
    ("ml-IN", "Malayalam"), ("kn-IN", "Kannada"), ("nl-NL", "Dutch"),
    ("sw-KE", "Swahili"), ("uk-UA", "Ukrainian"), ("pl-PL", "Polish"), ("ms-MY", "Malay"),
]
try:
    import affi_part2 as _p2
    for _code, _name in LANG_OPTIONS:
        _p2.LANG_NAMES.setdefault(_code, _name)
        if _code not in _p2.LANG_REPLY:
            _p2.LANG_REPLY[_code] = "IMPORTANT: Always reply in %s." % _name
except Exception:
    pass

PAUSES33 = [500, 800, 1200, 1800, 2500]
SENS33 = [(0, "Halka"), (1, "Normal"), (2, "Tez")]
SPEEDS33 = ["Slow", "Normal", "Fast"]


class SRow(ButtonBehavior, Card):
    """One line of the settings list: title + small current value, and ON/OFF or >."""

    def __init__(self, title, value_fn, toggle=False, **kw):
        super().__init__(radius=16, orientation="horizontal", size_hint_y=None,
                         height=dp(48), padding=(dp(12), dp(4)), spacing=dp(6), **kw)
        self.value_fn, self.toggle = value_fn, toggle
        left = BoxLayout(orientation="vertical")
        left.add_widget(make_label(title, 13, TEXT, bold=True))
        self.sub = make_label("", 10.5, MUTED)
        left.add_widget(self.sub)
        self.add_widget(left)
        self.val_lbl = make_label("", 12, CYAN, bold=True, halign="right",
                                size_hint_x=None, width=dp(70))
        self.val_lbl.size_hint_x = None
        self.val_lbl.width = dp(70)
        self.add_widget(self.val_lbl)
        self.refresh()

    def refresh(self):
        v = self.value_fn()
        if self.toggle:
            self.sub.text = ""
            self.val_lbl.text = "ON" if v else "OFF"
            self.val_lbl.color = CYAN if v else MUTED
        else:
            self.sub.text = str(v)
            self.val_lbl.text = ">"
            self.val_lbl.color = MUTED

    def on_press(self):
        self.border_color.rgba = (*CYAN, 1)

    def on_release(self):
        self.border_color.rgba = BORDER


def _head(text):
    return make_label(text, 11, CYAN, bold=True, height=24)


class AppPart33:

    # ------------------------------------------------------------ settings list
    def open_settings(self):
        s = self.settings
        sheet = ModalView(size_hint=(0.96, 0.92), background_color=(0, 0, 0, 0.6),
                          background="", auto_dismiss=True)
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(38))
        head.add_widget(make_label("Settings", 18, TEXT, bold=True))
        close = PillButton("Close", size_hint_x=None, width=dp(72))
        close.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(close)
        box.add_widget(head)
        sv = ScrollView()
        body = GridLayout(cols=1, spacing=dp(6), size_hint_y=None, padding=(0, dp(4), 0, dp(20)))
        body.bind(minimum_height=body.setter("height"))
        rows = []

        def refresh_all():
            for r in rows:
                r.refresh()

        def add(title, value_fn, on_tap, toggle=False):
            r = SRow(title, value_fn, toggle=toggle)
            r.bind(on_release=lambda *a: on_tap())
            rows.append(r)
            body.add_widget(r)
            return r

        def label_of(options, key, default):
            cur = s.get(key, default)
            return dict(options).get(cur, str(cur))

        def pick(title, options, key, default, after=None, extra=None):
            def go():
                self._p33_pick(title, options, s.get(key, default),
                               lambda v: (s.__setitem__(key, v), self.save_settings(),
                                          after(v) if after else None, refresh_all()),
                               extra)
            return go

        def flip(key, default, on_cmd=None, off_cmd=None):
            def go():
                new = not s.get(key, default)
                if on_cmd:
                    self.run_command(on_cmd if new else off_cmd)
                    s[key] = new
                else:
                    s[key] = new
                self.save_settings()
                refresh_all()
            return go

        # ---- Awaaz aur baat-cheet ----
        if hasattr(self, "open_setup"):
            body.add_widget(_head("SETUP"))
            add("Setup / Permissions (ek ek tap)", lambda: "Kholo",
                lambda: (sheet.dismiss(), self.open_setup()))
        body.add_widget(_head("AWAAZ AUR BAAT-CHEET"))
        add("Sunne ki zabaan", lambda: label_of(LANG_OPTIONS, "lang", "en-IN"),
            pick("Sunne ki zabaan", LANG_OPTIONS, "lang", "en-IN",
                 after=lambda v: self.language_changed(v)))
        try:
            import affi_part16 as p16
            voices = list(p16.VOICES)
        except Exception:
            voices = [("Aoede", "Aoede")]
        add("AFFI ki awaaz", lambda: label_of(voices, "voice_name", "Aoede"),
            pick("AFFI ki awaaz", voices, "voice_name", "Aoede",
                 after=lambda v: (self._apply_voice() if hasattr(self, "_apply_voice") else None,
                                  self.say("Theek hai, ab main is awaaz mein bolungi.")),
                 extra=("Awaaz test karo", lambda: getattr(self, "_voice_test", lambda: None)())))
        add("Live call (Gemini real-time)", lambda: s.get("live", True),
            flip("live", True, "live on", "live band"), toggle=True)
        add("Ruk kar intezar (pause)",
            lambda: "%.1f second" % (s.get("pause_ms", 1200) / 1000.0),
            pick("Ruk kar intezar", [(m, "%.1f second" % (m / 1000.0)) for m in PAUSES33],
                 "pause_ms", 1200, after=lambda v: self._p30_apply()
                 if hasattr(self, "_p30_apply") else None))
        add("Mic sensitivity", lambda: dict(SENS33).get(s.get("mic_sens", 1), "Normal"),
            pick("Mic sensitivity", SENS33, "mic_sens", 1,
                 after=lambda v: self._p30_apply() if hasattr(self, "_p30_apply") else None))
        add("Bolne ki speed", lambda: s.get("speed", "Normal"),
            pick("Bolne ki speed", [(x, x) for x in SPEEDS33], "speed", "Normal"))
        add("Jawab bol kar sunaye", lambda: s.get("speak", True),
            flip("speak", True), toggle=True)
        add("Sirf 'AFFI' bolne par jawab", lambda: s.get("wake_word", True),
            flip("wake_word", True), toggle=True)
        add("App khulte hi mic on", lambda: s.get("auto_mic", True),
            flip("auto_mic", True), toggle=True)
        add("Screen band par bhi sunna", lambda: s.get("ear", True),
            flip("ear", True, "background on", "background band"), toggle=True)
        add("Gemini kaan (behtar sunna)", lambda: s.get("gemini_ear", True),
            flip("gemini_ear", True, "gemini kaan on", "gemini kaan band"), toggle=True)
        add("Termux: install/output screen par dikhao", lambda: s.get("tx_show", False),
            flip("tx_show", False), toggle=True)
        add("Floating bubble", lambda: s.get("bubble", True),
            flip("bubble", True, "bubble on", "bubble band"), toggle=True)

        # ---- Dikhawa ----
        body.add_widget(_head("DIKHAWA"))
        themes = [(n, n) for n in _base.THEME_NAMES]
        add("Theme / rang", lambda: s.get("theme", "Navy"),
            pick("Theme / rang", themes, "theme", "Navy",
                 after=lambda v: setattr(self.heard_lbl, "text",
                                         "> theme '%s' agli baar app kholne par lagegi" % v)))
        add("Har baar naya rang", lambda: s.get("theme_auto", True),
            flip("theme_auto", True), toggle=True)
        try:
            moods = [(m, m) for m in MOODS.keys()]
        except Exception:
            moods = []
        if moods:
            add("Mood (andaaz)", lambda: getattr(self, "mood", "Assistant"),
                lambda: self._p33_pick("Mood (andaaz)", moods, getattr(self, "mood", "Assistant"),
                                       lambda v: (self.set_mood(v), refresh_all())))

        # ---- Aap aur yaadein ----
        body.add_widget(_head("AAP AUR YAADEIN"))
        add("Aapka naam", lambda: s.get("name", "Aftab"), lambda: self._p33_name(refresh_all))
        add("Gemini key", lambda: self.mask(getattr(self, "own_key", self.get_key)()),
            lambda: (sheet.dismiss(), self.open_key_sheet()))
        add("GitHub token (optional)",
            lambda: self.mask(s.get("gh_token", "")) if s.get("gh_token") else "(khaali - public repos)",
            lambda: self._ask_text("GitHub token", "ghp_... (private repos / zyada limit)",
                                   lambda v: (s.__setitem__("gh_token", v.strip()),
                                              self.save_settings(), refresh_all())))
        add("Yaadein", lambda: "%d baatein" % len(getattr(self, "memories", [])),
            lambda: self._p33_memory(refresh_all))
        add("Chat history mitao", lambda: "%d lines" % len(getattr(self, "history", [])),
            lambda: self._p33_clear_chat(refresh_all))

        # ---- Tools aur system ----
        body.add_widget(_head("TOOLS AUR SYSTEM"))
        add("Saare tools", lambda: "Weather, namaz, EMI, kharcha ...",
            lambda: (sheet.dismiss(), self.tools_menu()))
        add("Self test (sab check)", lambda: "Mic, awaaz, key, internet",
            lambda: (sheet.dismiss(), self.self_test()))
        add("Update check", lambda: "Naya AFFI hai?",
            lambda: (sheet.dismiss(), self._p20_check(quiet=False)) if hasattr(self, "_p20_check")
            else None)
        body.add_widget(make_label("AFFI - ShutUp ne banayi hai", 12, MUTED, halign="center",
                                   height=34))
        sv.add_widget(body)
        box.add_widget(sv)
        sheet.add_widget(box)
        sheet.open()

    # ------------------------------------------------------------ helpers
    def _p33_pick(self, title, options, current, on_pick, extra=None):
        """Small list sheet: tap an option to choose it."""
        sheet = ModalView(size_hint=(0.92, 0.82), background_color=(0, 0, 0, 0.7),
                          background="", auto_dismiss=True)
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label(title, 19, TEXT, bold=True, height=34))
        sv = ScrollView()
        col = GridLayout(cols=1, spacing=dp(6), size_hint_y=None)
        col.bind(minimum_height=col.setter("height"))
        for val, label in options:
            on = (val == current)
            r = Card(radius=14, orientation="horizontal", size_hint_y=None, height=dp(50),
                     padding=(dp(14), 0))
            btn = ButtonBehavior.__new__(type("PickRow", (ButtonBehavior, Card), {}))
            btn = type("PickRow", (ButtonBehavior, Card), {})(
                radius=14, orientation="horizontal", size_hint_y=None, height=dp(50),
                padding=(dp(14), 0))
            btn.add_widget(make_label(label, 15, TEXT, bold=on))
            tick = make_label("OK" if on else "", 14, CYAN, bold=True, halign="right",
                              size_hint_x=None, width=dp(40))
            tick.size_hint_x = None
            tick.width = dp(40)
            btn.add_widget(tick)
            if on:
                btn.border_color.rgba = (*CYAN, 1)

            def chosen(_b, val=val):
                sheet.dismiss()
                on_pick(val)
            btn.bind(on_release=chosen)
            col.add_widget(btn)
        sv.add_widget(col)
        box.add_widget(sv)
        if extra:
            ex = PillButton(extra[0], size_hint_y=None, height=dp(48))
            ex.bind(on_release=lambda *a: extra[1]())
            box.add_widget(ex)
        sheet.add_widget(box)
        sheet.open()

    def _p33_name(self, done):
        try:
            self._ask_text("Aapka naam", "naam likhein", lambda n: self._p33_name_set(n, done))
        except Exception:
            pass

    def _p33_name_set(self, n, done):
        n = n.strip() or "Aftab"
        self.settings["name"] = n
        self.save_settings()
        try:
            self.name_lbl.text = n
            self.heard_lbl.text = "> naam save: " + n
        except Exception:
            pass
        done()

    def _p33_memory(self, done):
        mem = getattr(self, "memories", [])
        sheet = ModalView(size_hint=(0.9, None), height=dp(250), background_color=(0, 0, 0, 0.7),
                          background="", auto_dismiss=True)
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label("Yaadein (%d)" % len(mem), 19, TEXT, bold=True, height=34))
        see = PillButton("Dekho", size_hint_y=None, height=dp(48))
        see.bind(on_release=lambda *a: (sheet.dismiss(), self.show_text(
            "AFFI ko yaad hai", "\n".join("- " + m for m in mem) or "Abhi kuch yaad nahi.")))
        wipe = PillButton("Sab mitao", size_hint_y=None, height=dp(48))

        def do_wipe(*a):
            self.memories = []
            self.save_json("affi_memory.json", self.memories)
            self.heard_lbl.text = "> saari yaadein mit gayin"
            sheet.dismiss()
            done()
        wipe.bind(on_release=do_wipe)
        box.add_widget(see)
        box.add_widget(wipe)
        sheet.add_widget(box)
        sheet.open()

    def _p33_clear_chat(self, done):
        self.history = []
        self.save_json("affi_chat.json", self.history)
        self.heard_lbl.text = "> chat history mit gayi"
        done()
