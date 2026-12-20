# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: GEMINI LIVE - talk like a phone call (the MYRA way)
#   While AFFI is awake the mic streams to Gemini Live: Gemini hears you
#   directly (any language, mixed talk), answers at once in its own natural
#   voice (the voice picked in Settings), and stops talking when you interrupt.
#   Phone jobs (open app, call, SMS, alarm ...) are done through a tool.
#   After 8 minutes of quiet AFFI goes back to sleep; say "AFFI" to wake her.
#   Needs the Gemini key saved in the app (Settings > voice key).
#   "live band" -> old way; "live on" -> this way.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import ssl
import threading
import time
import urllib.request

SLEEP_AFTER = 8 * 60

TOOLS = [{"functionDeclarations": [{
    "name": "phone_action",
    "description": ("Do a job on the user's phone. a = one of: open_app, close_app, call, sms, "
                    "whatsapp, alarm, timer, torch, volume, settings, search, youtube, maps, home, "
                    "read_sms. Fill only the fields that job needs."),
    "parameters": {"type": "OBJECT", "properties": {
        "a": {"type": "STRING"}, "name": {"type": "STRING", "description": "app name"},
        "to": {"type": "STRING", "description": "contact name or number"},
        "text": {"type": "STRING"}, "q": {"type": "STRING", "description": "search words"},
        "hour": {"type": "INTEGER"}, "minute": {"type": "INTEGER"},
        "seconds": {"type": "INTEGER"}, "label": {"type": "STRING"},
        "on": {"type": "BOOLEAN"}, "level": {"type": "STRING"}, "page": {"type": "STRING"},
        "count": {"type": "INTEGER"}},
        "required": ["a"]}}]}]


def _ctx():
    try:
        import certifi
        return ssl.create_default_context(cafile=certifi.where())
    except Exception:
        return None


