# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: CLAUDE AI - OWNER ONLY
#   - Lives inside the hidden owner mode (the same place as "Mere Links").
#     On other phones it does not exist: no button, no command, nothing.
#   - Open: "claude kholo" (or the "Claude AI" button on the Mere Links page).
#     Ask straight away: "claude se poocho <sawal>".
#   - Talks to the owner's own server https://second-ai.hness028.workers.dev,
#     which keeps the Claude API key. The first time it asks for the Claude
#     owner password (OWNER_PASS on that server), checks it, and keeps it on
#     this phone only. If the server later says the password is wrong, it asks again.
import json
import re
import threading
import urllib.error
import urllib.request

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.core.clipboard import Clipboard
from kivy.uix.label import Label
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.textinput import TextInput

AI_SERVER = "https://second-ai.hness028.workers.dev"
MAX_KEEP = 30

OPEN_WORDS = ("claude kholo", "claude khol do", "claude open", "open claude", "claude ai",
              "claude ai kholo", "claude chat", "claude se baat", "claude se baat karo")
ASK_RE = re.compile(r"^(?:claude|clod|cloud|klaud)\s+(?:se|say|sy)\s+(?:poocho|pucho|puchho|poochho|puchiye|poochiye)\s*[:,-]?\s*(.+)$")


def _post(path, payload, timeout=90):
    """POST JSON to the AI server. Returns (status_code, dict)."""
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(AI_SERVER + path, data=body, method="POST",
                                 headers={"Content-Type": "application/json",
                                          "User-Agent": "Mozilla/5.0 ShutUp-App"})
    try:
        import ssl
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()
        with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
            txt = r.read().decode("utf-8", "ignore")
            code = r.status if hasattr(r, "status") else r.getcode()
    except urllib.error.HTTPError as e:
        txt = e.read().decode("utf-8", "ignore")
        code = e.code
    try:
        d = json.loads(txt)
    except Exception:
        d = {"error": ("HTTP %d " % code) + txt[:120]}
    return code, d


