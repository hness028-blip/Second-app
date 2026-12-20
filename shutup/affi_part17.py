# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: WAKE WORD - AFFI only answers when you call her.
#   Say "AFFI ..." first, e.g. "AFFI calculator kholo", "AFFI mausam batao".
#   After she answers, for 20 seconds you can talk without saying "AFFI".
#   Tapping the MIC button or the "Bolo" notification button also wakes her.
#   Other talk in the room (TV, a phone call, people) is ignored.
#   Type or say: "wake word band" (answer everything) / "wake word on"
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import time

WAKE_WORDS = ("affi", "afi", "aafi", "affy", "afee", "aafee", "aphi", "afy",
              "آفی", "افی", "عفی", "عافی", "آفے", "ایفی", "اففی", "आफ़ी", "आफी", "अफ़ी")
AWAKE_SECONDS = 20


def strip_wake(text):
    """Returns (found, rest) - rest is the text after the wake word."""
    t = " " + (text or "").strip() + " "
    low = t.lower()
    best = None
    for w in WAKE_WORDS:
        for sep in (" ", ",", "،", "!", "?", "."):
            i = low.find(" " + w + sep)
            if i >= 0 and (best is None or i < best[0]):
                best = (i, len(w) + 2)
    if best is None:
        # fuzzy: the mic may write AFFI in many ways (آفی, عافی, aafee, afi...).
        # If the first word (or the one after hey/oye/ok) sounds like "f", it is AFFI.
        words = (text or "").strip().split()
        try:
            from affi_part15 import name_skeleton
        except Exception:
            name_skeleton = None
        if name_skeleton and words:
            for i in range(min(2, len(words))):
                w = words[i].strip(",،!?.")
                if i == 1 and words[0].lower().strip(",،!?.") not in (
                        "hey", "hi", "oye", "ok", "okay", "ہے", "اوئے", "ہیلو", "hello"):
                    break
                if name_skeleton(w) in ("f", "ff", "fh") and len(w) <= 6 and \
                        w.lower() not in ("fee", "fi", "if", "of", "off", "fa", "fo", "phi",
                                          "pe", "par", "ifa", "uff", "اف", "فی"):
                    return True, " ".join(words[i + 1:]).strip(" ,،!?.")
        return False, text
    i, n = best
    rest = " ".join((t[:i] + " " + t[i + n:]).strip(" ,،!?.").split())
    for g in ("hey ", "hi ", "oye ", "ok ", "okay ", "hello ", "ہیلو ", "اوئے "):
        if rest.lower().startswith(g):
            rest = rest[len(g):]
    return True, rest


class AppPart17:

    def _wake_on(self):
        return self.settings.get("wake_word", True)

    def _wake_up(self, seconds=AWAKE_SECONDS):
        self._awake_until = time.time() + seconds

    # ---- echo guard: never answer AFFI's own voice coming back into the mic ----
    def _speak(self, text, queue_mode):
        self._last_spoken = (getattr(self, "_last_spoken", "") + " " + str(text or ""))[-600:] \
            if queue_mode else str(text or "")
        self._last_spoken_at = time.time()
        return super()._speak(text, queue_mode)

    def _is_echo(self, heard):
        said = getattr(self, "_last_spoken", "")
        if not said or time.time() - getattr(self, "_last_spoken_at", 0) > 25:
            return False
        import difflib
        h, s = heard.lower(), said.lower()
        if h in s:
            return True
        hw = set(h.split())
        if len(hw) >= 3 and len(hw & set(s.split())) >= 0.6 * len(hw):
            return True
        if difflib.SequenceMatcher(None, h, s[-len(h) * 2:]).ratio() > 0.6:
            return True
        # heard in Urdu script, spoken in Roman: compare how they sound
        try:
            from affi_part15 import name_skeleton
            hs, ss = name_skeleton(h), name_skeleton(s)
            if len(hs) >= 6 and (hs in ss or difflib.SequenceMatcher(
                    None, hs, ss[-len(hs) * 2:]).ratio() > 0.65):
                return True
        except Exception:
            pass
        return False

    def on_heard(self, text):
        raw = (text or "").strip()
        if raw and self._is_echo(raw):
            Clock.schedule_once(lambda dt: self.restart_listening(), 0.5)
            return
        if not raw or not self._wake_on():
            if raw:
                self._wake_up()
            return super().on_heard(text)
        found, rest = strip_wake(raw)
        awake = time.time() < getattr(self, "_awake_until", 0)
        if found and not rest:
            self._wake_up(10)
            self.heard_lbl.text = "> Ji, boliye..."
            self.say("Ji?")
            Clock.schedule_once(lambda dt: self.restart_listening(), 1.2)
            return
        if found or awake:
            self._wake_up()
            return super().on_heard(rest if found else raw)
        # not for AFFI: ignore quietly and keep listening, but show what was heard
        try:
            self.mic_state_lbl.text = "Sun rahi hoon... ('AFFI' bol kar baat karein)"
            self.heard_lbl.text = "> (suna, jawab nahi diya - 'AFFI' nahi bola): " + raw[:80]
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self.restart_listening(), 0.3)

    def toggle_mic(self, *args):
        r = super().toggle_mic(*args)
        if getattr(self, "listening_on", False):
            self._wake_up()
        return r

    def _p15_mic_now(self):
        self._wake_up()
        try:
            return super()._p15_mic_now()
        except AttributeError:
            return None

    def run_command(self, text, original=None):
        t = (text or "").lower().strip()
        if t in ("wake word band", "wake word off", "affi word band", "sab suno"):
            self.settings["wake_word"] = False
            self.save_settings()
            self.say("Theek hai, ab main har baat ka jawab dungi.")
            return
        if t in ("wake word on", "wake word chalu", "affi word on"):
            self.settings["wake_word"] = True
            self.save_settings()
            self.say("Theek hai, ab sirf AFFI bolne par jawab dungi.")
            return
        return super().run_command(text, original)

    def send_typed(self):
        self._wake_up()          # typing is always for AFFI
        return super().send_typed()
