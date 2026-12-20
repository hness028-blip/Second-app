# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: MONEY CALC tool (replaces the earbuds tool)
#   Screen with 3 boxes (Amount, Percent / rate, Number) and buttons:
#     EMI (loan monthly payment: amount, yearly % rate, months)
#     Percent (X% of amount, amount + X%, amount - X%)
#     Profit (cost = Amount, selling price = Number -> profit and profit %)
#     Split (bill = Amount, people = Number, optional tip % = Percent)
#   Voice: "money calc", "emi nikalo", "bill split", "percent nikalo".
#   Pure Python, no permissions - cannot crash the app (every step is guarded).
import json
import re

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.clock import Clock
from kivy.uix.modalview import ModalView
from kivy.uix.textinput import TextInput

try:
    import affi_part12 as _p12
    _t = ("Money Calc", "money calc")
    if _t not in _p12.TOOL_LIST:
        _p12.TOOL_LIST.append(_t)
except Exception:
    pass


IMG_W = r"(image|images|tasveer|tasveeren|tasweer|picture|pic|photo|logo|poster|wallpaper|painting|drawing|art)"
IMG_DO = r"(banao|bana do|bana dena|bana de|banana|bnao|create|generate|draw|design|chahiye|chahie|banao na)"
IMG_RE = re.compile(r"\b" + IMG_W + r"\b.*\b" + IMG_DO + r"\b|\b" + IMG_DO + r"\b.*\b" + IMG_W + r"\b")
IMG_NOT = re.compile(r"(website|web site|webpage|text|pdf|scan|code|\bocr\b|se text|to text)")
UNLOCK_ALL = re.compile(r"\b(saari|sari|saare|sare|sab|sabhi|tamam|all)\b.*\b(apps?|applications?|aps)\b.*"
                        r"\b(unlock|unlok|anlock|anlok|khol do|kholo|hatao|hata do)\b|"
                        r"\b(unlock|unlok|anlock|anlok)\b.*\b(saari|sari|saare|sab|sabhi|all)\b.*\b(apps?|aps)\b|"
                        r"^(apps? )?(unlock all|all apps unlock|sab unlock)\b")


def _img_idea(text):
    t = str(text or "")
    if IMG_NOT.search(t.lower()) or not IMG_RE.search(t.lower()):
        return None
    idea = re.sub(r"(?i)\b(affi|shutup|mujhe|mere liye|ek|ik|ki|ka|ke liye|please|plz|zara|ya|aur|kar do)\b", " ", t)
    idea = re.sub(r"(?i)\b" + IMG_W + r"\b|\b" + IMG_DO + r"\b", " ", idea)
    idea = " ".join(idea.split(" ")).strip(" ,.:;!?")
    idea = " ".join(idea.split()) or t.strip()
    k = re.search(r"\b(logo|poster|wallpaper|painting|drawing)\b", t.lower())
    return (idea + " " + k.group(1)) if k else idea


MAKE_IMAGE = {
    "name": "make_image",
    "description": ("YOU CAN create pictures: this tool draws an AI image and saves it to his gallery (Pictures/AFFI). "
                    "Use whenever he asks for an image, picture, photo, logo, poster or wallpaper to be made. "
                    "idea = what to draw, in English if possible, with style and details."),
    "parameters": {"type": "OBJECT", "properties": {
        "idea": {"type": "STRING", "description": "what the picture should show"}}, "required": ["idea"]},
}
try:
    import affi_part31 as _p31
    _fd = _p31.TOOLS[0]["functionDeclarations"]
    if not any(f.get("name") == "make_image" for f in _fd):
        _fd.append(MAKE_IMAGE)
except Exception:
    pass


def _num(txt, default=None):
    try:
        return float(re.sub(r"[^0-9.]", "", txt or "") or "nan")
    except Exception:
        return default


def _fmt(x):
    try:
        return "{:,.2f}".format(x).rstrip("0").rstrip(".")
    except Exception:
        return str(x)


