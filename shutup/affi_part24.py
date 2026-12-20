# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: MIC THAT NEVER GETS STUCK
#   1. The old mic was thrown away from the wrong thread, so Android refused,
#      the old mic stayed alive and the new one got "busy" forever (AFFI stopped
#      listening). Now the old mic is always closed on the main thread.
#   2. If the phone's mic has no Urdu (error 12/13), "Roman Urdu" falls back to
#      the English (India) mic instead of trying Urdu forever.
#      Say "urdu mic" to try the Urdu mic again.
#   3. Watchdog: if the mic has been silent (no listening, no words, no error)
#      for 20 seconds while it should be on, a fresh mic is made and started.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import time

WATCH_EVERY = 5          # seconds between watchdog checks
STUCK_AFTER = 20         # seconds of no mic activity = stuck


@run_on_ui_thread
def _p24_close(rec):
    try:
        rec.cancel()
    except Exception:
        pass
    try:
        rec.destroy()
    except Exception:
        pass


class AppPart24:

    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        self._p24_seen = time.time()
        Clock.schedule_interval(lambda dt: self._p24_watch(), WATCH_EVERY)

    # ---------- 1. close the old mic on the main thread ----------
    def _p22_rebuild(self):
        rec = getattr(self, "recognizer", None)
        self.recognizer = None
        if rec is not None:
            _p24_close(rec)

    # ---------- 2. Urdu mic fallback ----------
    def mic_lang(self):
        lang = self.settings.get("lang", "en-IN")
        if lang == "en-IN":                       # Roman Urdu
            return "en-IN" if self.settings.get("urdu_mic_bad") else "ur-PK"
        return lang

    def on_mic_error(self, code):
        self._p24_seen = time.time()
        if code in (12, 13):
            try:
                self._p22_mark_off()
            except Exception:
                pass
            self._p22_rebuild()
            if self.settings.get("lang", "en-IN") == "en-IN" and \
                    not self.settings.get("urdu_mic_bad"):
                self.settings["urdu_mic_bad"] = True
                self.save_settings()
                msg = "> is phone ke mic mein Urdu nahi - English (India) mic laga diya"
            else:
                msg = "> mic ko ye zabaan nahi mili - Google app update karein"
            try:
                self.heard_lbl.text = msg
                self.mic_state_lbl.text = "Listening..."
            except Exception:
                pass
            Clock.schedule_once(lambda dt: self.restart_listening(), 1.0)
            return None
        return super().on_mic_error(code)

    def run_command(self, text, original=None):
        t = (text or "").lower().strip(" .!?")
        if t in ("urdu mic", "urdu mike", "اردو مائیک"):
            self.settings["urdu_mic_bad"] = False
            self.save_settings()
            self.say("Theek hai, Urdu mic dobara try kar rahi hoon.")
            return None
        return super().run_command(text, original)

    # ---------- 3. watchdog ----------
    def set_status(self, text):
        self._p24_seen = time.time()
        return super().set_status(text)

    def _p19_partial(self, text):
        self._p24_seen = time.time()
        return super()._p19_partial(text)

    def _p19_results(self, text):
        self._p24_seen = time.time()
        return super()._p19_results(text)

    def _p19_error(self, code):
        self._p24_seen = time.time()
        return super()._p19_error(code)

    def _p24_watch(self):
        if not ANDROID or not getattr(self, "listening_on", False):
            self._p24_seen = time.time()
            return
        if getattr(self, "busy", False):
            self._p24_seen = time.time()
            return
        if time.time() - getattr(self, "_p24_seen", 0) < STUCK_AFTER:
            return
        self._p24_seen = time.time()
        write_crash("p24 watchdog: mic stuck, making a fresh one")
        try:
            self._p22_mark_off()
        except Exception:
            pass
        self._p22_rebuild()
        Clock.schedule_once(lambda dt: self.start_listening(), 0.8)
