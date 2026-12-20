# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: MIC GUARD (fixes "mic error 5: client error")
#   Error 5 came because many parts of the app asked the mic to start again
#   at almost the same time (after speaking, after an answer, after an error,
#   after the wake word ...). Android refuses a second start while the mic is
#   already listening and gives error 5 / 8, and AFFI then got stuck.
#   Now:
#     - only ONE mic start can be waiting at a time (extra restarts are merged)
#     - the mic is never started again while it is already listening
#     - "stop now" is only sent while the mic is really listening
#     - error 5 / 8: the mic is quietly rebuilt and started again; the error
#       is only shown if it keeps happening many times in a row
#     - AFFI no longer "talks to herself": what she hears while she is still
#       speaking, or words matching what she just said, are ignored
#     - while sleeping, other people's talk is not printed on the screen
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import time

RESTART_DELAY = 0.35        # merge restart requests that come close together
MAX_LISTEN_SECONDS = 15     # a mic start older than this is treated as finished
QUIET_RETRIES = 4           # error 5/8 this many times in a row before showing it

# The phone mic often writes "AFFI" as one of these. Only counted when it is
# the FIRST thing said, so normal talk with "coffee" in it does not wake her.
_START_WAKE = ("i feel", "i fee", "a fee", "coffee", "kofi", "ifi", "iffy", "aafi",
               "afi", "effy", "hey fee", "hi fee", "ok fee", "ay fee")


def _patch_wake():
    try:
        import affi_part17 as p17
    except Exception:
        return
    if getattr(p17, "_p22_patched", False):
        return
    old = p17.strip_wake

    def strip_wake(text):
        found, rest = old(text)
        if found:
            return found, rest
        low = (text or "").strip().lower()
        for w in _START_WAKE:
            if low == w or low.startswith(w + " ") or low.startswith(w + ","):
                rest = (text or "").strip()[len(w):].strip(" ,.!?")
                if rest.lower().startswith("on "):      # "I feel on YouTube" = "AFFI open YouTube"
                    rest = "open " + rest[3:]
                return True, rest
        return found, rest
    p17.strip_wake = strip_wake
    p17._p22_patched = True


_patch_wake()


class AppPart22:

    # ----- is the mic listening right now? -----
    def _p22_mark_off(self):
        self._p22_on = False

    def _p22_is_on(self):
        if not getattr(self, "_p22_on", False):
            return False
        if time.time() - getattr(self, "_p22_started", 0) > MAX_LISTEN_SECONDS:
            self._p22_on = False
            return False
        return True

    # ----- start: never twice -----
    def start_listening(self):
        if not getattr(self, "listening_on", False):
            return None
        if self._p22_is_on():
            return None                         # already listening: nothing to do
        ev = getattr(self, "_p22_ev", None)
        if ev is not None:
            ev.cancel()
            self._p22_ev = None
        self._p22_on = True
        self._p22_started = time.time()
        return super().start_listening()

    def stop_listening(self):
        self._p22_mark_off()
        return super().stop_listening()

    # ----- restart: many requests become one -----
    def restart_listening(self):
        ev = getattr(self, "_p22_ev", None)
        if ev is not None:
            ev.cancel()
        self._p22_ev = Clock.schedule_once(lambda dt: self._p22_restart_now(),
                                           RESTART_DELAY)

    def _p22_restart_now(self):
        self._p22_ev = None
        if self._p22_is_on():
            return
        try:
            super().restart_listening()
        except Exception:
            pass

    # ----- the mic finished (words, partial words or an error) -----
    def _p19_partial(self, text):
        self._p22_fails = 0                     # mic works fine
        return super()._p19_partial(text)

    def _p19_stop_now(self):
        if not self._p22_is_on():
            return None                         # not listening: stop would give error 5
        return super()._p19_stop_now()

    def _p19_results(self, text):
        self._p22_mark_off()
        self._p22_fails = 0
        return super()._p19_results(text)

    def _p19_error(self, code):
        self._p22_mark_off()
        return super()._p19_error(code)

    def on_heard(self, text):
        self._p22_mark_off()
        raw = (text or "").strip()
        # AFFI heard her OWN voice (still speaking, or just finished): ignore it
        if raw and self._p22_own_voice(raw):
            self.restart_listening()
            return None
        awake_before = self._p22_awake()
        r = super().on_heard(text)
        # while sleeping, other people's talk is not shown on screen any more
        if raw and not awake_before and not self._p22_awake():
            try:
                self.heard_lbl.text = "> So rahi hoon - 'AFFI' bol kar jagayen"
            except Exception:
                pass
        return r

    def _p22_awake(self):
        try:
            if not self.settings.get("wake_word", True):
                return True
            return self._is_awake()
        except Exception:
            return True

    def _p22_own_voice(self, heard):
        speaking = False
        try:
            speaking = bool(self.tts is not None and self.tts.isSpeaking())
        except Exception:
            pass
        if speaking or getattr(self, "_gv_busy", False):
            return True
        if time.time() - getattr(self, "_p22_said_at", 0) > 25:
            return False
        said = set(getattr(self, "_p22_said", "").lower().split())
        words = [w for w in heard.lower().split() if len(w) > 1]
        if len(words) < 2 or not said:
            return False
        same = sum(1 for w in words if w in said)
        return same >= 0.6 * len(words)

    def say(self, text):
        self._p22_said = str(text or "")
        self._p22_said_at = time.time()
        return super().say(text)

    def _speak(self, text, queue_mode):
        self._p22_said = (getattr(self, "_p22_said", "") + " " + str(text or ""))[-600:]
        self._p22_said_at = time.time()
        return super()._speak(text, queue_mode)

    @run_on_ui_thread
    def _p22_rebuild(self):
        try:
            if self.recognizer is not None:
                self.recognizer.cancel()
                self.recognizer.destroy()
        except Exception:
            pass
        self.recognizer = None

    def on_mic_error(self, code):
        self._p22_mark_off()
        if code in (5, 8):
            self._p22_fails = getattr(self, "_p22_fails", 0) + 1
            self._p22_rebuild()
            if self._p22_fails <= QUIET_RETRIES:
                try:
                    self.mic_state_lbl.text = "Listening..."
                except Exception:
                    pass
                Clock.schedule_once(lambda dt: self.restart_listening(), 0.8)
                return None
            # still failing: show it once, then wait a bit longer and try again
            self._p22_fails = 0
            try:
                self.mic_state_lbl.text = "Mic phans gaya tha - dobara shuru kar rahi hoon"
                self.heard_lbl.text = "> mic error %d - mic dobara bana diya" % code
            except Exception:
                pass
            Clock.schedule_once(lambda dt: self.restart_listening(), 3.0)
            return None
        return super().on_mic_error(code)