class AppPart63:

    def on_start(self):
        r = super().on_start()
        from kivy.clock import Clock
        Clock.schedule_once(lambda dt: self._p63_dedupe(), 4)
        return r

    def _p63_dedupe(self):
        """The ring showed LISTENING twice: hide the small status line while it repeats the big one."""
        try:
            lbl = self.status_lbl
            fix = lambda inst, val: setattr(inst, "opacity", 0 if "LISTENING" in (val or "") else 1)
            lbl.bind(text=fix)
            fix(lbl, lbl.text)
        except Exception:
            pass

    def money_calc(self):
        try:
            v = ModalView(size_hint=(0.94, None), height=dp(560), background_color=(0, 0, 0, 0.75),
                          background="")
            box = Card(orientation="vertical", radius=22, fill=SHEET, padding=dp(14), spacing=dp(8))
            box.add_widget(make_label("Money Calc", 20, TEXT, bold=True, halign="center", height=34))
            fields = []
            for hint in ("Amount (jaise 500000)", "Percent / yearly rate (jaise 12)",
                         "Number (months / log / sale price)"):
                t = TextInput(hint_text=hint, multiline=False, input_filter="float", font_size=sp(17),
                              size_hint_y=None, height=dp(48), write_tab=False)
                fields.append(t)
                box.add_widget(t)
            res = make_label("Upar likh kar button dabayein.", 16, CYAN, halign="center")
            res.size_hint_y = 1

            def val(i):
                return _num(fields[i].text)

            def show(txt):
                res.text = txt

            def emi(*a):
                p, r, n = val(0), val(1), val(2)
                if not p or r is None or not n:
                    return show("EMI: Amount, yearly rate % aur months likhein.")
                m = r / 12.0 / 100.0
                e = p / n if m == 0 else p * m * (1 + m) ** n / ((1 + m) ** n - 1)
                show("Mahana kisht: %s\nKul wapsi: %s\nSood: %s" % (_fmt(e), _fmt(e * n), _fmt(e * n - p)))

            def pct(*a):
                p, r = val(0), val(1)
                if p is None or r is None:
                    return show("Percent: Amount aur Percent likhein.")
                show("%s%% of %s = %s\nAmount + %s%% = %s\nAmount - %s%% = %s" % (
                    _fmt(r), _fmt(p), _fmt(p * r / 100), _fmt(r), _fmt(p * (1 + r / 100)),
                    _fmt(r), _fmt(p * (1 - r / 100))))

            def profit(*a):
                c, s = val(0), val(2)
                if not c or s is None:
                    return show("Profit: Amount = kharid, Number = bechne ki qeemat.")
                d = s - c
                show("%s: %s\nPercent: %s%%" % ("Munafa" if d >= 0 else "Nuqsaan", _fmt(abs(d)),
                                                _fmt(abs(d) / c * 100)))

            def split(*a):
                b, n, tip = val(0), val(2), val(1) or 0
                if not b or not n:
                    return show("Split: Amount = bill, Number = kitne log, Percent = tip (optional).")
                tot = b * (1 + tip / 100.0)
                show("Kul bill: %s\nHar ek ka hissa: %s" % (_fmt(tot), _fmt(tot / n)))

            row = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
            for name, fn in (("EMI", emi), ("Percent", pct), ("Profit", profit), ("Split", split)):
                b = PillButton(name)
                b.bind(on_release=fn)
                row.add_widget(b)
            box.add_widget(row)
            box.add_widget(res)
            close = PillButton("Close", size_hint_y=None, height=dp(48))
            close.bind(on_release=lambda *a: v.dismiss())
            box.add_widget(close)
            v.add_widget(box)
            v.open()
        except Exception as e:
            try:
                self.say("Money Calc error: %s" % str(e)[:100])
            except Exception:
                pass

    def _p63_close_name(self, t):
        """'whatsapp band karo', 'youtube ko close kar do', 'close chrome' -> app name (whole words only)."""
        m = re.match(r"^(?:(.+?)\s+(?:ko\s+)?(?:band|close)\s+(?:karo|kar do|kardo|kro|kar de)|"
                     r"(?:close|band)\s+(?:karo\s+)?(.+))$", t)
        if not m:
            return None
        name = (m.group(1) or m.group(2) or "").strip()
        name = " ".join(w for w in name.split() if w not in ("app", "ko", "ki", "ka", "ye", "yeh", "ab", "please"))
        if not name or re.search(r"\b(wifi|wi-fi|bluetooth|torch|flashlight|mic|microphone|background|live|call mode|"
                                 r"noise|lock|screen|data|hotspot|gps|location|sound|gemini|owner|mode|kaan|"
                                 r"termux live|volume|brightness|airplane|flight)\b", name):
            return None
        return name

    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        if c.get("name") == "phone_action" and str((c.get("args") or {}).get("a", "")) == "close_app" \
                and str((c.get("args") or {}).get("name", "")).strip():
            nm = str(c["args"]["name"]).strip()
            Clock.schedule_once(lambda dt: self.close_app(nm))
            try:
                self._live().sendToolResult(str(c.get("id", "")), "phone_action", "%s band kar rahi hoon" % nm)
            except Exception:
                pass
            return None
        if c.get("name") != "make_image":
            return super()._p31_tool(raw)
        idea = str((c.get("args") or {}).get("idea", "")).strip() or "beautiful landscape"
        Clock.schedule_once(lambda dt: self._p63_image(idea))
        try:
            self._live().sendToolResult(str(c.get("id", "")), "make_image",
                                        "tasveer ban rahi hai (20-30 second), gallery mein save hogi")
        except Exception:
            pass
        return None

    def _p31_system(self):
        return super()._p31_system() + (" PICTURES: you CAN make AI pictures. When he asks for an image, photo, logo, "
                                        "poster or wallpaper, call make_image (never say you can't draw).")

    def _p63_image(self, idea):
        try:
            say, self.say = self.say, (lambda *a, **k: None)
            try:
                self.image_create(idea)
            finally:
                self.say = say
        except Exception as e:
            try:
                self.say("Tasveer error: %s" % str(e)[:100])
            except Exception:
                pass

    def ask_ai(self, text, force_kind=None, source="main"):
        idea = _img_idea(text) if source == "main" and force_kind is None else None
        if idea:
            self.image_create(idea)
            return None
        return super().ask_ai(text, force_kind, source)

    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?").split())
        if UNLOCK_ALL.search(t) and hasattr(self, "_p57_off"):
            self._p57_off()
            return None
        if hasattr(self, "_p54_read_screen") and re.search(
                r"\b(screen|isko|ye|yeh|is page|page)\b.*\b(parho|padho|parh|padh|read|sunao|bolo)\b|"
                r"\bread (the |my )?screen\b|screen (par|pe|per) kya (likha|hai)", t) \
                and not re.search(r"\b(band|off|lock|screenshot|record|brightness|timeout)\b", t):
            try:
                self._p54_read_screen()
                return None
            except Exception:
                pass
        nm = self._p63_close_name(t)
        if nm and len(t.split()) <= 6:
            try:
                if self.find_package(nm):
                    self.close_app(nm)
                    return None
            except Exception:
                pass
        idea = _img_idea(t)
        if idea and hasattr(self, "image_create"):
            self.image_create(idea)
            return None
        if t in ("money calc", "money calculator", "emi", "emi nikalo", "emi calculator", "bill split",
                 "bill baanto", "percent nikalo", "profit nikalo", "paisa calculator"):
            self.money_calc()
            return None
        return super().run_command(text, original)
