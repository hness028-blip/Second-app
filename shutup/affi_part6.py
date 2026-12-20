# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
# This part: opening / closing apps, and the Self Test screen.
from affi_base import *  # noqa
from affi_widgets import *  # noqa


if ANDROID:
    class TTSReady(PythonJavaClass):
        __javainterfaces__ = ["android/speech/tts/TextToSpeech$OnInitListener"]
        __javacontext__ = "app"

        def __init__(self, app):
            super().__init__()
            self.app = app

        @java_method("(I)V")
        def onInit(self, status):
            self.app.tts_status = int(status)        # 0 = ready, -1 = failed
            Clock.schedule_once(lambda dt: self.app.tts_ready())


class AppPart6:

    # ---------- open an app (with fallbacks) ----------
    def open_app(self, name, package):
        if not ANDROID:
            return False
        try:
            activity = PythonActivity.mActivity
            pm = activity.getPackageManager()
            intent = pm.getLaunchIntentForPackage(package)
            if intent is None:
                # fallback: find the app's launcher screen ourselves
                main = Intent(Intent.ACTION_MAIN)
                main.addCategory(Intent.CATEGORY_LAUNCHER)
                main.setPackage(package)
                lst = pm.queryIntentActivities(main, 0)
                if lst is not None and lst.size() > 0:
                    ai = lst.get(0).activityInfo
                    intent = Intent(Intent.ACTION_MAIN)
                    intent.addCategory(Intent.CATEGORY_LAUNCHER)
                    intent.setClassName(ai.packageName, ai.name)
            if intent is None:
                self.say("%s phone mein nahi mili." % name.capitalize())
                return False
            intent.addFlags(0x10000000 | 0x00200000)   # NEW_TASK | RESET_TASK_IF_NEEDED
            self.reply("open", app=name.capitalize())
            self._start_ui(intent)
            return True
        except Exception as e:
            self.heard_lbl.text = "> open error: " + str(e)[:70]
            return False

    @run_on_ui_thread
    def _start_ui(self, intent):
        try:
            PythonActivity.mActivity.startActivity(intent)
        except Exception as e:
            Clock.schedule_once(lambda dt: setattr(
                self.heard_lbl, "text", "> start error: " + str(e)[:70]))

    # ---------- close an app ----------
    def find_package(self, name):
        name = name.lower().strip()
        if self.app_list is None:
            self.app_list = self.load_apps()
        best = None
        for label, pkg in (self.app_list or {}).items():
            if label == name:
                return label, pkg
            if name in label or label in name:
                if best is None or len(label) < len(best[0]):
                    best = (label, pkg)
        if not best:
            for k, pkg in APPS.items():
                if k in name:
                    best = (k, pkg)
        return best

    def close_app(self, name):
        """Android does not let one app force-close another. What we can do:
        go to the home screen (so the app leaves the screen) and then stop its
        background process. Most phones allow this."""
        found = self.find_package(name)
        if not found:
            self.say("%s naam ki app nahi mili." % name)
            return
        label, pkg = found
        if not ANDROID:
            return
        try:
            self.go_home()
        except Exception:
            pass

        def kill(dt):
            try:
                am = PythonActivity.mActivity.getSystemService("activity")
                am.killBackgroundProcesses(pkg)
                self.heard_lbl.text = "> %s band kar di" % label
            except Exception as e:
                self.heard_lbl.text = "> close error: " + str(e)[:60]
        Clock.schedule_once(kill, 1.0)
        self.say("%s band kar raha hoon." % label.capitalize())

    # ---------- self test ----------
    def self_test(self):
        lines = ["AFFI SELF TEST  " + datetime.datetime.now().strftime("%d %b %H:%M"), ""]

        def add(ok, title, detail=""):
            lines.append(("[OK]  " if ok else "[XX]  ") + title + ("  - " + detail if detail else ""))

        if not ANDROID:
            add(False, "Android", "ye test sirf phone pe chalta hai")
        else:
            try:
                Build = autoclass("android.os.Build")
                Version = autoclass("android.os.Build$VERSION")
                add(True, "Phone", "%s %s, Android SDK %d" % (Build.MANUFACTURER, Build.MODEL,
                                                             Version.SDK_INT))
            except Exception as e:
                add(False, "Phone info", str(e)[:60])

            # permissions
            try:
                from android.permissions import check_permission
                for p in ("RECORD_AUDIO", "READ_CONTACTS", "CALL_PHONE", "READ_SMS", "SEND_SMS"):
                    add(check_permission("android.permission." + p), "Permission " + p)
            except Exception as e:
                add(False, "Permissions", str(e)[:60])

            # speech
            try:
                avail = SpeechRecognizer.isRecognitionAvailable(PythonActivity.mActivity)
                add(bool(avail), "Speech service (Google)",
                    "theek hai" if avail else "Google app install/update karein")
            except Exception as e:
                add(False, "Speech service", str(e)[:60])
            add(self.recognizer is not None, "Mic recognizer bana",
                "lang=%s, mic=%s, busy=%s" % (self.settings.get("lang"),
                                               "on" if self.listening_on else "off", self.busy))
            vol, mx = self.media_volume()
            add(self.tts is not None and getattr(self, "tts_status", None) == 0,
                "Bolne wali awaaz (TTS)", "status=%s, voice=%s" % (
                    getattr(self, "tts_status", None), getattr(self, "tts_lang", "?")))
            add(bool(vol), "Media volume", "%s / %s" % (vol, mx))
            self._speak("Self test chal raha hai. Kya aap meri awaaz sun rahe hain?", 0)

            # apps
            try:
                self.app_list = self.load_apps()
                add(len(self.app_list) > 0, "Apps ki list", "%d apps mili" % len(self.app_list))
                pm = PythonActivity.mActivity.getPackageManager()
                yt = pm.getLaunchIntentForPackage("com.google.android.youtube")
                add(yt is not None, "YouTube khul sakti hai")
                wa = pm.getLaunchIntentForPackage("com.whatsapp")
                add(wa is not None, "WhatsApp khul sakti hai")
            except Exception as e:
                add(False, "Apps", str(e)[:60])

        key = self.get_key()
        add(len(key) > 20, "Gemini key", ("%s... (%d akshar)" % (key[:4], len(key))) if key else "nahi hai")
        add(True, "Settings", ", ".join("%s=%s" % kv for kv in self.settings.items()
                                         if kv[0] != "code_lang"))
        try:
            with open(os.path.join(self.user_data_dir, "affi_crash.txt"), encoding="utf-8") as f:
                crash = f.read().strip().splitlines()
            add(False, "Aakhri error", " | ".join(crash[-3:])[:200])
        except Exception:
            add(True, "Koi purana error nahi")

        lines.append("")
        lines.append("Internet / Gemini test chal raha hai...")
        self.test_text = lines
        self.show_text("Self Test", "\n".join(lines), copy=True)
        if key:
            threading.Thread(target=self._test_gemini, args=(key,), daemon=True).start()

    def _test_gemini(self, key):
        import time
        out = []
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()
        self._models = None
        t0 = time.time()
        try:
            models = self.pick_models(key, ctx)
            out.append("[OK]  Models (%.1fs): %s" % (time.time() - t0, ", ".join(models[:5])))
        except Exception as e:
            models = GEMINI_MODELS
            out.append("[XX]  Models list: " + str(e)[:100])
        t0 = time.time()
        try:
            ans = self._call_gemini(key, "Reply with one word.",
                                    [{"role": "user", "parts": [{"text": "Say OK"}]}],
                                    max_wait=40, fast=True)
            self._spoke_stream = False
            out.append("[OK]  Gemini jawab (%.1fs): %s" % (time.time() - t0, ans[:40]))
        except Exception as e:
            out.append("[XX]  Gemini (%.1fs): %s" % (time.time() - t0, " ".join(str(e).split())[:220]))
        text = "\n".join(self.test_text[:-1] + out)
        Clock.schedule_once(lambda dt: self.show_text("Self Test (poora)", text, copy=True))

    # =============== SPEED: start speaking while the answer is still coming ===============
    def on_start(self):
        # load the model list in the background so the first question is faster
        key = self.get_key()
        if key and ANDROID:
            threading.Thread(target=self._warm_up, args=(key,), daemon=True).start()

    def _warm_up(self, key):
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()
        try:
            self.pick_models(key, ctx)
        except Exception:
            pass

    def _call_gemini(self, key, system, contents, max_wait=40, fast=True):
        """Chat answers are streamed: each sentence is spoken as soon as it arrives."""
        self._spoke_stream = False
        if fast and ANDROID and self.settings.get("speak", True):
            try:
                return self._stream_gemini(key, system, contents)
            except Exception:
                self._spoke_stream = False      # fall back to the normal way
        return super()._call_gemini(key, system, contents, max_wait=max_wait, fast=fast)

    def _stream_gemini(self, key, system, contents):
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()
        model = self.pick_models(key, ctx)[0]
        cfg = {"maxOutputTokens": 400}
        if "2.5" in model:
            cfg["thinkingConfig"] = {"thinkingBudget": 0}
        else:
            cfg["thinkingConfig"] = {"thinkingLevel": "minimal"}
        body = json.dumps({"system_instruction": {"parts": [{"text": system}]},
                           "contents": contents, "generationConfig": cfg}).encode("utf-8")
        url = ("https://generativelanguage.googleapis.com/v1beta/models/%s:"
               "streamGenerateContent?alt=sse" % model)
        req = urllib.request.Request(url, data=body, method="POST",
                                     headers={"Content-Type": "application/json",
                                              "x-goog-api-key": key})
        full, spoken_upto, stop_speaking = "", 0, False
        Clock.schedule_once(lambda dt: setattr(self.heard_lbl, "text",
                                               "> soch raha hoon... (%s)" % model))
        with urllib.request.urlopen(req, timeout=20, context=ctx) as r:
            for raw in r:
                line = raw.decode("utf-8", "ignore").strip()
                if not line.startswith("data:"):
                    continue
                try:
                    chunk = json.loads(line[5:].strip())
                    parts = chunk["candidates"][0]["content"]["parts"]
                except Exception:
                    continue
                full += "".join(p.get("text", "") for p in parts if not p.get("thought"))
                if stop_speaking:
                    continue
                visible = full.split("[[")[0]
                if "[[" in full:
                    stop_speaking = True
                # speak every finished sentence right away
                cut = max(visible.rfind(c, spoken_upto) for c in ".!?\n")
                if stop_speaking:
                    cut = len(visible) - 1
                if cut >= spoken_upto:
                    piece = visible[spoken_upto:cut + 1].strip()
                    spoken_upto = cut + 1
                    if piece:
                        self._spoke_stream = True
                        Clock.schedule_once(lambda dt, t=piece: self._speak_add(t))
        visible = full.split("[[")[0]
        rest = visible[spoken_upto:].strip()
        if rest:
            self._spoke_stream = True
            Clock.schedule_once(lambda dt, t=rest: self._speak_add(t))
        if not full.strip():
            raise Exception("empty stream")
        return full.strip()

    # ---------- voice output (robust) ----------
    def init_tts(self):
        self.tts_status = None
        self.tts_lang = "?"
        try:
            self.tts_listener = TTSReady(self)
            self.tts = TextToSpeech(PythonActivity.mActivity, self.tts_listener)
        except Exception as e:
            self.tts = None
            self.tts_lang = "error: " + str(e)[:40]

    def tts_ready(self):
        """TTS engine is ready: send its sound to the media (speaker) channel."""
        try:
            Builder = autoclass("android.media.AudioAttributes$Builder")
            attrs = Builder().setUsage(1).setContentType(1).build()  # MEDIA, SPEECH
            self.tts.setAudioAttributes(attrs)
        except Exception:
            pass
        self.tts_setup_lang()

    def language_changed(self, lang):
        """New language picked in Settings: new voice, and mic listens in it."""
        self.tts_lang = "?"
        self.tts_setup_lang()
        self.stop_listening()
        Clock.schedule_once(lambda dt: self.restart_listening(), 0.6)
        try:
            from affi_part2 import LANG_NAMES
            name = LANG_NAMES.get(lang, lang)
        except Exception:
            name = lang
        self.heard_lbl.text = "> zabaan: %s (awaaz: %s)" % (name, self.tts_lang)
        if self.tts_lang == "default":
            self.mic_state_lbl.text = "Is zabaan ki awaaz phone mein nahi - TTS settings se download karein"

    def tts_setup_lang(self):
        """Pick a voice the phone really has for the chosen language."""
        if self.tts is None:
            return
        want = self.settings.get("lang", "en-IN")
        tries = {
            "en-IN": [("en", "IN"), ("en", "US")],
            "en-US": [("en", "US"), ("en", "IN")],
            "ur-PK": [("ur", "PK"), ("ur", "IN"), ("hi", "IN")],
            "hi-IN": [("hi", "IN"), ("en", "IN")],
            "fa-IR": [("fa", "IR"), ("fa", "")],
        }.get(want, ([(want[:2], want[3:])] if "-" in want else []) + [("en", "IN"), ("en", "US")])
        for lang, country in tries:
            try:
                r = self.tts.setLanguage(Locale(lang, country))
                if r >= 0:                      # 0/1/2 = available
                    self.tts_lang = "%s-%s" % (lang, country)
                    return
            except Exception:
                pass
        self.tts_lang = "default"

    def media_volume(self):
        try:
            am = PythonActivity.mActivity.getSystemService("audio")
            return am.getStreamVolume(3), am.getStreamMaxVolume(3)
        except Exception:
            return None, None

    def _speak(self, text, queue_mode):
        if not ANDROID or self.tts is None or not self.settings.get("speak", True):
            return
        try:
            if getattr(self, "tts_lang", "?") == "?":
                self.tts_setup_lang()
            # stop the mic while AFFI speaks, so it does not swallow her voice;
            # _resume_mic() turns it on again after she finishes
            if self.recognizer is not None and self.listening_on:
                self.stop_listening()
                if not getattr(self, "_resume_pending", False):
                    self._resume_pending = True
                    Clock.schedule_once(lambda dt: self._resume_mic(0), 0.8)
            m = MOODS[self.mood]
            rate = {"Slow": 0.8, "Normal": 1.0, "Fast": 1.25}.get(
                self.settings.get("speed", "Normal"), 1.0)
            self.tts.setPitch(float(m["pitch"]))
            self.tts.setSpeechRate(float(m["speed"]) * rate)
            r = self.tts.speak(text, queue_mode, None, "affi")
            vol, mx = self.media_volume()
            if r != 0:
                self.mic_state_lbl.text = "Awaaz error (TTS %s)" % r
            elif vol == 0:
                self.mic_state_lbl.text = "Media awaaz 0 hai - volume barhaein"
        except Exception as e:
            self.mic_state_lbl.text = "Awaaz error: " + str(e)[:40]

    def _resume_mic(self, tries):
        """Turn the mic back on once AFFI has finished speaking."""
        speaking = False
        try:
            speaking = bool(self.tts.isSpeaking())
        except Exception:
            pass
        if (speaking or self.busy) and tries < 120:          # wait up to ~60 s
            Clock.schedule_once(lambda dt: self._resume_mic(tries + 1), 0.5)
            return
        self._resume_pending = False
        if self.listening_on and not self.busy:
            self.start_listening()

    def _speak_add(self, text):
        self.heard_lbl.text = "> " + text
        self._speak(text, 1)                       # 1 = QUEUE_ADD (after the last one)

    def say(self, text):
        # the chat answer was already spoken sentence by sentence: only show it
        if getattr(self, "_spoke_stream", False):
            self._spoke_stream = False
            self.heard_lbl.text = "> " + text
            return
        self.heard_lbl.text = "> " + text
        self._speak(text, 0)                       # 0 = QUEUE_FLUSH (stop old speech)

    def restart_listening(self):
        # wait until AFFI has finished speaking, so the mic does not hear itself
        try:
            if self.tts is not None and self.tts.isSpeaking():
                Clock.schedule_once(lambda dt: self.restart_listening(), 0.5)
                return
        except Exception:
            pass
        super().restart_listening()
