# AFFI part 38 - final look + Termux + code writing
#   * Bigger, shiny hacker-style ring (neon glow, scan sweep, ticks).
#   * MYRA-style bottom bar: Home | Tools | (BIG round MIC) | Memories | Chat
#     The big mic is the Gemini call button (on = call on).
#   * Live can write code (Python / Termux / anything): shows it in a box with Copy.
#   * Live can run Termux commands: "Termux update karo", "Termux mein python install karo".
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import math
import threading
from kivy.uix.behaviors import ButtonBehavior
from kivy.uix.floatlayout import FloatLayout
from kivy.graphics import Color, Line, Ellipse

# ---------------------------------------------------------------- shiny ring
try:
    import affi_widgets as _w
    _orig_draw = _w.CoreRing.draw

    def _shiny_draw(self, dt):
        _orig_draw(self, dt)
        try:
            cx, cy = self.center
            R = min(self.width, self.height) / 2 * 0.96
            if R <= 0:
                return
            t = self.t
            acc = getattr(self, "accent", None) or CYAN
            with self.canvas:
                # neon outer glow (3 soft layers)
                for k, al in ((3, 0.10), (2, 0.18), (1, 0.45)):
                    Color(*CYAN, al)
                    Line(circle=(cx, cy, R * 1.02), width=dp(1 + k * 1.6))
                # hacker ticks around the edge
                for i in range(72):
                    ang = math.radians(i * 5 + t * 8)
                    long_ = i % 6 == 0
                    r1 = R * (1.06 if long_ else 1.075)
                    r2 = R * 1.10
                    Color(*CYAN, 0.75 if long_ else 0.30)
                    Line(points=[cx + r1 * math.cos(ang), cy + r1 * math.sin(ang),
                                 cx + r2 * math.cos(ang), cy + r2 * math.sin(ang)],
                         width=dp(1.4 if long_ else 1))
                # radar scan sweep
                s = (t * 90) % 360
                for j in range(14):
                    Color(*acc, 0.22 * (1 - j / 14))
                    Line(circle=(cx, cy, R * 0.6, s - j * 3, s - j * 3 + 3), width=dp(10))
                # shiny highlight arc
                Color(1, 1, 1, 0.55)
                Line(circle=(cx, cy, R * 1.02, 300 + math.sin(t) * 20, 340 + math.sin(t) * 20),
                     width=dp(2.4))
        except Exception:
            pass

    # Kivy's Clock finds a scheduled method again by its __name__, so the
    # patched function must be reachable as both 'draw' and '_shiny_draw'
    _shiny_draw.__name__ = "draw"
    _w.CoreRing.draw = _shiny_draw
    _w.CoreRing._shiny_draw = _shiny_draw
except Exception:
    pass

# ---------------------------------------------------------------- Live tools
try:
    import affi_part31 as _p31
    _p31.TOOLS[0]["functionDeclarations"].append({
        "name": "write_code",
        "description": ("Write code, a script, Termux commands or a website for him and SHOW it "
                        "on screen with a Copy button. Use whenever he asks for any code "
                        "(Python, Termux/bash, HTML, Java ...). task = what the code must do."),
        "parameters": {"type": "OBJECT", "properties": {
            "task": {"type": "STRING"}}, "required": ["task"]}})
    _p31.TOOLS[0]["functionDeclarations"].append({
        "name": "termux",
        "description": ("Run a command in the Termux app. Examples: update -> 'pkg update -y "
                        "&& pkg upgrade -y'; install python -> 'pkg install python -y'; "
                        "install git -> 'pkg install git -y'. cmd = the full bash command."),
        "parameters": {"type": "OBJECT", "properties": {
            "cmd": {"type": "STRING"}}, "required": ["cmd"]}})
except Exception:
    pass


