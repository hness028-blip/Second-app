# AFFI part 34 - one voice only, better wake word, clear reason when Live is off
#   - While Gemini Live is on (or about to start) the phone's old voice and old
#     listener are muted, so you never hear two voices answer together.
#   - More ways the mic writes "AFFI" (afsi, afsee, absi ...) now wake her.
#   - If she is awake but Live cannot start (no key on the phone etc.) the screen says why.
import time

_EXTRA_WAKE = ("afsi", "afsee", "afsy", "absi", "apsi", "aksi", "ofsi", "afci", "afsie",
               "afisi", "afzi", "avsi", "abhi",
               "अफसी", "आफसी", "अफ्सी", "अब्सी", "اف سی", "آفسی", "افسی", "عافسی")
_EXTRA_START = ("afsi", "afsee", "absi", "apsi", "aksi", "ofsi", "afci", "afzi", "avsi")

try:
    import affi_part17 as _p17
    _p17.WAKE_WORDS = tuple(dict.fromkeys(tuple(_p17.WAKE_WORDS) + _EXTRA_WAKE))
except Exception:
    pass
try:
    import affi_part22 as _p22
    _p22._START_WAKE = tuple(dict.fromkeys(tuple(_p22._START_WAKE) + _EXTRA_START))
except Exception:
    pass


class AppPart34:

    def _p34_live_on(self):
        try:
            L = self._live()
            return L is not None and str(L.state()) in ("live", "connecting")
        except Exception:
            return False

    def _p34_mute_phone(self):
        # a tool answering FOR Live is allowed (its text is captured, not spoken)
        if getattr(self, "_p32_cap", None) is not None:
            return False
        try:
            return self._p34_live_on() or bool(self._p31_wanted())
        except Exception:
            return False

    def say(self, text):
        if self._p34_mute_phone():
            try:
                self.heard_lbl.text = "> " + str(text or "")[:120]
            except Exception:
                pass
            return None
        return super().say(text)

    def _speak_now(self, text, queue_mode):
        if self._p34_mute_phone():
            return None
        return super()._speak_now(text, queue_mode)

    def on_heard(self, text):
        # Live is already hearing you: the old phone listener must not answer too
        if self._p34_live_on():
            return None
        r = super().on_heard(text)
        try:
            if self._p31_wanted() and not self._p34_live_on():
                from kivy.clock import Clock
                Clock.schedule_once(lambda dt: self.restart_listening(), 0.4)
        except Exception:
            pass
        return r

    def start_listening(self):
        try:
            if (getattr(self, "listening_on", False) and self._is_awake()
                    and self.settings.get("live", True) and not self._p31_wanted()):
                why = ""
                if self._live() is None:
                    why = "Live sirf Android app me chalta hai"
                elif not self._voice_key():
                    why = "Gemini key phone me save nahi - Settings me key daalein"
                elif getattr(self, "_p31_failed", False):
                    why = "Live connect nahi hua - 'live on' bolein"
                if why:
                    self.heard_lbl.text = "> " + why
        except Exception:
            pass
        return super().start_listening()
