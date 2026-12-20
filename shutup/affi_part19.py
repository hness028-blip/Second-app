# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: TALK LIKE A REAL CONVERSATION
#   - SLEEP mode: AFFI only wakes when you say "AFFI" (or tap MIC / Bolo).
#   - AWAKE mode: after waking, just talk - no need to say "AFFI" every time.
#     Every time you talk to her or she answers, she stays awake again.
#     After 8 minutes of nobody talking to her she goes back to sleep.
#   - FAST answers: as soon as you stop talking (about 1 second of silence)
#     she stops listening and answers - no more long listening.
#     If your sentence sounds unfinished ("... aur", "... ke", "... and")
#     she waits a little longer so you can finish.
#   - "AFFI" is found in many more spellings the mic writes (Urdu, Hindi, English).
#   - "open Brave", "can you open brave", "brave kholo" open the app straight away.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import re
import sys
import time

AWAKE_SECONDS = 480         # 8 minutes: how long AFFI stays awake after the last talk
SILENCE_SECONDS = 1.5       # this much quiet after you speak = you are done
WAIT_MORE_SECONDS = 2.6     # if the sentence sounds unfinished, wait this long instead

# If the last word means "more is coming" (aur, ke, ki, ko, mein, and, the ...),
# AFFI lets you keep talking instead of answering half a sentence.
_NOT_DONE_WORDS = {
    "aur", "or", "ya", "ke", "ki", "ka", "ko", "kay", "mein", "main", "me", "se", "par", "pe",
    "lekin", "magar", "phir", "to", "toh", "ke liye", "jo", "jab", "agar", "kyunke",
    "kyun", "matlab", "yaani", "jaise", "wo", "woh", "ye", "yeh", "mera", "meri", "mere",
    "and", "the", "a", "an", "of", "for", "with", "to", "in", "on", "at", "but", "so",
    "because", "my", "your", "is", "are", "can", "please", "um", "uh", "hmm", "like",
    "اور", "یا", "کے", "کی", "کا", "کو", "میں", "سے", "پر", "پہ", "لیکن", "مگر", "پھر",
    "تو", "جو", "جب", "اگر", "کیونکہ", "مطلب", "یعنی", "جیسے", "وہ", "یہ", "میرا", "میری",
    "میرے", "ذرا",
    "और", "या", "के", "की", "का", "को", "में", "से", "पर", "लेकिन", "मगर", "फिर", "तो",
}


def sounds_unfinished(text):
    words = (text or "").lower().strip(" .,!?،").split()
    if not words:
        return True
    if len(words) == 1 and len(words[0]) <= 2:
        return True
    return words[-1] in _NOT_DONE_WORDS

# ---------- more ways the mic writes "AFFI" ----------
_MORE_WAKE = ("affie", "afie", "affee", "aafi", "aafee", "afee", "effie", "effy",
              "efi", "efee", "alfie", "aphee", "aphi", "afy", "affy", "after",
              "آفی", "افی", "عافی", "عفی", "آفے", "افے", "ایفی", "ایفے", "آفي", "افي",
              "اَفی", "آپھی", "اپھی", "عافي",
              "अफी", "अफ़ी", "आफी", "आफ़ी", "एफी", "एफ़ी", "अफ्फी")
try:
    import affi_part17 as _p17
    _p17.WAKE_WORDS = tuple(dict.fromkeys(tuple(_p17.WAKE_WORDS) + _MORE_WAKE))
    _p17.AWAKE_SECONDS = AWAKE_SECONDS
except Exception:
    _p17 = None


# ---------- ask the phone mic to finish quickly after you stop ----------
_SPEECH_ACTIONS = ("android.speech.action.RECOGNIZE_SPEECH",)
_SILENCE_EXTRAS = (
    "android.speech.extras.SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS",
    "android.speech.extras.SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS",
)


class _FastIntent(object):
    def __init__(self, real):
        self._real = real

    def __getattr__(self, name):
        return getattr(self._real, name)

    def __call__(self, *args):
        it = self._real(*args)
        try:
            if args and str(args[0]) in _SPEECH_ACTIONS:
                for k in _SILENCE_EXTRAS:
                    try:
                        it.putExtra(k, autoclass("java.lang.Long")(
                            int(SILENCE_SECONDS * 1000)).longValue())
                    except Exception:
                        it.putExtra(k, int(SILENCE_SECONDS * 1000))
        except Exception:
            pass
        return it


