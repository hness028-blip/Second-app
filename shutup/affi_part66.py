# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: HACKER ART INSIDE THE RING (only in the round circle, original drawing):
#   a glowing hooded-hacker silhouette with pulsing eyes + falling matrix streaks, drawn faintly
#   behind the SHUTUP name / time. Uses the current theme colour (try Matrix Rain / Cyber Lock themes).
#   "ring art band" / "ring art on" turns it off / on.
import math

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.graphics import Color, Ellipse, Line, Triangle

try:
    import affi_widgets as _w
    _prev_draw = _w.CoreRing.draw
    _ON = {"art": True}

    def _art_draw(self, dt):
        _prev_draw(self, dt)
        if not _ON["art"]:
            return
        try:
            cx, cy = self.center
            R = min(self.width, self.height) / 2 * 0.92
            if R <= 0:
                return
            t = self.t
            s = R * 0.50
            col = CYAN
            with self.canvas:
                # matrix streaks falling inside the circle
                for i in range(15):
                    fx = -0.72 + i * 0.103
                    x = cx + fx * R * 0.62 * 1.6
                    half = math.sqrt(max(0.0, (R * 0.60) ** 2 - (x - cx) ** 2))
                    if half < dp(8):
                        continue
                    top = cy + half
                    ph = ((t * (0.35 + 0.05 * (i % 4)) + i * 0.37) % 1.0)
                    y1 = top - ph * 2 * half
                    y0 = max(cy - half, y1 - half * 0.45)
                    if y1 > y0:
                        Color(*col, 0.16)
                        Line(points=[x, y0, x, y1], width=dp(1.6), dash_length=dp(2), dash_offset=dp(2))
                # shoulders
                Color(*col, 0.10)
                Triangle(points=[cx - 1.05 * s, cy - 0.62 * R * 0.62, cx + 1.05 * s, cy - 0.62 * R * 0.62,
                                 cx, cy - 0.12 * s])
                # hood
                Color(*col, 0.13)
                Ellipse(pos=(cx - 0.62 * s, cy - 0.30 * s), size=(1.24 * s, 1.50 * s))
                Color(*col, 0.45)
                Line(ellipse=(cx - 0.62 * s, cy - 0.30 * s, 1.24 * s, 1.50 * s), width=dp(1.1))
                # dark face opening
                Color(0, 0, 0, 0.55)
                Ellipse(pos=(cx - 0.38 * s, cy - 0.05 * s), size=(0.76 * s, 0.95 * s))
                Color(*col, 0.30)
                Line(ellipse=(cx - 0.38 * s, cy - 0.05 * s, 0.76 * s, 0.95 * s), width=dp(1))
                # glowing eyes
                glow = 0.55 + 0.40 * math.sin(t * 3.0)
                for ex in (-0.17, 0.05):
                    Color(*col, 0.25 * glow)
                    Ellipse(pos=(cx + ex * s - 0.04 * s, cy + 0.36 * s - 0.04 * s), size=(0.20 * s, 0.11 * s))
                    Color(1, 1, 1, 0.75 * glow)
                    Ellipse(pos=(cx + ex * s, cy + 0.36 * s), size=(0.12 * s, 0.035 * s))
        except Exception:
            pass

    _art_draw.__name__ = "draw"
    _w.CoreRing.draw = _art_draw
    _w.CoreRing._shiny_draw = _art_draw
    _w.CoreRing._art_state = _ON
except Exception:
    pass


class AppPart66:
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?").split())
        try:
            import affi_widgets as w
            st = w.CoreRing._art_state
            if t in ("ring art band", "ring art off", "hacker art band"):
                st["art"] = False
                self.say("Ring ki tasveer band kar di.")
                return None
            if t in ("ring art on", "ring art chalu", "hacker art on"):
                st["art"] = True
                self.say("Ring mein hacker tasveer on kar di.")
                return None
        except Exception:
            pass
        return super().run_command(text, original)