class AppPart31:

    def _live(self):
        if not ANDROID:
            return None
        try:
            return autoclass("org.affi.access.AffiLive")
        except Exception:
            return None

    def _p31_wanted(self):
        return (self.settings.get("live", True) and self._live() is not None
                and bool(self._voice_key()) and not getattr(self, "_p31_failed", False)
                and (self._is_awake() or not self.settings.get("wake_word", True)))

    # ---------- start / stop ----------
    def start_listening(self):
        if not getattr(self, "listening_on", False):
            return None
        if self._p31_wanted():
            L = self._live()
            st = str(L.state())
            if st in ("live", "connecting"):
                return None
            try:
                super().stop_listening()       # phone mic off, Live takes the mic
            except Exception:
                pass
            threading.Thread(target=self._p31_open, daemon=True).start()
            return None
        return super().start_listening()

    def _p31_stop(self):
        L = self._live()
        if L is not None:
            try:
                L.stop()
            except Exception:
                pass
        ev = getattr(self, "_p31_ev", None)
        if ev is not None:
            ev.cancel()
            self._p31_ev = None

    def on_pause(self):
        self._p31_stop()
        return super().on_pause()

    # ---------- find a Live model and connect ----------
    def _p31_model(self, key):
        cached = self.settings.get("live_model")
        if cached and time.time() - self.settings.get("live_model_at", 0) < 3 * 86400:
            return cached
        url = "https://generativelanguage.googleapis.com/v1beta/models?pageSize=300&key=" + key
        with urllib.request.urlopen(url, timeout=15, context=_ctx()) as r:
            data = json.loads(r.read().decode("utf-8"))
        names = [m["name"] for m in data.get("models", [])
                 if "bidiGenerateContent" in (m.get("supportedGenerationMethods") or [])]
        if not names:
            raise Exception("is key par Live model nahi mila")

        def rank(n):
            n = n.lower()
            return (("native-audio" in n) * 4 + ("live" in n) * 2 + ("flash" in n)
                    - ("preview" in n) * 0.5 - ("exp" in n) * 1, n)
        best = sorted(names, key=rank, reverse=True)[0]
        self.settings["live_model"] = best
        self.settings["live_model_at"] = time.time()
        self.save_settings()
        return best

    def _p31_system(self):
        name = self.settings.get("name", "Aftab")
        try:
            import affi_part2 as p2
            from affi_base import BASE_RULES, MEMORY_RULES, MOOD_STYLE
            facts = "; ".join(getattr(self, "memories", [])[-40:]) or "nothing yet"
            sysm = (BASE_RULES.format(name=name) + MOOD_STYLE.get(self.mood, "")
                    + MEMORY_RULES.format(name=name, facts=facts).split("If in this message")[0])
            sysm += " " + p2.LANG_REPLY.get(self.settings.get("lang", "en-IN"), "")
        except Exception:
            sysm = "You are AFFI, a friendly voice assistant. Reply in Roman Urdu, short."
        try:
            import affi_part28 as p28
            sysm += p28.recent_talk()
        except Exception:
            pass
        sysm += (" This is a live voice call: answer in 1-2 short spoken sentences, like a "
                 "friend. For any job on his phone (open/close an app, call, message, alarm, "
                 "timer, torch, volume, settings, search, YouTube, maps) call the phone_action "
                 "tool, then say a few words. If you did not catch what he said, ask him to "
                 "say it again - never guess. Speak Urdu/Hindi naturally (not robotic), "
                 "in the language he speaks.")
        return sysm

    def _p31_open(self):
        L = self._live()
        key = self._voice_key()
        try:
            model = self._p31_model(key)
            voice = self.settings.get("voice_name", "Aoede")
            if voice == "phone":
                voice = "Aoede"
            L.start(key, model, voice, self._p31_system(), json.dumps(TOOLS))
        except Exception as e:
            err = str(e)
            Clock.schedule_once(lambda dt: self._p31_fail(err))
            return
        Clock.schedule_once(lambda dt: self._p31_begin())

    def _p31_begin(self):
        if getattr(self, "_p31_ev", None) is None:
            self._p31_ev = Clock.schedule_interval(lambda dt: self._p31_poll(), 0.2)
        self._p31_heard, self._p31_said = "", ""
        try:
            self.mic_state_lbl.text = "Live - baat karein..."
            self.set_status("LISTENING")
        except Exception:
            pass

    def _p31_fail(self, err):
        self._p31_errs = getattr(self, "_p31_errs", 0) + 1
        self.settings.pop("live_model", None)
        try:
            self.heard_lbl.text = "> Live: %s" % err[:70]
        except Exception:
            pass
        write_crash("p31 live: %s" % err)
        if self._p31_errs >= 2:
            self._p31_failed = True                 # this session: back to the old way
        self._p31_stop()
        Clock.schedule_once(lambda dt: self.restart_listening(), 1.5)

    # ---------- every 0.2 s while Live is on ----------
    def _p31_poll(self):
        L = self._live()
        try:
            st = str(L.state())
        except Exception:
            st = "error"
        if st == "error":
            self._p31_fail(str(L.error or "error"))
            return
        if st == "off":
            return
        try:
            self.ring.level = max(0.0, min(1.0, int(L.level()) / 3000.0))
        except Exception:
            pass
        h = str(L.takeHeard() or "")
        s = str(L.takeSaid() or "")
        if h:
            self._p31_heard = (getattr(self, "_p31_heard", "") + h)[-160:]
            self._p31_said = ""
            self._awake_until = time.time() + SLEEP_AFTER
        if s:
            self._p31_said = (getattr(self, "_p31_said", "") + s)[-400:]
        if h or s:
            self.heard_lbl.text = "Suna (Live): %s\n> %s" % (
                self._p31_heard.strip(), self._p31_said.strip())
        # a finished exchange goes into the conversation log
        if h == "" and s == "" and (self._p31_heard or self._p31_said) and \
                time.time() - int(L.lastTalk()) / 1000.0 > 2.5:
            try:
                if self._p31_heard.strip():
                    self._p28_add("u", self._p31_heard.strip())
                if self._p31_said.strip():
                    self._p28_add("a", self._p31_said.strip())
            except Exception:
                pass
            self._p31_heard, self._p31_said = "", ""
        call = str(L.takeToolCall() or "")
        if call:
            self._p31_tool(call)
        if time.time() - int(L.lastTalk()) / 1000.0 > SLEEP_AFTER:
            self._p31_stop()
            self._awake_until = 0
            try:
                self.mic_state_lbl.text = "So rahi hoon - 'AFFI' bol kar jagayen"
            except Exception:
                pass
            Clock.schedule_once(lambda dt: self.restart_listening(), 0.5)

    def _p31_tool(self, raw):
        L = self._live()
        try:
            c = json.loads(raw)
            args = c.get("args") or {}
            spoken = getattr(self, "say", None)
            self.say = lambda *a, **k: None          # Live already talks; no phone voice
            try:
                self.do_action(args)
            finally:
                if spoken is not None:
                    self.say = spoken
                else:
                    del self.say
            L.sendToolResult(str(c.get("id", "")), str(c.get("name", "phone_action")), "done")
        except Exception as e:
            try:
                L.sendToolResult("", "phone_action", "failed: %s" % e)
            except Exception:
                pass

    # ---------- voice commands ----------
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t in ("live band", "live off", "live band karo"):
            self.settings["live"] = False
            self.save_settings()
            self._p31_stop()
            self.say("Theek hai, live band.")
            return None
        if t in ("live on", "live chalao", "live karo"):
            self.settings["live"] = True
            self._p31_failed = False
            self._p31_errs = 0
            self.save_settings()
            self.say("Theek hai, live on.")
            Clock.schedule_once(lambda dt: self.restart_listening(), 1.5)
            return None
        return super().run_command(text, original)
