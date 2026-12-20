# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
# This part: AFFI sees every app on the phone, opens phone apps
# (home, phone, messages...) and speaks clearly after the mic stops.
from affi_base import *  # noqa
from affi_widgets import *  # noqa


def _jstr(x):
    """Java text -> Python str (pyjnius often already gives a str)."""
    if x is None:
        return ""
    if isinstance(x, str):
        return x
    try:
        return str(x.toString())
    except Exception:
        return str(x)


class AppPart7:

    # =============== VOICE: let the mic free the speaker first ===============
    def _speak(self, text, queue_mode):
        if not ANDROID or self.tts is None or not self.settings.get("speak", True):
            return
        import time
        try:
            if getattr(self, "tts_lang", "?") == "?":
                self.tts_setup_lang()
            # stop the mic while AFFI speaks, so it does not swallow her voice;
            # _resume_mic() turns it on again after she finishes
            if self.recognizer is not None and self.listening_on:
                self.stop_listening()
                # the mic needs a moment to let go of the speaker on Pixel phones
                self._quiet_until = max(getattr(self, "_quiet_until", 0), time.time() + 0.7)
                if not getattr(self, "_resume_pending", False):
                    self._resume_pending = True
                    Clock.schedule_once(lambda dt: self._resume_mic(0), 1.5)
        except Exception:
            pass
        wait = getattr(self, "_quiet_until", 0) - time.time()
        if wait > 0:
            Clock.schedule_once(lambda dt: self._speak_now(text, queue_mode), wait)
        else:
            self._speak_now(text, queue_mode)

    def _speak_now(self, text, queue_mode):
        try:
            vol, mx = self.media_volume()
            if mx and vol is not None and vol < mx * 0.4:      # too quiet: turn it up
                am = PythonActivity.mActivity.getSystemService("audio")
                am.setStreamVolume(3, int(mx * 0.6), 0)
            m = MOODS[self.mood]
            rate = {"Slow": 0.8, "Normal": 1.0, "Fast": 1.25}.get(
                self.settings.get("speed", "Normal"), 1.0)
            self.tts.setPitch(float(m["pitch"]))
            self.tts.setSpeechRate(float(m["speed"]) * rate)
            from jnius import autoclass as _ac
            jtext = _ac("java.lang.String")(str(text))
            try:
                r = self.tts.speak(jtext, int(queue_mode), None, "affi")
            except Exception:
                r = self.tts.speak(jtext, int(queue_mode), None)
            if r != 0:
                self.mic_state_lbl.text = "Awaaz error (TTS %s)" % r
        except Exception as e:
            self.mic_state_lbl.text = "Awaaz error: " + str(e)[:40]

    # =============== ALL APPS: see every app, open phone apps ===============
    def load_apps(self):
        """Every app on the phone that has an icon: {label: package}.
        Tries two ways, because some Android versions hide apps from one of them."""
        apps = {}
        if not ANDROID:
            return apps
        pm = PythonActivity.mActivity.getPackageManager()
        # way 1: apps that show in the launcher
        try:
            main = Intent(Intent.ACTION_MAIN)
            main.addCategory(Intent.CATEGORY_LAUNCHER)
            lst = pm.queryIntentActivities(main, 0)
            for i in range(lst.size()):
                try:
                    ri = lst.get(i)
                    label = _jstr(ri.loadLabel(pm))
                    apps[label.lower()] = str(ri.activityInfo.packageName)
                except Exception:
                    pass
        except Exception:
            pass
        # way 2: every installed app that can be opened
        if len(apps) < 5:
            try:
                lst = pm.getInstalledApplications(0)
                for i in range(lst.size()):
                    try:
                        ai = lst.get(i)
                        pkg = str(ai.packageName)
                        if pm.getLaunchIntentForPackage(pkg) is None:
                            continue
                        label = _jstr(pm.getApplicationLabel(ai))
                        apps[label.lower()] = pkg
                    except Exception:
                        pass
            except Exception as e:
                self.heard_lbl.text = "> app list error: " + str(e)[:50]
        return apps

    # ---------- phone's own apps (work on every phone, no package name needed) ----------
    SYSTEM_APPS = [
        ("home", ("home screen", "home page", "homepage", "home", "main screen")),
        ("dialer", ("dialer", "dial pad", "dialpad", "phone app", "call app", "phone", "calls")),
        ("messages", ("messages", "message app", "messaging", "sms app", "sms", "message")),
        ("contacts", ("contacts", "contact list", "contact")),
        ("camera", ("camera", "kamera")),
        ("gallery", ("gallery", "photos", "photo", "pictures", "tasveer")),
        ("settings", ("settings", "setting")),
        ("clock", ("clock", "alarm app", "alarms", "ghari")),
        ("calendar", ("calendar",)),
        ("calculator", ("calculator app",)),
        ("browser", ("browser", "internet")),
        ("music", ("music", "gaane", "songs")),
        ("email", ("email", "mail")),
        ("files", ("files", "file manager", "my files")),
    ]

    OPEN_WORDS = ("open", "kholo", "khol do", "khol", "chalao", "chala do", "pe jao",
                  "par jao", "pe le jao", "pe chalo", "dikhao", "launch", "start", "jao")

    def system_app_for(self, text):
        t = " " + text.lower() + " "
        for key, words in self.SYSTEM_APPS:
            for w in words:
                if " " + w + " " in t:
                    return key
        return None

    def open_system_app(self, key):
        if not ANDROID:
            return False
        try:
            if key == "home":
                self.go_home()
                self.say("Home screen.")
                return True
            if key == "dialer":
                it = Intent(Intent.ACTION_DIAL)
            elif key == "settings":
                it = Intent("android.settings.SETTINGS")
            elif key == "camera":
                it = Intent("android.media.action.STILL_IMAGE_CAMERA")
            elif key == "clock":
                it = Intent("android.intent.action.SHOW_ALARMS")
            elif key == "files":
                it = Intent("android.intent.action.VIEW_DOWNLOADS")
            else:
                cat = {"messages": "android.intent.category.APP_MESSAGING",
                       "contacts": "android.intent.category.APP_CONTACTS",
                       "gallery": "android.intent.category.APP_GALLERY",
                       "calendar": "android.intent.category.APP_CALENDAR",
                       "calculator": "android.intent.category.APP_CALCULATOR",
                       "browser": "android.intent.category.APP_BROWSER",
                       "music": "android.intent.category.APP_MUSIC",
                       "email": "android.intent.category.APP_EMAIL"}[key]
                it = Intent.makeMainSelectorActivity(Intent.ACTION_MAIN, cat)
            it.addFlags(0x10000000)                    # NEW_TASK
            self.say("%s khol rahi hoon." % key.capitalize())
            self._start_ui(it)
            return True
        except Exception as e:
            self.heard_lbl.text = "> open error: " + str(e)[:70]
            return False

    def run_command(self, text, original=None):
        """Phone apps first (home, phone, messages...), then the normal way."""
        t = (text or "").lower().strip()
        is_ai_task = any(w in t for w in SITE_WORDS + CODE_WORDS)
        if t and not is_ai_task and len(t.split()) <= 6:
            just_name = any(t == w for _k, ws in self.SYSTEM_APPS for w in ws) or \
                t in (self.app_list or {})
            wants_open = any(w in t + " " for w in self.OPEN_WORDS) or just_name
            key = self.system_app_for(t)
            # an app the user named that is on the phone wins over a phone-app word
            if wants_open and key and key not in ("home",):
                name = t
                for w in self.OPEN_WORDS + ("app", "ko", "ki", "please", "zara"):
                    name = name.replace(w, " ")
                name = " ".join(name.split())
                if self.app_list is None:
                    self.app_list = self.load_apps()
                if name and name in (self.app_list or {}):
                    self.open_app(name, self.app_list[name])
                    return
            if wants_open and key:
                if self.open_system_app(key):
                    return
            if wants_open and not key:
                name = t
                for w in self.OPEN_WORDS + ("app", "ko", "ki", "please", "zara"):
                    name = name.replace(w, " ")
                name = " ".join(name.split())
                if name and self.open_any_app(name):
                    return
        return super().run_command(text, original)

    def open_any_app(self, name):
        name = name.lower().strip()
        if not name:
            return False
        if not self.app_list:
            self.app_list = self.load_apps()
        best = None
        for label, pkg in (self.app_list or {}).items():
            if label == name:
                best = (label, pkg)
                break
            if name in label or label in name:
                if best is None or len(label) < len(best[0]):
                    best = (label, pkg)
        if not best:
            for k, pkg in APPS.items():
                if k in name:
                    best = (k, pkg)
        if not best:
            key = self.system_app_for(name)
            if key:
                return self.open_system_app(key)
            return False
        self.open_app(best[0], best[1])
        return True

    def go_home(self):
        if not ANDROID:
            return
        it = Intent(Intent.ACTION_MAIN)
        it.addCategory(Intent.CATEGORY_HOME)
        it.setFlags(0x10000000)          # FLAG_ACTIVITY_NEW_TASK
        self._start_ui(it)
