# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: NO MORE WRONG GUESSES
#   1. Gemini is told: if what the mic heard is unclear or makes no sense,
#      ask him to say it again - never guess a phone action (call, SMS ...).
#      Phone actions only when he clearly asks for them.
#   2. The answer box also shows what the mic heard ("Suna: ..."), so it is
#      easy to see when the mic heard something wrong.
from affi_base import *  # noqa
from affi_widgets import *  # noqa

CLEAR_RULES = (
    " IMPORTANT: His words come from a phone microphone and are sometimes heard wrong. "
    "If his message is unclear, cut off, or does not make sense, do NOT guess: "
    "say in one short line that you did not catch it and ask him to say it again. "
    "Only add a phone action (call, sms, whatsapp, alarm, open_app ...) when he clearly "
    "asks for it in this message. A question like 'kya ho raha hai' or 'kya haal hai' "
    "is just talk, never an action."
)

try:
    import affi_part2 as _p2
    if CLEAR_RULES not in _p2.ACTION_RULES:
        _p2.ACTION_RULES = _p2.ACTION_RULES + CLEAR_RULES
except Exception:
    pass


import time


class AppPart25:

    def ask_ai(self, text, force_kind=None, source="main"):
        if source == "main":
            self._p25_q = " ".join(str(text or "").split())[:80]
            self._p25_at = time.time()
        return super().ask_ai(text, force_kind, source)

    def say(self, text):
        r = super().say(text)
        try:
            q = getattr(self, "_p25_q", "")
            if q and time.time() - getattr(self, "_p25_at", 0) < 60:
                try:
                    ml = self.mic_lang()
                    if time.time() - getattr(self, "_p29_heard_at", 0) < 60:
                        ml = "Gemini"
                except Exception:
                    ml = ""
                self.heard_lbl.text = "Suna (%s): %s\n> %s" % (ml, q, text)
        except Exception:
            pass
        return r