class AppPart52:

    # ------------------------------------------------------------ helpers
    def _p52_owner(self):
        try:
            return bool(self.is_owner())
        except Exception:
            return False

    def _p52_hist(self):
        h = self.settings.get("claude_chat") or []
        return [m for m in h if isinstance(m, dict) and m.get("role") in ("user", "assistant")]

    def _p52_save_hist(self, h):
        self.settings["claude_chat"] = h[-MAX_KEEP:]
        try:
            self.save_settings()
        except Exception:
            pass

    # ------------------------------------------------------------ password
    def _p52_ask_pass(self, then, note=""):
        sheet = ModalView(size_hint=(0.9, None), height=dp(290), background_color=(0, 0, 0, 0.7),
                          background="", auto_dismiss=True)
        box = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
        box.add_widget(make_label("Claude AI password", 18, TEXT, bold=True, halign="center"))
        box.add_widget(make_label(note or "Woh OWNER_PASS jo second-ai server par rakha hai",
                                  12, MUTED, halign="center", height=34))
        pw = TextInput(password=True, multiline=False, font_size=sp(20),
                       size_hint_y=None, height=dp(52), halign="center")
        box.add_widget(pw)
        msg = make_label("", 13, (1, 0.5, 0.5, 1), halign="center", height=24)
        box.add_widget(msg)
        ok = PillButton("OK", size_hint_y=None, height=dp(48))
        box.add_widget(ok)
        sheet.add_widget(box)

        def result(good, reason):
            ok.disabled = False
            if good:
                sheet.dismiss()
                then()
            else:
                msg.text = reason
                pw.text = ""

        def go(*a):
            p = (pw.text or "").strip()
            if not p:
                return
            ok.disabled = True
            msg.text = "..."

            def run():
                tries = [p]
                if p[:1].isalpha():                 # phone keyboards capitalise the first letter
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
                        Clock.schedule_once(lambda dt: result(True, ""))
                        return
                    if code != 403:
                        reason = "Server: " + str(d.get("error") or code)[:60]
                        break
                Clock.schedule_once(lambda dt: result(False, reason))
            threading.Thread(target=run, daemon=True).start()
        ok.bind(on_release=go)
        pw.bind(on_text_validate=go)
        sheet.open()

    def _p52_with_pass(self, then):
        if self.settings.get("claude_pass"):
            then()
        else:
            self._p52_ask_pass(then)

    # ------------------------------------------------------------ chat screen
    def claude_chat(self, first_question=None):
        if not self._p52_owner():
            return
        self._p52_with_pass(lambda: self._p52_screen(first_question))

    def _p52_bubble(self, role, text):
        me = role == "user"
        lbl = Label(text=text, font_size=sp(14), color=TEXT, halign="left", valign="top",
                    size_hint_y=None)
        lbl.bind(width=lambda w, v: setattr(w, "text_size", (v - dp(16), None)))
        lbl.bind(texture_size=lambda w, s: setattr(w, "height", s[1] + dp(16)))
        row = BoxLayout(size_hint_y=None, padding=(dp(4), dp(2)))
        lbl.bind(height=lambda w, h: setattr(row, "height", h + dp(6)))
        with lbl.canvas.before:
            Color(*((0.42, 0.24, 0.91, 0.9) if me else (1, 1, 1, 0.08)))
            bg = RoundedRectangle(radius=[dp(12)])
        lbl.bind(pos=lambda w, p: setattr(bg, "pos", p), size=lambda w, s: setattr(bg, "size", s))
        if me:
            row.add_widget(Widget(size_hint_x=0.15))
            row.add_widget(lbl)
        else:
            row.add_widget(lbl)
            row.add_widget(Widget(size_hint_x=0.05))
        return row

    def _p52_screen(self, first_question=None):
        if getattr(self, "_p52_sheet", None) is not None:
            if first_question:
                self._p52_send(first_question)
            return
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="", auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(80))
        head.add_widget(back)
        head.add_widget(make_label("Claude AI", 20, TEXT, bold=True, halign="center"))
        clear = PillButton("Clear", size_hint_x=None, width=dp(80))
        head.add_widget(clear)
        box.add_widget(head)

        lst = BoxLayout(orientation="vertical", size_hint_y=None, spacing=dp(6), padding=(0, dp(4)))
        lst.bind(minimum_height=lst.setter("height"))
        sv = ScrollView(do_scroll_x=False)
        sv.add_widget(lst)
        box.add_widget(sv)

        status = make_label("", 12, MUTED, height=20)
        box.add_widget(status)
        row = BoxLayout(size_hint_y=None, height=dp(56), spacing=dp(6))
        inp = TextInput(hint_text="Claude se poocho...", multiline=False, font_size=sp(15))
        send = PillButton("Send", size_hint_x=None, width=dp(76))
        cp = PillButton("Copy", size_hint_x=None, width=dp(72))
        for w in (inp, send, cp):
            row.add_widget(w)
        box.add_widget(row)
        sheet.add_widget(box)

        self._p52_sheet = sheet
        self._p52_w = {"lst": lst, "sv": sv, "status": status, "inp": inp, "send": send}
        for m in self._p52_hist():
            lst.add_widget(self._p52_bubble(m["role"], m["content"]))
        if not lst.children:
            lst.add_widget(self._p52_bubble("assistant", "Salam! Main Claude hoon. Kya poochna hai?"))
        Clock.schedule_once(lambda dt: setattr(sv, "scroll_y", 0), 0.2)

        def bye(*a):
            self._p52_sheet = None
            self._p52_w = None
            sheet.dismiss()

        def do_clear(*a):
            self._p52_save_hist([])
            lst.clear_widgets()
            lst.add_widget(self._p52_bubble("assistant", "Nayi baat shuru. Poochiye."))

        def do_copy(*a):
            h = self._p52_hist()
            last = next((m["content"] for m in reversed(h) if m["role"] == "assistant"), "")
            if last:
                Clipboard.copy(last)
                status.text = "Aakhri jawab copy ho gaya"

        def do_send(*a):
            t = (inp.text or "").strip()
            if t:
                inp.text = ""
                self._p52_send(t)
        back.bind(on_release=bye)
        clear.bind(on_release=do_clear)
        cp.bind(on_release=do_copy)
        send.bind(on_release=do_send)
        inp.bind(on_text_validate=do_send)
        sheet.open()
        if first_question:
            self._p52_send(first_question)

    def _p52_send(self, question):
        w = getattr(self, "_p52_w", None)
        if not w or getattr(self, "_p52_busy", False):
            return
        h = self._p52_hist() + [{"role": "user", "content": question}]
        self._p52_save_hist(h)
        w["lst"].add_widget(self._p52_bubble("user", question))
        w["status"].text = "Claude soch raha hai..."
        w["send"].disabled = True
        self._p52_busy = True
        Clock.schedule_once(lambda dt: setattr(w["sv"], "scroll_y", 0), 0.1)
        msgs = [{"role": m["role"], "content": m["content"]} for m in h[-MAX_KEEP:]]
        while msgs and msgs[0]["role"] != "user":
            msgs.pop(0)
        if msgs and hasattr(self, "_p53_memory"):
            # same memory as Gemini: saved facts, summary and recent talk go with the question
            msgs[-1] = {"role": "user", "content": self._p53_memory(msgs[-1]["content"])}
        try:
            self._p28_add("u", question)
        except Exception:
            pass
        pw = self.settings.get("claude_pass", "")

        self._p52_first = None

        def run():
            try:
                code, d = _post("/ai", {"pass": pw, "messages": msgs}, timeout=120)
            except Exception as e:
                code, d = 0, {"error": str(e)[:120]}
            Clock.schedule_once(lambda dt: self._p52_got(code, d, question))
        threading.Thread(target=run, daemon=True).start()

        # Gemini works on the same question at the same time; the first good answer is spoken
        if hasattr(self, "ask_gemini_text"):
            gq = self._p53_memory(question) if hasattr(self, "_p53_memory") else question

            def run_g():
                try:
                    g, ok = self.ask_gemini_text(gq), True
                except Exception as e:
                    g, ok = "Error: " + str(e)[:100], False
                Clock.schedule_once(lambda dt: self._p52_gemini(g, ok))
            threading.Thread(target=run_g, daemon=True).start()

    def _p52_gemini(self, text, ok):
        w = getattr(self, "_p52_w", None)
        if w:
            w["lst"].add_widget(self._p52_bubble("assistant", "Gemini ka jawab:\n" + text))
            Clock.schedule_once(lambda dt: setattr(w["sv"], "scroll_y", 0), 0.1)
        if ok and not getattr(self, "_p52_first", None):
            self._p52_first = "Gemini"
            try:
                self._p28_add("a", "[Gemini] " + text[:600])
            except Exception:
                pass
            if len(text) <= 300:
                try:
                    self.say(text)
                except Exception:
                    pass

    def _p52_got(self, code, d, question):
        self._p52_busy = False
        w = getattr(self, "_p52_w", None)
        if w:
            w["send"].disabled = False
            w["status"].text = ""
        if code == 403:
            # password changed on the server: drop the last question and ask again
            h = self._p52_hist()
            if h and h[-1]["role"] == "user":
                self._p52_save_hist(h[:-1])
            self.settings["claude_pass"] = ""
            if w:
                w["lst"].add_widget(self._p52_bubble("assistant", "Password ghalat hai, dobara daalein."))
            self._p52_ask_pass(lambda: self._p52_send(question), "Password ghalat tha, dobara daalein")
            return
        text = (d.get("text") or "").strip()
        if not text:
            text = "Error: " + str(d.get("error") or ("HTTP %s" % code))
            h = self._p52_hist()
            if h and h[-1]["role"] == "user":       # keep the chat valid for the next try
                self._p52_save_hist(h[:-1])
        else:
            self._p52_save_hist(self._p52_hist() + [{"role": "assistant", "content": text}])
            try:
                self._p28_add("a", "[Claude] " + text[:600])
            except Exception:
                pass
            first = not getattr(self, "_p52_first", None)
            self._p52_first = self._p52_first or "Claude"
            if not first:
                pass
            elif len(text) <= 300:
                try:
                    self.say(text)
                except Exception:
                    pass
            else:
                try:
                    self.say("Jawab screen par hai.")
                except Exception:
                    pass
        if w:
            w["lst"].add_widget(self._p52_bubble("assistant", ("Claude ka jawab:\n" + text) if code == 200 else text))
            Clock.schedule_once(lambda dt: setattr(w["sv"], "scroll_y", 0), 0.1)

    # ------------------------------------------------------------ voice / text commands
    def run_command(self, text, original=None):
        if self._p52_owner():
            t = " ".join((original or text or "").lower().strip(" .!?،").split())
            m = ASK_RE.match(t)
            if m:
                q = (original or text or "").strip()
                q = re.split(r"(?i)\b(?:poocho|pucho|puchho|poochho|puchiye|poochiye)\b", q, maxsplit=1)[-1]
                q = q.strip(" :,-") or m.group(1)
                self.claude_chat(q)
                return None
            if t in OPEN_WORDS:
                self.say("Claude khol rahi hoon.")
                self.claude_chat()
                return None
        return super().run_command(text, original)
