# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part:
#   * Mic OFF -> a red slash across the mic (not just a dark mic).
#   * The "Mood / Assistant" button at the top is gone (Mood is in the sections below and in Settings).
#   * Settings -> OWNER section (only on the owner's phone, owner mode on):
#       Claude AI, Users (list + plans + block), "Sab ko update bhejo".
#   * Update push from the owner: in "users dikhao" (or the /panel page) the owner sends the
#     newest build to one user ("Update bhejo") or to everyone ("Sab ko update bhejo").
#     That phone then shows a full screen "Update zaroori hai" with one Install button and the app
#     doesn't go on until the new build is installed (Android always asks the user to tap Install).
import base64
import re
import threading
import time

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.clock import Clock
from kivy.graphics import Color, Line
from kivy.uix.modalview import ModalView

SMART_CHAT = (
    "You are ShutUp, a smart, warm AI assistant talking with {name} in the ShutUp app chat. "
    "Talk like a thoughtful expert friend. His typing has typos and Roman Urdu spellings: always work "
    "out what he means and answer it. NEVER reply that you didn't understand a typed message; pick the "
    "most sensible meaning (use the earlier chat and any screenshot info) and answer, asking one short "
    "question only if it is truly impossible to tell. When he asks about a problem, error or screenshot: "
    "say exactly what is wrong, why, and the fix step by step. Give complete, specific answers, not one "
    "liners, but no fluff. Reply in the language and script he writes in (Roman Urdu if he writes Roman "
    "Urdu). Code and commands in English. Facts about him: {facts}"
)
CHAT_SKIP = ("website", "web site", "webpage", "landing page", "code likh", "code banao", "script",
             "python", "javascript", "html")

# ---------------------------------------------------------------- mic slash
try:
    import affi_part38 as _p38
    _orig_draw = _p38.BigMic._draw

    def _slash_draw(self, dt):
        _orig_draw(self, dt)
        if not bool(getattr(self.app, "listening_on", False)):
            cx, cy = self.center
            r = min(self.width, self.height) / 2 * 0.80
            with self.canvas:
                Color(0.02, 0.05, 0.08, 1)
                Line(points=[cx - r * 0.55, cy + r * 0.55, cx + r * 0.55, cy - r * 0.55], width=dp(4.2))
                Color(1, 0.25, 0.3, 1)
                Line(points=[cx - r * 0.55, cy + r * 0.55, cx + r * 0.55, cy - r * 0.55], width=dp(2.4))

    _p38.BigMic._draw = _slash_draw
    _p38.BigMic._slash_draw = _slash_draw   # Kivy Clock looks the method up by its own name
except Exception:
    pass


