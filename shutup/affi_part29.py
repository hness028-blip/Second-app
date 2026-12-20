# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: GEMINI EAR - Gemini itself hears you
#   The phone's speech-to-text kept mishearing Urdu / mixed talk
#   ("babe open car door"). Now, while AFFI is awake, the mic records your
#   sentence (it waits while you talk and stops after you go quiet) and the
#   recording goes straight to Gemini, which understands Urdu, Punjabi,
#   Pashto, Hindi, English, Farsi... and mixed talk, like a real person.
#   While AFFI is asleep, the normal mic still listens for "AFFI" (free).
#   "gemini kaan band" -> back to the old phone mic; "gemini kaan on" -> this.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import base64
import os
import threading
import time

WAIT_MS = 12000        # no talk for 12 s -> start a fresh recording
SILENCE_MS = 1300      # 1.3 s quiet = sentence finished (he talks slowly)
MAX_MS = 20000         # one sentence at most 20 s

HEAR_PROMPT = (
    "You are the ears of a voice assistant called AFFI. Listen to this recording and "
    "write EXACTLY what the person said, word for word, in the same language. "
    "Write Urdu, Punjabi, Pashto and Hindi in Roman letters (like 'mujhe YouTube kholo'), "
    "English as English, other languages in their own script. App names and English "
    "words stay in English. If there is no clear human speech (only noise, music, TV "
    "far away), reply with exactly: (nothing). If a word is not clear, write what it "
    "most sounds like - never swap it for a different common word. "
    "Reply with the words only - no quotes, no explanation, do NOT answer the question.")


class AppPart29:

    def _rec(self):
        if not ANDROID:
            return None
        try:
            return autoclass("org.affi.access.AffiRec")
        except Exception:
            return None

    def _p29_on(self):
        return (ANDROID and self.settings.get("gemini_ear", True) and self._rec() is not None
                and (self._is_awake() or not self.settings.get("wake_word", True))
                and not getattr(self, "_p29_failed", False))

    # ---------- start / stop ----------
    def start_listening(self):
        if not getattr(self, "listening_on", False):
            return None
        if self._p29_on():
            return self._p29_start()
        return super().start_listening()

    def stop_listening(self):
        R = self._rec()
        if R is not None:
            try:
                R.stop()
            except Exception:
                pass
        ev = getattr(self, "_p29_ev", None)
        if ev is not None:
            ev.cancel()
            self._p29_ev = None
        return super().stop_listening()

    def _p29_start(self):
        if getattr(self, "_p29_ev", None) is not None or getattr(self, "busy", False):
            return None
        try:
            if self.tts is not None and self.tts.isSpeaking():
                # don't record AFFI's own voice: try again when she is quiet
                self._p29_ev = Clock.schedule_once(lambda dt: self._p29_retry(), 0.4)
                return None
        except Exception:
            pass
        R = self._rec()
        try:
            super().stop_listening()          # phone mic off, Gemini ear takes the mic
        except Exception:
            pass
        path = os.path.join(self.user_data_dir, "affi_ear.wav")
        try:
            R.start(path, WAIT_MS, SILENCE_MS, MAX_MS)
        except Exception as e:
            write_crash("p29 start: %s" % e)
            self._p29_failed = True
            return super().start_listening()
        self._p29_path = path
        try:
            self.set_status("LISTENING")
            self.mic_state_lbl.text = "Sun rahi hoon (Gemini) - boliye..."
        except Exception:
            pass
        self._p29_ev = Clock.schedule_interval(lambda dt: self._p29_poll(), 0.15)
        return None

    def _p29_retry(self):
        self._p29_ev = None
        if getattr(self, "listening_on", False) and not getattr(self, "busy", False):
            self.start_listening()

    def _p29_poll(self):
        R = self._rec()
        try:
            st = str(R.state())
            lvl = int(R.level())
        except Exception:
            st, lvl = "error", 0
        try:
            self.ring.level = max(0.0, min(1.0, lvl / 3000.0))
        except Exception:
            pass
        if st in ("wait", "talk"):
            if st == "talk":
                try:
                    self.mic_state_lbl.text = "Sun rahi hoon..."
                except Exception:
                    pass
            return
        ev = getattr(self, "_p29_ev", None)
        if ev is not None:
            ev.cancel()
        self._p29_ev = None
        if st == "done":
            self.set_status("PROCESSING")
            threading.Thread(target=self._p29_hear, daemon=True).start()
        elif st == "none":
            if self._p29_on():
                self._p29_start()
            else:
                super().start_listening()       # asleep: back to the free phone mic
        elif st == "error":
            write_crash("p29 mic error: %s" % getattr(R, "error", ""))
            self._p29_failed = True             # use the phone mic this session
            super().start_listening()

    # ---------- send the recording to Gemini ----------
    def _p29_hear(self):
        text = ""
        try:
            with open(self._p29_path, "rb") as f:
                data = base64.b64encode(f.read()).decode("ascii")
            contents = [{"role": "user", "parts": [
                {"text": "Transcribe this."},
                {"inline_data": {"mime_type": "audio/wav", "data": data}}]}]
            prompt = HEAR_PROMPT
            try:
                if not self.app_list:
                    self.app_list = self.load_apps()
                names = sorted(self.app_list.keys())[:200]
                if names:
                    prompt += (" Apps on his phone (he often says these names, e.g. 'Brave "
                               "kholo'): " + ", ".join(names) + ".")
            except Exception:
                pass
            text = self._call_gemini(self.get_key(), prompt, contents,
                                     max_wait=30, fast=False)
        except Exception as e:
            err = str(e)
            Clock.schedule_once(lambda dt: self._p29_fail(err))
            return
        text = " ".join(str(text or "").split()).strip(' "')
        if not text or "(nothing)" in text.lower():
            Clock.schedule_once(lambda dt: self.restart_listening())
            return
        Clock.schedule_once(lambda dt: self._p29_got(text))

    def _p29_got(self, text):
        self._p29_heard_at = time.time()
        try:
            self._awake_until = time.time() + 8 * 60      # still talking: stay awake
        except Exception:
            pass
        self._p23_alts = []
        try:
            self._p19_results(text)
        except Exception:
            self.on_heard(text)

    def _p29_fail(self, err):
        if err.startswith("AFFI:"):
            try:
                self.say(err[5:])
            except Exception:
                pass
            return
        fails = getattr(self, "_p29_errs", 0) + 1
        self._p29_errs = fails
        try:
            self.heard_lbl.text = "> Gemini kaan: %s" % err[:60]
        except Exception:
            pass
        if fails >= 3:
            self._p29_failed = True            # internet / server trouble: phone mic for now
        Clock.schedule_once(lambda dt: self.restart_listening(), 1.0)

    # ---------- voice commands ----------
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t in ("gemini kaan band", "gemini ear off", "gemini kan band"):
            self.settings["gemini_ear"] = False
            self.save_settings()
            self.say("Theek hai, ab phone ka mic use karungi.")
            return None
        if t in ("gemini kaan on", "gemini ear on", "gemini kan on"):
            self.settings["gemini_ear"] = True
            self._p29_failed = False
            self._p29_errs = 0
            self.save_settings()
            self.say("Theek hai, ab Gemini khud sunegi.")
            return None
        return super().run_command(text, original)
