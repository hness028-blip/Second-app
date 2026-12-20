# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: AFFI AGENT - she reads the screen, thinks, and does the job herself.
#   "agent whatsapp pe Ali ko bolo main 10 minute mein aa raha hoon"
#   "agent youtube pe naat lagao"
#   "agent chrome mein aaj ka mausam dhoondo"
#   "agent band" / "ruko"   -> stops the agent
# Needs: Accessibility ON for AFFI (type "accessibility").
# Safety: she will not pay, buy, delete, or change passwords - she stops instead.
# Also: Settings > "AFFI ki awaaz" - pick the phone voice or a Gemini voice.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import threading
import time

AGENT_MAX_STEPS = 14
AGENT_WORDS = ("agent ", "khud karo ", "khud kar do ", "ye kaam karo ", "ایجنٹ ")

AGENT_RULES = (
    "You are AFFI's phone agent. You control an Android phone step by step to finish "
    "the user's goal. Each turn you get the goal, the steps done so far, and the text "
    "now visible on the screen. Reply with ONLY one JSON object, nothing else:\n"
    '{"action": "...", "value": "...", "say": "..."}\n'
    "Actions:\n"
    "  open        value = app name to open (e.g. WhatsApp, YouTube, Chrome)\n"
    "  click       value = exact visible text or label of the button/item to tap\n"
    "  type        value = text to type into the text box that is on screen\n"
    "  enter       press Enter / Send / Search on the keyboard\n"
    "  back, home, scroll_down, scroll_up, wait\n"
    "  done        the goal is finished; value = short result for the user\n"
    "  fail        you cannot do it; value = short reason\n"
    "Rules: one action per reply. Use click with text that is really on the screen. "
    "To write to a chat, first click the message box, then type, then click Send. "
    "If a search box is needed, click the search icon (often 'Search') first. "
    "If the same action failed twice, try another way. "
    "NEVER pay money, buy, transfer, delete data, change passwords or security settings, "
    "or share private data with strangers - use fail for those. "
    "'say' is a very short Roman Urdu status line (max 8 words)."
)


# ---- faster answers: short spoken replies (less to think, less to speak) ----
def _short_replies():
    try:
        import affi_part2 as _p2
        for _k in list(_p2.LANG_REPLY):
            if "Keep spoken answers short" not in _p2.LANG_REPLY[_k]:
                _p2.LANG_REPLY[_k] = (_p2.LANG_REPLY[_k] + " Keep spoken answers short: 1 to "
                                      "3 sentences, unless the user asks for detail, code "
                                      "or a list.")
    except Exception:
        pass


VOICES = [("phone", "Phone ki awaaz"), ("Kore", "Kore (larki, saaf)"),
          ("Aoede", "Aoede (larki, naram)"), ("Leda", "Leda (larki, jawan)"),
          ("Zephyr", "Zephyr (larki, khush)"), ("Puck", "Puck (larka)"),
          ("Charon", "Charon (larka, gehri)")]


