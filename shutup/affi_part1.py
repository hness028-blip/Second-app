# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
from affi_base import *  # noqa
from affi_widgets import *  # noqa


class AppPart1:
    def build(self):
        # SAFE MODE: if anything fails while starting, show the error on screen
        # (and save it) instead of closing the app.
        try:
            return self.build_main()
        except Exception:
            import traceback as _tb
            err = _tb.format_exc()
            try:
                write_crash(err)
            except Exception:
                pass
            Window.clearcolor = (0.05, 0.05, 0.08, 1)
            box = BoxLayout(orientation="vertical", padding=dp(14), spacing=dp(10))
            box.add_widget(Label(text="AFFI start nahi ho payi. Is screen ka screenshot bhejein:",
                                 size_hint_y=None, height=dp(60), font_size=sp(16),
                                 color=(1, 0.6, 0.6, 1)))
            sv = ScrollView()
            ti = TextInput(text=err, readonly=True, font_size=sp(12), size_hint_y=None,
                           background_color=(0, 0, 0, 1), foreground_color=(1, 1, 1, 1))
            ti.bind(minimum_height=ti.setter("height"))
            sv.add_widget(ti)
            box.add_widget(sv)
            return box


    def build_main(self):
        self.title = ASSISTANT_NAME
        self.recognizer = None
        self.listener = None
        self.listening_on = True
        self.battery_pct = 0
        self.mood = DEFAULT_MOOD
        self.tts = None
        self.sheet = None
        self.webview = None
        self.webview_open = False
        self.busy = False
        self.chat_open = False
        self.code_open = False
        self.app_list = None
        self.last_sms = []
        self.history = []
        self.store = JsonStore(os.path.join(self.user_data_dir, "affi.json"))
        self.settings = self.load_settings()
        apply_theme(self.settings["theme"])
        self.history = self.load_json("affi_chat.json", [])
        self.memories = self.load_json("affi_memory.json", [])
        self.listening_on = bool(self.settings["auto_mic"])

        root = BoxLayout(orientation="vertical",
                         padding=(dp(18), dp(14), dp(18), dp(10)), spacing=dp(10))

        # top bar
        top = BoxLayout(size_hint_y=None, height=dp(44), spacing=dp(8))
        self.set_btn = PillButton("Settings", size_hint_x=None, width=dp(104))
        self.set_btn.bind(on_release=lambda *a: self.open_settings())
        top.add_widget(self.set_btn)
        top.add_widget(make_label(ASSISTANT_NAME, 22, TEXT, bold=True, halign="center"))
        self.mute_btn = PillButton("Mute" if self.settings.get("speak", True) else "Unmute",
                                   size_hint_x=None, width=dp(92))
        self.mute_btn.bind(on_release=lambda *a: self.toggle_mute())
        top.add_widget(self.mute_btn)
        self.mood_btn = PillButton("Mood", size_hint_x=None, width=dp(84))
        self.mood_btn.bind(on_release=lambda *a: self.open_mood_sheet())
        top.add_widget(self.mood_btn)
        root.add_widget(top)

        # greeting + battery card
        head = BoxLayout(size_hint_y=None, height=dp(96), spacing=dp(10))
        greet = BoxLayout(orientation="vertical")
        self.greet_lbl = make_label("", 18, MUTED)
        greet.add_widget(self.greet_lbl)
        self.name_lbl = make_label(self.settings["name"], 32, TEXT, bold=True)
        greet.add_widget(self.name_lbl)
        self.mic_state_lbl = make_label("Microphone starting...", 14, MUTED)
        greet.add_widget(self.mic_state_lbl)
        head.add_widget(greet)
        self.batt_card = StatCard("Battery", size_hint_x=None, width=dp(120))
        head.add_widget(self.batt_card)
        root.add_widget(head)

        # core ring with center text
        core = FloatLayout()
        self.ring = CoreRing(size_hint=(1, 1), pos_hint={"x": 0, "y": 0})
        core.add_widget(self.ring)
        center = BoxLayout(orientation="vertical", size_hint=(0.6, 0.56),
                           pos_hint={"center_x": 0.5, "center_y": 0.5})
        center.add_widget(make_label("AI ASSISTANT", 10, MUTED,
                                     halign="center", font=MONO))
        center.add_widget(make_label(gradient_text("AFFI"), 30, bold=True,
                                     halign="center", markup=True))
        self.clock_core = make_label("", 16, TEXT, halign="center", font=MONO)
        center.add_widget(self.clock_core)
        self.status_lbl = make_label("S T A R T I N G", 12, MUTED,
                                     halign="center", font=MONO)
        center.add_widget(self.status_lbl)
        core.add_widget(center)
        root.add_widget(core)

        # last heard / AFFI's answer: a box you can scroll to read it all.
        # Double tap the box to read the answer full screen (with Copy).
        ans_box = Card(radius=16, size_hint_y=None, height=dp(130),
                       padding=(dp(10), dp(8)))
        ans_scroll = ScrollView(do_scroll_x=False, bar_width=dp(4))
        self.heard_lbl = Label(text="> say: open youtube", font_size=sp(15),
                               color=TEXT, font_name=MONO, halign="left",
                               valign="top", size_hint_y=None)
        self.heard_lbl.bind(
            width=lambda w, v: setattr(w, "text_size", (v, None)),
            texture_size=lambda w, v: setattr(w, "height", max(v[1], dp(112))),
            text=lambda *a: setattr(ans_scroll, "scroll_y", 1))
        ans_scroll.add_widget(self.heard_lbl)
        ans_box.add_widget(ans_scroll)

        def ans_tap(w, touch):
            if w.collide_point(*touch.pos) and touch.is_double_tap:
                self.show_text("AFFI", self.heard_lbl.text.lstrip("> "), copy=True)
                return True
            return False
        ans_box.bind(on_touch_down=ans_tap)
        root.add_widget(ans_box)

        # type a message (works even without mic)
        typebar = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        self.input = TextInput(hint_text="Type: website banao / code likho / koi baat",
                               multiline=False, font_size=sp(14),
                               background_color=CARD, foreground_color=TEXT,
                               hint_text_color=MUTED, cursor_color=(*CYAN, 1),
                               padding=(dp(12), dp(14)))
        self.input.bind(on_text_validate=lambda *a: self.send_typed())
        typebar.add_widget(self.input)
        send = PillButton("Send", size_hint_x=None, width=dp(80))
        send.bind(on_release=lambda *a: self.send_typed())
        typebar.add_widget(send)
        root.add_widget(typebar)

        # quick app buttons
        quick = BoxLayout(size_hint_y=None, height=dp(52), spacing=dp(10))
        for label, fn in (("Chat", self.open_chat), ("Coding", self.open_coding),
                          ("Calculator", self.open_calc)):
            btn = PillButton(label)
            btn.bind(on_release=lambda b, f=fn: f())
            quick.add_widget(btn)
        root.add_widget(quick)

        # stat cards
        # one row only, so the answer box above has room (time is in the ring)
        grid = GridLayout(cols=3, spacing=dp(10), size_hint_y=None, height=dp(82))
        self.time_card = StatCard("Time")
        self.date_card = StatCard("Today")
        self.health_card = StatCard("Health")
        self.temp_card = StatCard("Temp")
        self.ram_card = StatCard("RAM")
        self.storage_card = StatCard("Storage")
        for c in (self.health_card, self.temp_card, self.ram_card):
            grid.add_widget(c)
        root.add_widget(grid)

        # mic button
        bottom = FloatLayout(size_hint_y=None, height=dp(84))
        self.mic_btn = MicButton(size_hint=(None, None), size=(dp(76), dp(76)),
                                 pos_hint={"center_x": 0.5, "center_y": 0.5})
        self.mic_btn.bind(on_release=self.toggle_mic)
        if not self.listening_on:
            Clock.schedule_once(lambda dt: (self.mic_btn.set_active(False),
                                            self.set_status("OFF")), 0)
        bottom.add_widget(self.mic_btn)
        root.add_widget(bottom)

        Clock.schedule_interval(self.update_clock, 1)
        Clock.schedule_interval(self.update_stats, 5)
        self.update_clock(0)
        self.update_stats(0)

        if ANDROID:
            self.init_tts()
            request_permissions([Permission.RECORD_AUDIO, Permission.READ_CONTACTS,
                                 Permission.CALL_PHONE, Permission.SEND_SMS,
                                 Permission.READ_SMS], self.on_permissions)
        else:
            self.set_status("NOT ON ANDROID")
        Clock.schedule_once(lambda dt: self.set_mood(self.mood, speak=False), 0)
        Window.bind(on_keyboard=self.on_key)
        Clock.schedule_once(lambda dt: self.check_key(), 1.5)
        return root


    def check_key(self):
        if not self.get_key():
            self.heard_lbl.text = "> upar Key dabaa ke Gemini key daaliye"


    # ---------- moods ----------
    def open_mood_sheet(self):
        sheet = ModalView(size_hint=(1, None), height=dp(560),
                          pos_hint={"x": 0, "y": 0},
                          background_color=(0, 0, 0, 0.55),
                          background="", auto_dismiss=True)
        box = Card(orientation="vertical", radius=26, fill=SHEET,
                   padding=(dp(20), dp(16)), spacing=dp(10))
        box.add_widget(make_label(f"Choose {ASSISTANT_NAME}'s Mood", 22, TEXT,
                                  bold=True, height=34))
        box.add_widget(make_label("Tunes voice energy, tone, and personality",
                                  14, MUTED, height=22))
        for name, m in MOODS.items():
            active = name == self.mood
            c = m["color"]
            row = MoodRow(name, m["desc"], c, active)
            row.bind(on_release=lambda r, n=name: self.pick_mood(n))
            box.add_widget(row)
        sheet.add_widget(box)
        self.sheet = sheet
        sheet.open()


    def pick_mood(self, name):
        if self.sheet:
            self.sheet.dismiss()
            self.sheet = None
        self.set_mood(name)


    def set_mood(self, name, speak=True):
        self.mood = name
        m = MOODS[name]
        c = m["color"]
        self.mood_btn.children[0].text = name if len(name) <= 9 else name[:8]
        self.mood_btn.border_color.rgba = (*c, 1)
        self.ring.accent = c
        if speak:
            self.say(m["hello"])


    def reply(self, key, **kw):
        text = MOODS[self.mood][key].format(**kw)
        self.say(text)


    # ---------- mute / unmute AFFI's voice ----------
    def toggle_mute(self):
        on = not self.settings.get("speak", True)
        self.settings["speak"] = on
        self.save_settings()
        self.mute_btn.text = "Mute" if on else "Unmute"
        if not on:
            try:
                if self.tts is not None:
                    self.tts.stop()            # stop talking right now
            except Exception:
                pass
            self.heard_lbl.text = "> AFFI mute: ab sirf likh ke jawab degi"
        else:
            self.heard_lbl.text = "> AFFI unmute: ab bol ke jawab degi"


    # ---------- text to speech ----------
    def init_tts(self):
        try:
            self.tts = TextToSpeech(PythonActivity.mActivity, None)
        except Exception:
            self.tts = None


    def say(self, text):
        self.heard_lbl.text = "> " + text
        if not ANDROID or self.tts is None or not self.settings.get("speak", True):
            return
        try:
            m = MOODS[self.mood]
            lang = self.settings.get("lang", "en-IN")
            if lang.startswith("en"):
                self.tts.setLanguage(Locale("en", "IN"))
            else:
                self.tts.setLanguage(Locale("hi", "IN"))
            rate = {"Slow": 0.8, "Normal": 1.0, "Fast": 1.25}.get(
                self.settings.get("speed", "Normal"), 1.0)
            self.tts.setPitch(float(m["pitch"]))
            self.tts.setSpeechRate(float(m["speed"]) * rate)
            self.tts.speak(text, TextToSpeech.QUEUE_FLUSH, None, "affi")
        except Exception:
            pass


    # ---------- saved files ----------
    def load_json(self, name, default):
        try:
            with open(os.path.join(self.user_data_dir, name), encoding="utf-8") as f:
                return json.load(f)
        except Exception:
            return default


    def save_json(self, name, data):
        try:
            os.makedirs(self.user_data_dir, exist_ok=True)
            with open(os.path.join(self.user_data_dir, name), "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False)
        except Exception:
            pass


    def load_settings(self):
        d = {"name": "Aftab", "theme": "Navy", "lang": "en-IN", "speed": "Normal",
             "speak": True, "auto_mic": True}
        d.update(self.load_json("affi_settings.json", {}))
        return d


    def save_settings(self):
        self.save_json("affi_settings.json", self.settings)


    # ---------- memory ----------
    def take_memories(self, answer):
        found = re.findall(r"\[\[\s*YAAD\s*:\s*(.*?)\]\]", answer, re.I | re.S)
        for fact in found:
            fact = " ".join(fact.split())
            if fact and fact not in self.memories:
                self.memories.append(fact)
        if found:
            self.memories = self.memories[-60:]
            self.save_json("affi_memory.json", self.memories)
        return re.sub(r"\[\[\s*YAAD\s*:.*?\]\]", "", answer, flags=re.I | re.S).strip()