if ANDROID:
    try:
        import affi_part5 as _p5
        if not isinstance(_p5.Intent, _FastIntent):
            _p5.Intent = _FastIntent(_p5.Intent)
    except Exception:
        pass

    # Listener that also watches the words while you speak, so AFFI can stop
    # listening by herself as soon as you go quiet.
    class FastVoiceListener(PythonJavaClass):
        __javainterfaces__ = ["android/speech/RecognitionListener"]
        __javacontext__ = "app"

        def __init__(self, app):
            super().__init__()
            self.app = app

        @java_method("(Landroid/os/Bundle;)V")
        def onReadyForSpeech(self, params):
            Clock.schedule_once(lambda dt: self.app.set_status("LISTENING"))

        @java_method("()V")
        def onBeginningOfSpeech(self):
            pass

        @java_method("(F)V")
        def onRmsChanged(self, rms):
            self.app.ring.level = max(0.0, min(1.0, (rms + 2) / 12.0))

        @java_method("([B)V")
        def onBufferReceived(self, buf):
            pass

        @java_method("()V")
        def onEndOfSpeech(self):
            self.app.ring.level = 0.0
            Clock.schedule_once(lambda dt: self.app.set_status("PROCESSING"))

        @java_method("(I)V")
        def onError(self, error):
            self.app.ring.level = 0.0
            Clock.schedule_once(lambda dt: self.app._p19_error(error))

        @java_method("(Landroid/os/Bundle;)V")
        def onResults(self, results):
            text = ""
            alts = []
            try:
                matches = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                if matches is not None and matches.size() > 0:
                    text = matches.get(0)
                    for i in range(matches.size()):
                        alts.append(str(matches.get(i)))
            except Exception:
                pass
            self.app._p23_alts = alts       # other ways the mic heard it (for "AFFI")
            Clock.schedule_once(lambda dt: self.app._p19_results(text))

        @java_method("(Landroid/os/Bundle;)V")
        def onPartialResults(self, results):
            text = ""
            try:
                matches = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                if matches is not None and matches.size() > 0:
                    text = matches.get(0)
            except Exception:
                pass
            Clock.schedule_once(lambda dt: self.app._p19_partial(text))

        @java_method("(ILandroid/os/Bundle;)V")
        def onEvent(self, event_type, params):
            pass

    try:
        import affi_part5 as _p5b
        _p5b.VoiceListener = FastVoiceListener
    except Exception:
        pass


# ---------- quick "open X" without asking the AI ----------
_OPEN_RE = [
    re.compile(r"^(?:hey |ok |please |plz |zara |can you |could you |will you )*"
               r"(?:please )?open(?: up)?(?: the| my)? (.+?)(?: app| application)?"
               r"(?: please| plz| for me| now)?$"),
    re.compile(r"^(?:zara |please )?(.+?)(?: app| application| ko)? "
               r"(?:kholo|khol do|khol dein|kholein|open karo|open kar do|open kardo|"
               r"chalao|chala do|start karo)(?: please| zara| na)?$"),
]
_NOT_APPS = ("agent", "pdf", "tools", "tool", "notes", "settings page", "chat", "coding")


def quick_open_name(text):
    t = " ".join((text or "").lower().strip(" .!?,،").split())
    if not t or any(w in (" " + t + " ") for w in (" aur ", " and ", " phir ", " then ")):
        return None
    for rx in _OPEN_RE:
        m = rx.match(t)
        if m:
            name = m.group(1).strip()
            if name and len(name) <= 30 and name not in _NOT_APPS and \
                    not name.startswith("agent"):
                return name
    return None


class AppPart19:

    # ----- awake / sleep -----
    def _wake_up(self, seconds=AWAKE_SECONDS):
        self._awake_until = time.time() + AWAKE_SECONDS
        self._p19_show_state()

    def _is_awake(self):
        return time.time() < getattr(self, "_awake_until", 0)

    def _p19_show_state(self):
        try:
            if not self.settings.get("wake_word", True):
                return
            if self._is_awake():
                self.mic_state_lbl.text = "Jaag rahi hoon - boliye..."
            else:
                self.mic_state_lbl.text = "So rahi hoon - 'AFFI' bol kar jagayen"
        except Exception:
            pass

    def set_status(self, text):
        r = super().set_status(text)
        if text == "LISTENING":
            self._p19_show_state()
        return r

    def restart_listening(self):
        # AFFI just finished answering: the conversation is still going,
        # so stay awake for another round.
        if getattr(self, "_p19_keep_awake", False):
            self._p19_keep_awake = False
            self._awake_until = time.time() + AWAKE_SECONDS
        return super().restart_listening()

    def on_heard(self, text):
        raw = (text or "").strip()
        awake_before = self._is_awake()
        r = super().on_heard(text)
        # if this was for AFFI (she was awake, or she was called), keep the talk going
        if raw and (self._is_awake() or awake_before):
            self._p19_keep_awake = True
        self._p19_show_state()
        return r

    # ----- fast end of speech -----
    def _p19_partial(self, text):
        text = (text or "").strip()
        if not text:
            return
        self._p19_last_partial = text
        self._p19_partial_at = time.time()
        stamp = self._p19_partial_at
        try:
            self.heard_lbl.text = "> " + text
        except Exception:
            pass
        wait = WAIT_MORE_SECONDS if sounds_unfinished(text) else SILENCE_SECONDS
        Clock.schedule_once(lambda dt: self._p19_check_done(stamp), wait)

    def _p19_check_done(self, stamp):
        # nothing new was said for SILENCE_SECONDS: you are done, answer now
        if getattr(self, "_p19_partial_at", 0) != stamp:
            return
        self._p19_stop_now()

    @run_on_ui_thread
    def _p19_stop_now(self):
        try:
            if self.recognizer is not None:
                self.recognizer.stopListening()   # gives the final words at once
        except Exception:
            pass

    def _p19_results(self, text):
        text = (text or "").strip() or getattr(self, "_p19_last_partial", "")
        self._p19_last_partial = ""
        self._p19_partial_at = 0
        self.on_heard(text)

    def _p19_error(self, code):
        # the mic stopped before the final words came: use what was heard so far
        part = getattr(self, "_p19_last_partial", "")
        if part and code in (6, 7):
            self._p19_last_partial = ""
            self._p19_partial_at = 0
            self.on_heard(part)
            return
        try:
            self.on_mic_error(code)
        except Exception:
            Clock.schedule_once(lambda dt: self.restart_listening(), 1)

    # ----- quick open -----
    def run_command(self, text, original=None):
        name = quick_open_name(text)
        if name:
            try:
                if self.open_any_app(name):
                    self.say("%s khol rahi hoon." % name.title())
                    return
            except Exception:
                pass
        return super().run_command(text, original)
