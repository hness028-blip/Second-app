# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: HACKER THEMES (Settings > Theme):
#   Matrix Rain   - pure black + neon green (matrix / "Hacker" badge look)
#   Cyber Lock    - black + ice-cyan hologram (lock / HUD look)
#   Anonymous     - dark navy-black with red + electric blue (mask / system-override look)
#   Toxic Green   - deep green-black with lime glow
#   Phantom       - black + violet-pink neon
import affi_base as _base

NEW_THEMES65 = {
    "Matrix Rain": dict(BG=(0.0, 0.02, 0.0, 1), CARD=(0.0, 0.08, 0.02, 1),
                        BORDER=(0.0, 0.55, 0.15, 1), SHEET=(0.0, 0.05, 0.01, 1),
                        CYAN=(0.15, 1.00, 0.35), BLUE=(0.0, 0.80, 0.30),
                        PURPLE=(0.55, 1.00, 0.45), PINK=(0.80, 1.00, 0.40),
                        TEXT=(0.80, 1.0, 0.85, 1), MUTED=(0.30, 0.65, 0.40, 1)),
    "Cyber Lock": dict(BG=(0.01, 0.03, 0.05, 1), CARD=(0.02, 0.08, 0.12, 1),
                       BORDER=(0.10, 0.55, 0.70, 1), SHEET=(0.01, 0.05, 0.08, 1),
                       CYAN=(0.45, 0.95, 1.00), BLUE=(0.20, 0.65, 1.00),
                       PURPLE=(0.60, 0.80, 1.00), PINK=(0.75, 0.95, 1.00),
                       TEXT=(0.92, 1.0, 1.0, 1), MUTED=(0.45, 0.68, 0.76, 1)),
    "Anonymous": dict(BG=(0.03, 0.01, 0.05, 1), CARD=(0.10, 0.03, 0.08, 1),
                      BORDER=(0.75, 0.10, 0.25, 1), SHEET=(0.07, 0.02, 0.07, 1),
                      CYAN=(1.00, 0.20, 0.30), BLUE=(0.20, 0.50, 1.00),
                      PURPLE=(0.55, 0.30, 1.00), PINK=(1.00, 0.35, 0.55),
                      TEXT=(1, 0.93, 0.95, 1), MUTED=(0.75, 0.50, 0.62, 1)),
    "Toxic Green": dict(BG=(0.01, 0.04, 0.02, 1), CARD=(0.03, 0.11, 0.05, 1),
                        BORDER=(0.35, 0.85, 0.10, 1), SHEET=(0.02, 0.07, 0.03, 1),
                        CYAN=(0.65, 1.00, 0.10), BLUE=(0.30, 0.90, 0.35),
                        PURPLE=(0.85, 1.00, 0.20), PINK=(1.00, 0.95, 0.30),
                        TEXT=(0.93, 1.0, 0.88, 1), MUTED=(0.50, 0.70, 0.40, 1)),
    "Phantom": dict(BG=(0.02, 0.0, 0.04, 1), CARD=(0.08, 0.02, 0.13, 1),
                    BORDER=(0.60, 0.15, 0.85, 1), SHEET=(0.05, 0.01, 0.09, 1),
                    CYAN=(0.85, 0.30, 1.00), BLUE=(0.45, 0.35, 1.00),
                    PURPLE=(1.00, 0.30, 0.85), PINK=(0.30, 0.95, 1.00),
                    TEXT=(0.98, 0.93, 1, 1), MUTED=(0.65, 0.50, 0.80, 1)),
}
for _n, _t in NEW_THEMES65.items():
    if _n not in _base.THEMES:
        _base.THEMES[_n] = _t
        _base.THEME_NAMES.append(_n)
try:
    import affi_part18 as _p18
    for _n in NEW_THEMES65:                     # they also join the "new color every time" rotation
        if _n not in _p18.AUTO_THEMES:
            _p18.AUTO_THEMES.append(_n)
except Exception:
    pass