class AppPart16:

    # ---------------- one steady Gemini voice per answer ----------------
    # The answer arrives sentence by sentence. Asking Gemini for each sentence
    # gives a slightly different voice every time and soon hits the free limit
    # (then it falls back to the phone voice). So with the Gemini voice we
    # collect the whole answer and ask Gemini ONCE.
    # newest Gemini voice models first; the old one may be switched off by Google
    GV_MODELS = ["gemini-3.8-flash-lite-tts", "gemini-3.8-flash-tts",
                 "gemini-3.1-flash-tts-preview", "gemini-2.5-flash-preview-tts"]

    def _gv_fetch(self, key, text):
        import affi_part9
        good = self.settings.get("gv_model")
        models = ([good] if good else []) + [m for m in self.GV_MODELS if m != good]
        last = None
        for m in models:
            affi_part9.GV_MODEL = m
            try:
                path = super()._gv_fetch(key, text)
                self._gv_rest_until = 0
                if self.settings.get("gv_model") != m:
                    self.settings["gv_model"] = m
                    try:
                        self.save_settings()
                    except Exception:
                        pass
                return path
            except Exception as e:
                last = e
                msg = str(e)
                if "401" in msg or "403" in msg:     # bad key: other models won't help
                    break
        raise last if last else Exception("Gemini awaaz nahi mili")

    def _gemini_voice_active(self):
        try:
            return bool(self._voice_key()) and self._gv_on() \
                and self.settings.get("voice_name", "Kore") != "phone"
        except Exception:
            return False

    def _speak_add(self, text):
        if not self._gemini_voice_active():
            return super()._speak_add(text)
        self.heard_lbl.text = "> " + text
        self._gv_buf = (getattr(self, "_gv_buf", "") + " " + text).strip()
        ev = getattr(self, "_gv_flush_ev", None)
        if ev is not None:
            ev.cancel()
        self._gv_flush_ev = Clock.schedule_once(lambda dt: self._gv_flush(), 0.8)

    def _gv_flush(self):
        buf, self._gv_buf = getattr(self, "_gv_buf", ""), ""
        self._gv_flush_ev = None
        if buf:
            self._speak(buf, 0)

    # ---------------- voice choice in Settings ----------------
    def _apply_voice(self):
        v = self.settings.get("voice_name", "Kore")
        try:
            import affi_part9
            if v != "phone":
                affi_part9.GV_VOICE = v
        except Exception:
            pass
        self.settings["gemini_voice"] = (v != "phone")

    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        _short_replies()          # after every part is loaded (part12 changes Urdu too)
        self._apply_voice()

    def open_settings(self):
        super().open_settings()
        Clock.schedule_once(lambda dt: self._add_voice_section(), 0.1)

    def _add_voice_section(self):
        from kivy.uix.modalview import ModalView as _MV
        body = None
        for top in list(Window.children):
            if not isinstance(top, _MV):
                continue
            for w in top.walk():
                if isinstance(w, GridLayout) and any(
                        getattr(c, "text", "") == "Sunne ki zabaan" for c in w.children):
                    body = w
                    break
        if body is None or getattr(body, "_voice_added", False):
            return
        body._voice_added = True
        widgets = [make_label("AFFI ki awaaz", 16, TEXT, bold=True, height=28),
                   make_label("Gemini wali awaaz ke liye 'voice key' chahiye", 12, MUTED,
                              height=20)]
        grid = GridLayout(cols=2, spacing=dp(8), size_hint_y=None,
                          height=dp(58) * ((len(VOICES) + 2) // 2))
        btns = []

        def paint():
            cur = self.settings.get("voice_name", "Kore")
            for b, v in btns:
                b.border_color.rgba = (*CYAN, 1) if v == cur else BORDER

        for v, label in VOICES:
            b = PillButton(label, size_hint_y=None, height=dp(50))
            btns.append((b, v))

            def pick(_b, v=v):
                self.settings["voice_name"] = v
                self._gv_rest_until = 0
                self._gv_off_until = 0
                self._apply_voice()
                self.save_settings()
                paint()
                self.heard_lbl.text = "> awaaz: " + dict(VOICES)[v]
                self.say("Theek hai, ab main is awaaz mein bolungi.")
            b.bind(on_release=pick)
            grid.add_widget(b)
        test = PillButton("Awaaz test karo", size_hint_y=None, height=dp(50))
        test.bind(on_release=lambda *a: getattr(self, "_voice_test", lambda: None)())
        grid.add_widget(test)
        widgets.append(grid)
        for w in widgets:
            body.add_widget(w, index=2)     # just above "Self Test" and the version
        Clock.schedule_once(lambda dt: paint(), 0)

    def run_command(self, text, original=None):
        t = (text or "").lower().strip()
        raw = (original or text or "").strip()
        if t in ("agent band", "agent stop", "ruko", "ruk jao", "stop agent", "بس کرو"):
            self._agent_stop = True
            self._ag_status("Agent rok diya.", speak=True)
            return
        for w in AGENT_WORDS:
            if t.startswith(w):
                goal = raw[len(w):].strip()
                if goal:
                    self.agent_start(goal)
                else:
                    self._ag_status("Aise likhein: agent whatsapp pe Ali ko salam bhejo",
                                    speak=False)
                return
        return super().run_command(text, original)

    # ---------------- helpers ----------------
    def _ag_access(self):
        if not ANDROID:
            return None
        try:
            A = autoclass("org.affi.access.AffiAccess")
            return A if A.isOn() else None
        except Exception:
            return None

    def _ag_status(self, msg, speak=False):
        def ui(dt):
            try:
                self.heard_lbl.text = "> " + msg
            except Exception:
                pass
        Clock.schedule_once(ui)
        if speak and ANDROID and getattr(self, "tts", None) is not None \
                and self.settings.get("speak", True):
            try:                      # phone voice works even while AFFI is in the back
                self.tts.speak(autoclass("java.lang.String")(msg), 0, None, "affi_agent")
            except Exception:
                pass

    def _ag_open(self, name):
        name = (name or "").lower().replace(" app", "").strip()
        if not name:
            return False
        if not self.app_list:
            try:
                self.app_list = self.load_apps()
            except Exception:
                self.app_list = {}
        pkg = None
        for label, p in (self.app_list or {}).items():
            if label == name:
                pkg = p
                break
        if not pkg:
            for label, p in (self.app_list or {}).items():
                if name in label or label in name:
                    pkg = p
                    break
        if not pkg:
            for label, p in APPS.items():
                if label in name or name in label:
                    pkg = p
                    break
        if not pkg:
            return False
        ctx = PythonActivity.mActivity
        it = ctx.getPackageManager().getLaunchIntentForPackage(pkg)
        if it is None:
            return False
        it.addFlags(0x10000000 | 0x00200000)
        ctx.startActivity(it)
        return True

    @staticmethod
    def _ag_json(text):
        text = (text or "").strip()
        a, b = text.find("{"), text.rfind("}")
        if a < 0 or b <= a:
            raise ValueError("no JSON")
        return json.loads(text[a:b + 1])

    # ---------------- the agent ----------------
    def agent_start(self, goal):
        A = self._ag_access()
        if A is None:
            self._ag_status("Pehle Accessibility mein AFFI on karein (likhein: accessibility)",
                            speak=True)
            return
        if getattr(self, "_agent_running", False):
            self._ag_status("Agent pehle se kaam kar raha hai. 'ruko' bolein to ruk jayega.")
            return
        self._agent_running = True
        self._agent_stop = False
        self._ag_status("Agent shuru: " + goal, speak=True)
        threading.Thread(target=self._agent_loop, args=(goal, A), daemon=True).start()

    def _agent_loop(self, goal, A):
        history = []
        result = None
        try:
            key = self.get_key()
            for step in range(1, AGENT_MAX_STEPS + 1):
                if self._agent_stop:
                    result = "Agent rok diya gaya."
                    break
                try:
                    screen = str(A.screenText() or "")
                except Exception:
                    screen = ""
                prompt = ("GOAL: %s\n\nSTEPS DONE:\n%s\n\nSCREEN NOW (step %d):\n%s"
                          % (goal, "\n".join(history[-10:]) or "(none yet)", step,
                             screen[:2500] or "(empty / could not read)"))
                answer = self._call_gemini(key, AGENT_RULES,
                                           [{"role": "user", "parts": [{"text": prompt}]}],
                                           max_wait=40, fast=False)
                try:
                    act = self._ag_json(answer)
                except Exception:
                    history.append("%d. (reply was not JSON, asked again)" % step)
                    continue
                action = str(act.get("action", "")).lower().strip()
                value = str(act.get("value", "") or "").strip()
                say = str(act.get("say", "") or "").strip()
                if say:
                    self._ag_status("%d: %s" % (step, say))
                if action == "done":
                    result = value or "Kaam ho gaya."
                    break
                if action == "fail":
                    result = "Nahi ho saka: " + (value or "wajah maloom nahi")
                    break
                ok = self._ag_do(A, action, value)
                history.append("%d. %s %s -> %s" % (step, action, value[:60],
                                                    "ok" if ok else "FAILED"))
                time.sleep(2.2 if action == "open" else 1.4)
            else:
                result = "Bohat steps ho gaye, agent ruk gaya."
        except Exception as e:
            result = "Agent error: " + " ".join(str(e).split())[:80]
            write_crash("agent: " + str(e))
        finally:
            self._agent_running = False
            self._ag_status(result or "Agent khatam.", speak=True)
            try:
                from jnius import detach
                detach()
            except Exception:
                pass

    def _ag_do(self, A, action, value):
        steps = {
            "click": "click:" + value, "type": "type:" + value, "enter": "enter",
            "back": "back", "home": "home", "scroll_down": "scrolldown",
            "scroll_up": "scrollup",
        }
        if action == "open":
            return self._ag_open(value)
        if action == "wait":
            time.sleep(1.5)
            return True
        if action not in steps:
            return False
        A.run(steps[action])
        time.sleep(0.6)
        res = str(A.lastResult or "")
        return action not in ("click", "type") or res == "ok"
        
