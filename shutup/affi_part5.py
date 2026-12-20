# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
from affi_base import *  # noqa
from affi_widgets import *  # noqa


class AppPart5:
    def show_text(self, title, text, copy=False):
        sheet = ModalView(size_hint=(0.95, 0.85), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label(title, 20, TEXT, bold=True, height=30))
        sv = ScrollView()
        ti = TextInput(text=text, readonly=True, font_name=MONO, font_size=sp(12),
                       background_color=(0.02, 0.03, 0.06, 1),
                       foreground_color=(0.6, 1, 0.7, 1), size_hint_y=None)
        ti.bind(minimum_height=ti.setter("height"))
        sv.add_widget(ti)
        box.add_widget(sv)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        if copy:
            cp = PillButton("Copy")

            def do_copy(*a):
                Clipboard.copy(text)
                self.heard_lbl.text = "> code copy ho gaya"
            cp.bind(on_release=do_copy)
            row.add_widget(cp)
        close = PillButton("Close")
        close.bind(on_release=lambda *a: sheet.dismiss())
        row.add_widget(close)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()


    def on_key(self, window, key, *args):
        # Android back button closes the website view
        if key == 27 and self.webview_open:
            self.hide_html()
            return True
        return False


    # ---------- updates ----------
    def update_clock(self, dt):
        now = datetime.datetime.now()
        h = now.hour
        if 5 <= h < 12:
            g = "Good morning,"
        elif 12 <= h < 17:
            g = "Good afternoon,"
        elif 17 <= h < 21:
            g = "Good evening,"
        else:
            g = "Good night,"
        self.greet_lbl.text = g
        self.clock_core.text = now.strftime("%I:%M:%S %p")
        self.time_card.value.text = now.strftime("%I:%M")
        self.time_card.sub.text = now.strftime("%p")
        self.date_card.value.text = now.strftime("%d")
        self.date_card.sub.text = now.strftime("%a, %b")


    def update_stats(self, dt):
        if ANDROID:
            try:
                activity = PythonActivity.mActivity
                st = activity.registerReceiver(
                    None, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                level = st.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
                scale = st.getIntExtra(BatteryManager.EXTRA_SCALE, 100)
                health = st.getIntExtra(BatteryManager.EXTRA_HEALTH, 1)
                temp = st.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) / 10.0
                plugged = st.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)
                pct = int(level * 100 / scale) if scale else level
                self.battery_pct = pct
                self.ring.battery = pct
                self.batt_card.value.text = f"{pct}%"
                self.batt_card.sub.text = "Charging" if plugged else "On battery"
                self.health_card.value.text = HEALTH_NAMES.get(health, "Unknown")
                self.health_card.sub.text = "Battery"
                self.temp_card.value.text = f"{temp:.0f}°C"
                self.temp_card.sub.text = "Battery temp"
            except Exception:
                self.batt_card.value.text = "--"
        else:
            self.ring.battery = 72
            self.batt_card.value.text = "72%"

        try:
            info = {}
            with open("/proc/meminfo") as f:
                for line in f:
                    k, v = line.split(":")
                    info[k] = int(v.split()[0])
            total = info["MemTotal"] / 1048576
            free = info.get("MemAvailable", info["MemFree"]) / 1048576
            self.ram_card.value.text = f"{total - free:.1f}G"
            self.ram_card.sub.text = f"of {total:.0f} GB"
        except Exception:
            self.ram_card.value.text = "--"

        try:
            path = "/storage/emulated/0" if ANDROID else "/"
            s = os.statvfs(path)
            total = s.f_blocks * s.f_frsize / 1e9
            free = s.f_bavail * s.f_frsize / 1e9
            self.storage_card.value.text = f"{free:.0f}G"
            self.storage_card.title.text = "Free"
            self.storage_card.sub.text = f"of {total:.0f} GB"
        except Exception:
            self.storage_card.value.text = "--"


    def set_status(self, text):
        self.status_lbl.text = " ".join(text)
        self.ring.listening = text == "LISTENING"
        if text == "LISTENING":
            self.mic_state_lbl.text = "Listening..."
        elif text == "OFF":
            self.mic_state_lbl.text = "Microphone muted"


    # ---------- microphone ----------
    def on_permissions(self, permissions, grants):
        audio_ok = True
        for perm, g in zip(permissions, grants):
            if "RECORD_AUDIO" in str(perm):
                audio_ok = bool(g)
        if audio_ok:
            Clock.schedule_once(lambda dt: self.start_listening(), 0.5)
        else:
            Clock.schedule_once(lambda dt: self.set_status("NO PERMISSION"))


    @run_on_ui_thread
    def start_listening(self):
        if not ANDROID or not self.listening_on:
            return
        activity = PythonActivity.mActivity
        if self.recognizer is None:
            if not SpeechRecognizer.isRecognitionAvailable(activity):
                self.set_status("NO SPEECH")
                self.mic_state_lbl.text = "Speech service nahi mili"
                self.heard_lbl.text = "> Google app install / update karein (mic ke liye)"
                return
            self.recognizer = SpeechRecognizer.createSpeechRecognizer(activity)
            self.listener = VoiceListener(self)
            self.recognizer.setRecognitionListener(self.listener)
        intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE, self.mic_lang()
                        if hasattr(self, "mic_lang") else self.settings.get("lang", "en-IN"))
        intent.putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
        intent.putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, True)
        if getattr(self, "_p55_offline", False):
            try:     # no internet: use the phone's offline speech pack if it has one
                intent.putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, True)
            except Exception:
                pass
        self.recognizer.startListening(intent)

    MIC_ERRORS = {1: "network timeout", 2: "internet nahi", 3: "mic audio error",
                  4: "server error", 5: "client error", 6: "kuch suna nahi",
                  7: "samajh nahi aaya", 8: "mic busy", 9: "mic permission nahi",
                  10: "too many requests", 11: "server disconnect",
                  12: "zabaan support nahi", 13: "zabaan download nahi"}

    def on_mic_error(self, code):
        msg = self.MIC_ERRORS.get(code, "error %d" % code)
        if code in (6, 7):                      # silence / not understood: just listen again
            self.mic_state_lbl.text = "Listening..."
            Clock.schedule_once(lambda dt: self.restart_listening(), 0.3)
            return
        self.mic_state_lbl.text = "Mic: " + msg
        self.heard_lbl.text = "> mic error %d: %s" % (code, msg)
        if code in (12, 13) and self.settings.get("lang") != "en-IN":
            self.settings["lang"] = "en-IN"       # fall back to a language that works
            self.save_settings()
            self.heard_lbl.text = "> ye zabaan mic pe nahi chali, English (India) laga di"
        if code == 9:
            return                              # no permission: stop trying
        if code in (5, 8):                      # recognizer stuck: make a fresh one
            try:
                self.recognizer.destroy()
            except Exception:
                pass
            self.recognizer = None
        Clock.schedule_once(lambda dt: self.restart_listening(), 1.5)


    @run_on_ui_thread
    def stop_listening(self):
        if self.recognizer is not None:
            self.recognizer.cancel()


    def restart_listening(self):
        if self.listening_on and not self.busy:
            self.start_listening()


    def toggle_mic(self, *args):
        self.listening_on = not self.listening_on
        self.mic_btn.set_active(self.listening_on)
        if self.listening_on:
            self.start_listening()
        else:
            self.ring.level = 0
            self.set_status("OFF")
            self.stop_listening()


    # ---------- commands ----------
    def on_heard(self, text):
        text = (text or "").lower().strip()
        delay = 0.5
        if text:
            self.heard_lbl.text = "> " + text
            self.run_command(text)
            delay = 3.0  # let the voice reply finish before listening again
        Clock.schedule_once(lambda dt: self.restart_listening(), delay)


    def run_command(self, text, original=None):
        original = original or text
        # switch mood by voice: "girlfriend mode", "hype mode", ...
        for name in MOODS:
            if name.lower() in text and ("mode" in text or "mood" in text):
                self.set_mood(name)
                return
        short = len(text.split()) <= 4 and not any(w in text for w in SITE_WORDS + CODE_WORDS)
        if short and ("time" in text or "tym" in text or "waqt" in text):
            self.reply("time", time=datetime.datetime.now().strftime("%I:%M %p"))
            return
        if short and "battery" in text:
            self.reply("battery", batt=self.battery_pct)
            return
        is_ai_task = any(w in text for w in SITE_WORDS + CODE_WORDS)
        # quick maths: "25 into 4", "100 / 5"
        expr = self.words_to_math(text)
        if expr:
            try:
                val = safe_calc(expr)
                self.say("%s ka jawab %s hai." % (expr, fmt_num(val)))
                return
            except Exception:
                pass
        if not is_ai_task and len(text.split()) <= 5:
            for w in ("band kar do", "band karo", "band kro", "close karo", "close kar do",
                      "close ", "band "):
                if w in text + " ":
                    name = text
                    for x in ("band kar do", "band karo", "band kro", "close karo",
                              "close kar do", "close", "band", "app", "ko", "ki"):
                        name = name.replace(x, " ")
                    if name.strip():
                        self.close_app(name.strip())
                        return
            for name, package in APPS.items():
                if name in text:
                    self.open_app(name, package)
                    return
            for w in ("open ", "kholo", "khol do", "khol "):
                if w in text + " ":
                    name = text.replace("kholo", "").replace("khol do", "").replace(
                        "khol", "").replace("open", "").replace("app", "").strip()
                    if name and self.open_any_app(name):
                        return
        # everything else goes to the AI brain
        self.ask_ai(original)


    def on_pause(self):
        return True


    def on_resume(self):
        self.restart_listening()

    def pick_models(self, key, ctx):
        """Ask Google once which text models this key may use; newest flash first."""
        if getattr(self, "_models", None):
            return self._models
        found = []
        try:
            req = urllib.request.Request(
                "https://generativelanguage.googleapis.com/v1beta/models?pageSize=200",
                headers={"x-goog-api-key": key})
            with urllib.request.urlopen(req, timeout=10, context=ctx) as r:
                data = json.loads(r.read().decode("utf-8"))
            skip = ("tts", "image", "live", "audio", "embed", "transcribe", "robot",
                    "banana", "omni", "computer", "research", "antigravity", "lyria")
            for m in data.get("models", []):
                name = m.get("name", "").replace("models/", "")
                methods = m.get("supportedGenerationMethods", [])
                if ("generateContent" in methods and "flash" in name
                        and not any(w in name for w in skip)):
                    found.append(name)
        except Exception:
            found = []
        known = [m for m in GEMINI_MODELS if m in found]
        rest = sorted((m for m in found if m not in known), reverse=True)
        models = known + rest
        if models:
            self._models = models[:6]
            return self._models
        return GEMINI_MODELS           # list could not be loaded: try the defaults
