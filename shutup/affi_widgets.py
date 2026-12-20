# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
from affi_base import *  # noqa


class Card(BoxLayout):
    def __init__(self, radius=20, fill=None, border=None, **kw):
        fill = fill or CARD
        border = border or BORDER
        super().__init__(**kw)
        self.radius = dp(radius)
        with self.canvas.before:
            self.fill_color = Color(*fill)
            self.bg = RoundedRectangle(radius=[self.radius])
            self.border_color = Color(*border)
            self.bd = Line(rounded_rectangle=(0, 0, 10, 10, self.radius), width=1.1)
        self.bind(pos=self._redraw, size=self._redraw)

    def _redraw(self, *a):
        self.bg.pos = self.pos
        self.bg.size = self.size
        self.bd.rounded_rectangle = (self.x, self.y, self.width, self.height, self.radius)



class PillButton(ButtonBehavior, Card):
    def __init__(self, text, **kw):
        super().__init__(radius=26, **kw)
        self.add_widget(make_label(text, 16, TEXT, bold=True, halign="center"))

    def on_press(self):
        self.border_color.rgba = (*CYAN, 1)

    def on_release(self):
        self.border_color.rgba = BORDER



class MoodRow(ButtonBehavior, Card):
    def __init__(self, name, desc, color, active, **kw):
        fill = (color[0] * 0.25, color[1] * 0.12, color[2] * 0.22, 1) if active else CARD
        border = (*color, 1) if active else BORDER
        super().__init__(radius=18, fill=fill, border=border,
                         padding=(dp(14), dp(8)), spacing=dp(12),
                         size_hint_y=None, height=dp(72), **kw)
        dot = Widget(size_hint_x=None, width=dp(14))
        with dot.canvas:
            Color(*color, 1)
            dot_e = Ellipse(size=(dp(12), dp(12)))
        dot.bind(pos=lambda w, p: setattr(dot_e, "pos", (w.x, w.center_y - dp(6))),
                 size=lambda w, s: setattr(dot_e, "pos", (w.x, w.center_y - dp(6))))
        self.add_widget(dot)
        col = BoxLayout(orientation="vertical")
        col.add_widget(make_label(name, 19, (*color, 1) if active else TEXT, bold=True))
        col.add_widget(make_label(desc, 13, MUTED))
        self.add_widget(col)
        if active:
            self.add_widget(make_label("Active", 15, (*color, 1), bold=True,
                                       halign="right", height=None))
            self.children[0].size_hint_x = None
            self.children[0].width = dp(64)



class StatCard(Card):
    def __init__(self, title, **kw):
        super().__init__(orientation="vertical", padding=(dp(14), dp(10)), **kw)
        self.title = make_label(title, 13, MUTED)
        self.value = make_label("--", 22, TEXT, bold=True)
        self.sub = make_label("", 12, MUTED)
        self.add_widget(self.title)
        self.add_widget(self.value)
        self.add_widget(self.sub)



class MicButton(ButtonBehavior, Widget):
    def __init__(self, **kw):
        super().__init__(**kw)
        self.active = True
        self.lbl = make_label("MIC", 16, TEXT, bold=True, halign="center", font=MONO)
        self.add_widget(self.lbl)
        self.bind(pos=self.draw, size=self.draw)

    def set_active(self, on):
        self.active = on
        self.lbl.text = "MIC" if on else "OFF"
        self.draw()

    def draw(self, *a):
        self.canvas.before.clear()
        r = min(self.width, self.height) / 2
        cx, cy = self.center
        with self.canvas.before:
            if self.active:
                Color(*CYAN, 0.18)
                Ellipse(pos=(cx - r, cy - r), size=(2 * r, 2 * r))
                Color(*CYAN, 1)
            else:
                Color(0.10, 0.14, 0.20, 1)
                Ellipse(pos=(cx - r, cy - r), size=(2 * r, 2 * r))
                Color(0.4, 0.45, 0.5, 1)
            Line(circle=(cx, cy, r - dp(2)), width=dp(1.6))
        self.lbl.size = (2 * r, 2 * r)
        self.lbl.pos = (cx - r, cy - r)



