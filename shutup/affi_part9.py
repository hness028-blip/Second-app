# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
# This part: AFFI speaks with Gemini's natural voice.
# If Gemini's voice is not available (no key, daily limit over, no internet),
# she speaks with the phone's own voice, like before.
# Say or type: "gemini awaaz band" / "gemini awaaz on"
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import base64
import json
import os
import ssl
import threading
import time
import urllib.request
import wave

GV_MODEL = "gemini-2.5-flash-preview-tts"
GV_VOICE = "Kore"        # other female voices: "Aoede", "Leda", "Zephyr"


class AppPart9:

    # ---------------- on / off ----------------
    def _gv_on(self):
        if not ANDROID:
            return False
        if not self.settings.get("gemini_voice", True):
            return False
        return time.time() > getattr(self, "_gv_off_until", 0)

    def run_command(self, text, original=None):
        t = (text or "").lower().strip()
        if t in ("gemini awaaz band", "gemini voice off", "gemini awaz band"):
            self.settings["gemini_voice"] = False
            self._gv_save()
            self.say("Theek hai, ab phone wali awaaz.")
            return
        if t in ("gemini awaaz on", "gemini voice on", "gemini awaz on"):
            self.settings["gemini_voice"] = True
            self._gv_off_until = 0
            self._gv_save()
            self.say("Theek hai, ab Gemini wali awaaz.")
            return
        return super().run_command(text, original)

    def _gv_save(self):
        for name in ("save_settings", "store_settings"):
            try:
                getattr(self, name)()
                return
            except Exception:
                pass

    # ---------------- speaking ----------------
    def _speak_now(self, text, queue_mode):
        key = ""
        try:
            key = self.get_key() or ""
        except Exception:
            pass
        if not self._gv_on() or len(key) < 20 or not (text or "").strip():
            return super()._speak_now(text, queue_mode)
        if not hasattr(self, "_gv_queue"):
            self._gv_queue = []
            self._gv_lock = threading.Lock()
            self._gv_busy = False
            self._gv_player = None
        with self._gv_lock:
            if queue_mode == 0:                    # new answer: stop the old one
                self._gv_queue = []
                self._gv_stop_player()
            self._gv_queue.append(text)
            if not self._gv_busy:
                self._gv_busy = True
                threading.Thread(target=self._gv_worker, args=(key,), daemon=True).start()

    def _gv_worker(self, key):
        try:
            self._gv_volume_up()
            while True:
                with self._gv_lock:
                    if not self._gv_queue:
                        self._gv_busy = False
                        return
                    text = self._gv_queue.pop(0)
                try:
                    path = self._gv_fetch(key, text)
                except Exception as e:
                    # limit over / no internet: phone voice for 10 minutes
                    self._gv_off_until = time.time() + 600
                    with self._gv_lock:
                        rest = [text] + self._gv_queue
                        self._gv_queue = []
                        self._gv_busy = False
                    msg = " ".join(str(e).split())[:50]

                    def fallback(dt, rest=rest, msg=msg):
                        try:
                            self.mic_state_lbl.text = "Gemini awaaz nahi mili (%s)" % msg
                        except Exception:
                            pass
                        for i, piece in enumerate(rest):
                            super(AppPart9, self)._speak_now(piece, 0 if i == 0 else 1)
                    Clock.schedule_once(fallback)
                    return
                self._gv_play(path)
        finally:
            try:
                from jnius import detach
                detach()
            except Exception:
                pass

    def _gv_fetch(self, key, text):
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()
        body = json.dumps({
            "contents": [{"parts": [{"text": text}]}],
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {"voiceConfig": {
                    "prebuiltVoiceConfig": {"voiceName": GV_VOICE}}}},
        }).encode("utf-8")
        url = ("https://generativelanguage.googleapis.com/v1beta/models/%s:generateContent"
               % GV_MODEL)
        req = urllib.request.Request(url, data=body, method="POST",
                                     headers={"Content-Type": "application/json",
                                              "x-goog-api-key": key,
                                              "User-Agent": "AFFI/1.0"})
        with urllib.request.urlopen(req, timeout=25, context=ctx) as r:
            data = json.loads(r.read().decode("utf-8"))
        b64 = data["candidates"][0]["content"]["parts"][0]["inlineData"]["data"]
        pcm = base64.b64decode(b64)
        self._gv_n = (getattr(self, "_gv_n", 0) + 1) % 4
        path = os.path.join(self.user_data_dir, "affi_voice_%d.wav" % self._gv_n)
        w = wave.open(path, "wb")
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(24000)
        w.writeframes(pcm)
        w.close()
        return path

    def _gv_play(self, path):
        from jnius import autoclass as _ac
        mp = _ac("android.media.MediaPlayer")()
        self._gv_player = mp
        try:
            mp.setDataSource(path)
            mp.prepare()
            mp.start()
            time.sleep(0.2)
            while True:
                try:
                    if not mp.isPlaying():
                        break
                except Exception:
                    break
                time.sleep(0.1)
        finally:
            try:
                mp.release()
            except Exception:
                pass
            if self._gv_player is mp:
                self._gv_player = None

    def _gv_stop_player(self):
        mp = getattr(self, "_gv_player", None)
        if mp is not None:
            try:
                mp.stop()
            except Exception:
                pass

    def _gv_volume_up(self):
        try:
            vol, mx = self.media_volume()
            if mx and vol is not None and vol < mx * 0.4:
                am = PythonActivity.mActivity.getSystemService("audio")
                am.setStreamVolume(3, int(mx * 0.6), 0)
        except Exception:
            pass

    # ---------------- keep the mic quiet while she speaks ----------------
    def _resume_mic(self, tries):
        if getattr(self, "_gv_busy", False) and tries < 120:
            Clock.schedule_once(lambda dt: self._resume_mic(tries + 1), 0.5)
            return
        return super()._resume_mic(tries)

    def restart_listening(self):
        if getattr(self, "_gv_busy", False):
            Clock.schedule_once(lambda dt: self.restart_listening(), 0.5)
            return
        return super().restart_listening()
