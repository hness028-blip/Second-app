# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part:
#   * the line under the ring that said "Jaag rahi hoon - boliye..." / "Sun rahi hoon..."
#     now just shows LISTENING
#   * more wake words (only at the START of what he says):
#     AFFI, ShutUp / shut up, hello / hello affi, suno, sun rahi ho, kya sun rahi ho,
#     ya sun rahi ho, suniye, hey affi, oye affi (+ Urdu/Hindi letters)
#   * faster answers: shorter pause before she replies (Gemini ear)
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import re

_START_WAKE50 = (
    "hello affi", "hello afi", "hello aafi", "hey affi", "hey afi", "oye affi", "oy affi",
    "kya sun rahi ho", "ya sun rahi ho", "sun rahi ho", "sun rhi ho", "sun rahi hai", "sun rahi",
    "suniye", "suno", "shut up", "shutup", "shatap", "shut-up", "hello", "hallo", "helo", "hi affi",
    "क्या सुन रही हो", "सुन रही हो", "सुन रही", "सुनिए", "सुनो", "शटअप", "शट अप", "हैलो", "हेलो",
    "کیا سن رہی ہو", "سن رہی ہو", "سن رہی", "سنیے", "سنو", "شٹ اپ", "شٹاپ", "ہیلو", "ہیلو آفی",
)
# words that mean she is listening -> show LISTENING instead
_LISTEN_HINTS = ("jaag rahi", "jag rahi", "boliye", "bolo", "sun rahi", "listening", "ji,")


def _patch_wake50():
    try:
        import affi_part17 as p17
    except Exception:
        return
    if getattr(p17, "_p50_patched", False):
        return
    old = p17.strip_wake

    def strip_wake(text):
        found, rest = old(text)
        if found:
            return found, rest
        raw = (text or "").strip()
        low = raw.lower()
        for w in sorted(_START_WAKE50, key=len, reverse=True):
            if low == w or low.startswith(w + " ") or low.startswith(w + ",") or low.startswith(w + "!") \
                    or low.startswith(w + "?") or low.startswith(w + "."):
                rest = raw[len(w):].strip(" ,.!?،")
                # "shutup owner" is the owner command, not a wake word
                if w in ("shutup", "shut up", "shatap", "shut-up") and rest.lower().startswith("owner"):
                    return False, raw
                if rest.lower().startswith("on "):
                    rest = "open " + rest[3:]
                return True, rest
        return found, rest

    p17.strip_wake = strip_wake
    p17._p50_patched = True


_patch_wake50()


class AppPart50:

    def on_start(self):
        r = super().on_start()
        Clock.schedule_once(lambda dt: self._p50_bind(), 1.5)
        Clock.schedule_once(lambda dt: self._p50_fast(), 2.5)
        return r

    # ----- LISTENING line -----
    def _p50_bind(self):
        lbl = getattr(self, "mic_state_lbl", None)
        if lbl is None:
            return
        try:
            lbl.bind(text=lambda inst, val: self._p50_fix_text(inst, val))
            self._p50_fix_text(lbl, lbl.text)
        except Exception:
            pass

    def _p50_fix_text(self, lbl, val):
        plain = re.sub(r"\[[^\]]*\]", "", val or "").strip()
        if not plain or plain == "LISTENING":
            return
        low = plain.lower()
        if any(h in low for h in _LISTEN_HINTS):
            lbl.text = "LISTENING"

    # ----- faster replies -----
    def _p50_fast(self):
        # Gemini ear: end the sentence after a short pause (he can still set it in Settings)
        try:
            import affi_part29 as p29
            p29.SILENCE_MS = max(400, min(700, int(int(self.settings.get("pause_ms", 1200)) * 0.5)))
        except Exception:
            pass

    def _p30_apply(self):
        try:
            r = super()._p30_apply()
        except AttributeError:
            r = None
        self._p50_fast()
        return r