class CoreRing(Widget):
    """Animated HUD ring. level = mic loudness 0..1, battery = 0..100."""

    def __init__(self, **kw):
        super().__init__(**kw)
        self.t = 0
        self.level = 0.0
        self.shown_level = 0.0
        self.battery = 0
        self.listening = False
        self.accent = PINK
        Clock.schedule_interval(self.draw, 1 / 30)

    def draw(self, dt):
        speed = 2.2 if self.listening else 1.0
        self.t += dt * speed
        self.shown_level += (self.level - self.shown_level) * 0.25
        lvl = self.shown_level
        cx, cy = self.center
        R = min(self.width, self.height) / 2 * 0.92
        if R <= 0:
            return
        self.canvas.clear()
        with self.canvas:
            # voice glow (grows when you speak)
            for k in range(4):
                r = R * (0.55 + 0.05 * k) * (1 + 0.12 * lvl)
                Color(*CYAN, (0.05 + 0.10 * lvl) * (1 - k / 4))
                Ellipse(pos=(cx - r, cy - r), size=(2 * r, 2 * r))

            # thin static rings
            for f, a in ((1.0, 0.22), (0.88, 0.16), (0.66, 0.14)):
                Color(0.35, 0.55, 0.75, a)
                Line(circle=(cx, cy, R * f), width=1)

            # battery ring (segments)
            segs = 48
            on = int(segs * self.battery / 100)
            seg_color = CYAN if self.battery > 20 else (1, 0.35, 0.35)
            for i in range(segs):
                a0 = i * 360 / segs + 1.5
                a1 = a0 + 360 / segs - 3
                if i < on:
                    Color(*seg_color, 0.95)
                else:
                    Color(0.25, 0.32, 0.42, 0.35)
                Line(circle=(cx, cy, R * 0.94, a0, a1), width=dp(1.6))

            # rotating silver arcs
            a = self.t * 35
            Color(0.78, 0.84, 0.93, 0.9)
            Line(circle=(cx, cy, R * 0.80, a, a + 115), width=dp(2.2))
            Line(circle=(cx, cy, R * 0.80, a + 180, a + 240), width=dp(2.2))

            # counter-rotating arc in the mood color
            b = -self.t * 55
            Color(*self.accent, 0.85)
            Line(circle=(cx, cy, R * 0.72, b, b + 50), width=dp(1.6))
            Color(*PURPLE, 0.6)
            Line(circle=(cx, cy, R * 0.72, b + 160, b + 190), width=dp(1.6))

            # radar sweep while listening
            if self.listening:
                sweep = self.t * 120
                for k in range(14):
                    ang = math.radians(sweep - k * 3)
                    Color(*CYAN, 0.30 * (1 - k / 14))
                    Line(points=[cx, cy,
                                 cx + R * 0.64 * math.sin(ang),
                                 cy + R * 0.64 * math.cos(ang)], width=dp(1))

            # crosshair marks
            Color(0.35, 0.55, 0.75, 0.6)
            s = dp(7)
            for i in range(8):
                ang = math.radians(i * 45)
                x = cx + R * 1.03 * math.sin(ang)
                y = cy + R * 1.03 * math.cos(ang)
                Line(points=[x - s, y, x + s, y], width=1)
                Line(points=[x, y - s, x, y + s], width=1)



# ---------------- voice listener ----------------
if ANDROID:
    class VoiceListener(PythonJavaClass):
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
            Clock.schedule_once(lambda dt: self.app.restart_listening(), 1)

        @java_method("(Landroid/os/Bundle;)V")
        def onResults(self, results):
            text = ""
            matches = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            if matches is not None and matches.size() > 0:
                text = matches.get(0)
            Clock.schedule_once(lambda dt: self.app.on_heard(text))

        @java_method("(Landroid/os/Bundle;)V")
        def onPartialResults(self, results):
            pass

        @java_method("(ILandroid/os/Bundle;)V")
        def onEvent(self, event_type, params):
            pass