class BigMic(ButtonBehavior, Widget):
    """Big round glowing mic (MYRA style)."""

    def __init__(self, app, **kw):
        super().__init__(**kw)
        self.app = app
        self.t = 0
        Clock.schedule_interval(self._draw, 1 / 30)

    def _draw(self, dt):
        self.t += dt
        cx, cy = self.center
        r = min(self.width, self.height) / 2 * 0.80
        on = bool(getattr(self.app, "listening_on", False))
        pulse = (math.sin(self.t * 4) + 1) / 2 if on else 0
        self.canvas.clear()
        with self.canvas:
            for k in range(4):
                rr = r * (1.05 + 0.08 * k + 0.10 * pulse)
                Color(*CYAN, (0.16 if on else 0.06) * (1 - k / 4))
                Ellipse(pos=(cx - rr, cy - rr), size=(2 * rr, 2 * rr))
            Color(*((CYAN) if on else (0.25, 0.3, 0.38)), 1)
            Ellipse(pos=(cx - r, cy - r), size=(2 * r, 2 * r))
            Color(0.02, 0.05, 0.08, 1)
            ri = r * 0.86
            Ellipse(pos=(cx - ri, cy - ri), size=(2 * ri, 2 * ri))
            # mic drawing
            Color(*((CYAN) if on else (0.7, 0.75, 0.8)), 1)
            w, h = r * 0.34, r * 0.62
            Line(rounded_rectangle=(cx - w / 2, cy - h * 0.25, w, h, w / 2), width=dp(2.4))
            Line(circle=(cx, cy, r * 0.42, 100, 260), width=dp(2.2))
            Line(points=[cx, cy - r * 0.42, cx, cy - r * 0.58], width=dp(2.2))
            Line(points=[cx - r * 0.18, cy - r * 0.58, cx + r * 0.18, cy - r * 0.58], width=dp(2.2))


class NavBtn(ButtonBehavior, BoxLayout):
    def __init__(self, text, **kw):
        super().__init__(orientation="vertical", **kw)
        self.add_widget(make_label(text, 13, TEXT, bold=True, halign="center"))


class AppPart38:

    def build_main(self):
        root = super().build_main()
        try:
            self._p38_home(root)
        except Exception as e:
            write_crash("p38 home: %s" % e)
        return root

    def _p38_home(self, root):
        # smaller answer box -> more room for the ring
        try:
            box = self.heard_lbl.parent.parent
            box.height = dp(96)
        except Exception:
            pass
        try:
            root.spacing = dp(6)
        except Exception:
            pass
        bar = FloatLayout(size_hint_y=None, height=dp(96))
        row = BoxLayout(size_hint=(1, None), height=dp(56), pos_hint={"x": 0, "y": 0})
        items = (("Home", lambda: None),
                 ("Tools", lambda: self.run_command("tools")),
                 None,
                 ("Memories", lambda: self.run_command("kya yaad hai")),
                 ("Chat", lambda: self.open_chat()))
        for it in items:
            if it is None:
                row.add_widget(Widget(size_hint_x=1.4))
                continue
            b = NavBtn(it[0])
            b.bind(on_release=lambda w, f=it[1]: f())
            row.add_widget(b)
        bar.add_widget(row)
        self.big_mic = BigMic(self, size_hint=(None, None), size=(dp(92), dp(92)),
                              pos_hint={"center_x": 0.5, "y": 0.02})
        self.big_mic.bind(on_release=lambda *a: self.toggle_mic())
        bar.add_widget(self.big_mic)
        root.add_widget(bar)

    # ---------- Live tools: code + termux ----------
    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        name = c.get("name")
        args = c.get("args") or {}
        L = self._live()
        if name == "write_code":
            task = str(args.get("task", ""))
            self._p38_keep = True
            try:
                self.busy = False
                self.ask_ai(task, force_kind="code")
            except Exception as e:
                write_crash("p38 code: %s" % e)
            finally:
                self._p38_keep = False
            try:
                L.sendToolResult(str(c.get("id", "")), "write_code",
                                 "code screen par likh rahi hoon, 20-30 second")
            except Exception:
                pass
            return None
        if name == "termux":
            res = self._p38_termux(str(args.get("cmd", "")))
            try:
                L.sendToolResult(str(c.get("id", "")), "termux", res)
            except Exception:
                pass
            return None
        return super()._p31_tool(raw)

    def stop_listening(self):
        if getattr(self, "_p38_keep", False):
            return None                      # writing code: don't hang up the call
        return super().stop_listening()

    def _p38_termux(self, cmd):
        if not ANDROID or not cmd:
            return "command nahi mili"
        try:
            D = autoclass("org.affi.access.AffiDo")
            return str(D.termux(cmd))
        except Exception as e:
            return "termux error: %s" % e

    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t.startswith("termux "):
            self.say(self._p38_termux((original or text).strip()[7:]))
            return None
        return super().run_command(text, original)
