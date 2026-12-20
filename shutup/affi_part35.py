# AFFI part 35 - phone-call mode: Gemini Live is always on, mic always open.
#   No wake word needed. The old voices / old listener stay off and only come back
#   if Live cannot work (no key, no internet) or you say "call mode band".
import time


class AppPart35:

    def _p35_call(self):
        return bool(self.settings.get("call_mode", True))

    def _p31_wanted(self):
        if self._p35_call():
            try:
                return (self.settings.get("live", True) and self._live() is not None
                        and bool(self._voice_key()) and not getattr(self, "_p31_failed", False))
            except Exception:
                return False
        return super()._p31_wanted()

    def _is_awake(self):
        try:
            if self._p35_call() and self._p31_wanted():
                self._awake_until = time.time() + 600      # never falls asleep in call mode
                return True
        except Exception:
            pass
        return super()._is_awake()

    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t in ("call mode band", "call mode off", "wake word mode"):
            self.settings["call_mode"] = False
            self.save_settings()
            self._p31_stop()
            self.say("Theek hai, ab AFFI bolne par jagegi.")
            return None
        if t in ("call mode on", "call mode chalao", "phone call mode"):
            self.settings["call_mode"] = True
            self._p31_failed = False
            self._p31_errs = 0
            self.save_settings()
            self.restart_listening()
            return None
        return super().run_command(text, original)

    # ----- the MIC button is the call button: on = Gemini call, off = hang up -----
    def stop_listening(self):
        try:
            self._p31_stop()
        except Exception:
            pass
        return super().stop_listening()

    def toggle_mic(self, *args):
        if getattr(self, "listening_on", False):
            try:
                self._p31_stop()                 # hang up first
            except Exception:
                pass
        else:
            self._p31_failed = False             # a fresh tap tries Live again
            self._p31_errs = 0
        return super().toggle_mic(*args)