class AppPart62:

    # ------------------------------------------------------------ home
    def build_main(self):
        root = super().build_main()
        for d in (0.5, 2.0, 4.5):
            Clock.schedule_once(lambda dt: self._p62_home(), d)
        return root

    def _p62_home(self):
        b = getattr(self, "mood_btn", None)
        try:
            if b is not None and b.parent is not None:
                b.parent.remove_widget(b)
        except Exception:
            pass

    # ------------------------------------------------------------ owner rows in Settings
    def _p62_owner(self):
        try:
            return bool(self.is_owner())
        except Exception:
            return False

    def open_settings(self):
        r = super().open_settings()
        if self._p62_owner():
            Clock.schedule_once(lambda dt: self._p62_settings_rows(), 0)
        return r

    def _p62_settings_rows(self):
        try:
            from kivy.core.window import Window
            from kivy.uix.gridlayout import GridLayout
            from affi_part33 import SRow, _head
            sheet = None
            for w in Window.children:
                if isinstance(w, ModalView):
                    sheet = w
                    break
            if sheet is None:
                return
            body = None
            for w in sheet.walk():
                if isinstance(w, GridLayout) and w.cols == 1:
                    body = w
                    break
            if body is None or getattr(body, "_p62_done", False):
                return
            body._p62_done = True

            def row(title, value, fn):
                rw = SRow(title, lambda: value)
                rw.bind(on_release=lambda *a: (sheet.dismiss(), fn()))
                body.add_widget(rw, index=1)

            # added in reverse, each lands just above the footer
            body.add_widget(_head("OWNER (sirf aap)"), index=1)
            row("Claude AI", "Claude se baat / code", lambda: self.claude_chat())
            row("Users", "Saare users, plans, block, update", lambda: self.users_screen())
            row("Sab ko update bhejo", "Har user ke phone par naya build", self._p62_push_all)
        except Exception as e:
            try:
                write_crash("p62 settings: %s" % e)
            except Exception:
                pass

    def _p62_push_all(self):
        def go(pw):
            def run():
                try:
                    from affi_part47 import _api
                    _api({"pass": pw, "action": "pushall"})
                    Clock.schedule_once(lambda dt: self.say("Sab users ko update bhej diya."))
                except Exception as e:
                    err = str(e)[:60]
                    Clock.schedule_once(lambda dt: self.say("Update nahi gaya: " + err))
            threading.Thread(target=run, daemon=True).start()
        try:
            self._p47_pass(go)
        except Exception as e:
            self.say("Update nahi gaya: " + str(e)[:60])

    # ------------------------------------------------------------ update pushed by the owner
    def on_start(self):
        r = super().on_start()
        Clock.schedule_interval(lambda dt: self._p62_check_push(), 60)
        Clock.schedule_once(lambda dt: self._p62_check_push(), 12)
        return r

    def _p62_check_push(self):
        p = getattr(self, "_p46_p", None) or self.settings.get("plan_cache") or {}
        try:
            push = int(p.get("push") or 0)
        except Exception:
            push = 0
        if not push or push <= int(self.settings.get("push_seen") or 0):
            return
        if getattr(self, "_p62_checking", False) or getattr(self, "_p62_view", None):
            return
        self._p62_checking = True

        def run():
            try:
                import affi_part20 as p20
                latest, mine = p20._fetch_latest(), p20.MY_BUILD
            except Exception:
                latest, mine = None, 0
            Clock.schedule_once(lambda dt: self._p62_after(push, latest, mine))
        threading.Thread(target=run, daemon=True).start()

    def _p62_after(self, push, latest, mine):
        self._p62_checking = False
        if latest is None:
            return
        if latest <= mine:                     # already on the newest build
            self.settings["push_seen"] = push
            try:
                self.save_settings()
            except Exception:
                pass
            return
        if self._p62_owner():                  # never lock the owner's own phone
            self.say("Naya build %d aaya hai. 'Update' bolein." % latest)
            self.settings["push_seen"] = push
            try:
                self.save_settings()
            except Exception:
                pass
            return
        self._p62_show(latest)

    def _p62_show(self, latest):
        v = ModalView(size_hint=(1, 1), background_color=(0.02, 0.04, 0.08, 0.97), background="",
                      auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=dp(28), spacing=dp(16))
        box.add_widget(Widget())
        box.add_widget(make_label("Update zaroori hai", 26, TEXT, bold=True, halign="center", height=44))
        box.add_widget(make_label("ShutUp ka naya version (build %d) aa gaya hai.\nAage chalne ke liye "
                                  "Update dabayein, download ho jaye to us par tap karke Install dabayein."
                                  % latest, 16, MUTED, halign="center", height=110))
        b = PillButton("Update karein", size_hint_y=None, height=dp(58))
        b.bind(on_release=lambda *a: self._p20_download())
        box.add_widget(b)
        box.add_widget(Widget())
        v.add_widget(box)
        self._p62_view = v
        v.open()
        try:
            self.say("ShutUp ka naya update aaya hai. Update dabayein aur install karein.")
        except Exception:
            pass

    # ------------------------------------------------------------ Claude password box that works on every keyboard
    def _p52_ask_pass(self, then, note=""):
        from kivy.uix.textinput import TextInput
        from affi_part52 import _post
        sheet = ModalView(size_hint=(0.92, None), height=dp(320), background_color=(0, 0, 0, 0.75),
                          background="", auto_dismiss=True)
        box = Card(orientation="vertical", radius=20, padding=dp(16), spacing=dp(10))
        box.add_widget(make_label("Claude AI password", 18, TEXT, bold=True, halign="center", height=30))
        box.add_widget(make_label(note or "Woh OWNER_PASS jo second-ai server par rakha hai", 12, MUTED,
                                  halign="center", height=30))
        pw = TextInput(multiline=False, font_size=sp(20), size_hint_y=None, height=dp(54),
                       halign="center", keyboard_suggestions=False, input_type="text", write_tab=False,
                       background_color=(0.1, 0.12, 0.18, 1), foreground_color=(1, 1, 1, 1),
                       cursor_color=(1, 1, 1, 1), hint_text="password yahan likhein",
                       hint_text_color=(0.6, 0.6, 0.7, 1))
        box.add_widget(pw)
        msg = make_label("", 14, (1, 0.6, 0.6, 1), halign="center", height=26)
        box.add_widget(msg)
        ok = PillButton("OK", size_hint_y=None, height=dp(50))
        box.add_widget(ok)
        sheet.add_widget(box)

        def result(good, reason):
            ok.disabled = False
            if good:
                sheet.dismiss()
                then()
            else:
                msg.text = reason

        def go(*a):
            p = (pw.text or "").strip()
            if not p:
                msg.text = "Pehle password likhein"
                return
            ok.disabled = True
            msg.text = "Check ho raha hai..."
            self._p62_claude_pass(p, lambda good, reason: Clock.schedule_once(lambda dt: result(good, reason)))
        ok.bind(on_release=go)
        pw.bind(on_text_validate=go)
        sheet.open()
        Clock.schedule_once(lambda dt: setattr(pw, "focus", True), 0.4)

    def _p62_claude_pass(self, p, done):
        from affi_part52 import _post

        def run():
            tries = [p]
            if p[:1].isalpha():
                tries.append(p[:1].swapcase() + p[1:])
            reason = "Password ghalat hai"
            for q in tries:
                try:
                    code, d = _post("/owner", {"pass": q}, timeout=20)
                except Exception as e:
                    reason = "Server: " + str(e)[:60]
                    break
                if code == 200 and d.get("ok"):
                    self.settings["claude_pass"] = q
                    try:
                        self.save_settings()
                    except Exception:
                        pass
                    return done(True, "")
                if code != 403:
                    reason = "Server: " + str(d.get("error") or code)[:60]
                    break
            done(False, reason)
        threading.Thread(target=run, daemon=True).start()

    # "claude password <pass>" typed in the home box also works
    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        m = re.match(r"^(?:claude|clod|cloud)\s+(?:password|pass|pasword)\s+(\S+)\s*$", raw, re.I)
        if m and self._p62_owner():
            self.heard_lbl.text = "> Claude password check ho raha hai..."

            def done(good, reason):
                Clock.schedule_once(lambda dt: self.say(
                    "Claude password sahi hai, ab 'claude kholo' bolein." if good else reason))
            self._p62_claude_pass(m.group(1), done)
            return None
        return super().run_command(text, original)

    # ------------------------------------------------------------ smarter typed chat
    def ask_ai(self, text, force_kind=None, source="main"):
        low = str(text or "").lower()
        if source == "main" and force_kind is None and getattr(self, "chat_open", False) \
                and not any(w in low for w in CHAT_SKIP):
            self._p62_chat(str(text))
            return None
        return super().ask_ai(text, force_kind, source)

    def _p62_chat(self, text):
        img = getattr(self, "pending_image", None)
        self.pending_image = None
        try:
            self.add_bubble("user", ("[Picture]  " if img else "") + text)
            self.chat_typing(True)
        except Exception:
            pass
        threading.Thread(target=self._p62_chat_run, args=(text, img), daemon=True).start()

    def _p62_key(self):
        try:
            return self._voice_key() or self.get_key()
        except Exception:
            try:
                return self.get_key()
            except Exception:
                return ""

    def _p62_chat_run(self, text, img):
        key = self._p62_key()
        err = ""
        try:
            # 1) a picture: Gemini reads every word on it once; the text is kept for follow-ups
            if img:
                with open(img, "rb") as f:
                    data = base64.b64encode(f.read()).decode("ascii")
                desc = self._call_gemini(
                    key, "You read screenshots and photos for an assistant. Write out ALL visible text "
                         "exactly (every error message, code, number, button), then describe in 2-3 lines "
                         "what the screen shows.",
                    [{"role": "user", "parts": [{"inline_data": {"mime_type": "image/jpeg", "data": data}},
                                                {"text": "Transcribe and describe this image."}]}],
                    max_wait=60, fast=False)
                self._p62_img = (desc, time.time())
            ctx = ""
            im = getattr(self, "_p62_img", None)
            if im and time.time() - im[1] < 1800:
                ctx = "[Screenshot/picture he sent - its text and contents:\n%s]\n\n" % im[0][:4000]
            hist = list(getattr(self, "_p62_hist", []))[-16:]
            name = self.settings.get("name", "Aftab")
            facts = "; ".join(getattr(self, "memories", [])[-30:]) or "nothing yet"
            system = SMART_CHAT.format(name=name, facts=facts)
            answer = ""
            # 2) owner with Claude: Claude answers
            if self._p62_owner() and self.settings.get("claude_pass"):
                try:
                    from affi_part52 import _post
                    msgs = [{"role": r, "content": t} for r, t in hist]
                    msgs.append({"role": "user", "content": system + "\n\n" + ctx + text})
                    code, d = _post("/ai", {"pass": self.settings.get("claude_pass"), "messages": msgs},
                                    timeout=120)
                    answer = (d.get("text") or "").strip()
                except Exception:
                    answer = ""
            # 3) everyone else (or Claude failed): Gemini, the strong model
            if not answer:
                contents = [{"role": "model" if r == "assistant" else "user", "parts": [{"text": t}]}
                            for r, t in hist]
                contents.append({"role": "user", "parts": [{"text": ctx + text}]})
                answer = self._call_gemini(key, system, contents, max_wait=60, fast=False).strip()
            hist += [("user", text), ("assistant", answer)]
            self._p62_hist = hist[-20:]
        except Exception as e:
            answer, err = "", str(e)[:120]

        def ui(dt):
            try:
                self.chat_typing(False)
            except Exception:
                pass
            if err:
                self.add_bubble("ai", "Error: " + err)
                return
            self.add_bubble("ai", answer)
            try:
                self.say(answer if len(answer) < 350 else answer[:350].rsplit(".", 1)[0] + ".")
            except Exception:
                pass
        Clock.schedule_once(ui)
