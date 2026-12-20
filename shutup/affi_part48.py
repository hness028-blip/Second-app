# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: TEXT REPEATER
#   Say / type:  "salam 1000 dafa likh do",  "1000 baar I love you likho",
#                "repeat hello 500 times",  "text repeater"
#   -> the text is written that many times, copied, and shown with
#      Copy / Share buttons (new line, space or comma between them).
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import re

from kivy.core.clipboard import Clipboard
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.textinput import TextInput

MAX_TIMES = 20000
MAX_CHARS = 1500000
DROP = {"likh", "likho", "likhdo", "likhen", "likhein", "do", "dein", "de", "write", "repeat", "kar", "karo",
        "ye", "yeh", "yah", "is", "isko", "word", "lafz", "text", "please", "plz", "mujhe", "mere", "liye",
        "लिख", "दो", "लिखो", "ये", "यह", "वर्ड", "शब्द", "कर", "दें", "لکھ", "دو", "لکھو", "یہ", "لفظ"}

# Urdu/Hindi digits -> 0-9
_DIG = str.maketrans("۰۱۲۳۴۵۶۷۸۹٠١٢٣٤٥٦٧٨٩०१२३४५६७८९", "0123456789" * 3)


TIMES = {"dafa", "dafah", "dafaa", "daffa", "dafe", "baar", "bar", "times", "time", "martaba", "marataba",
         "दफा", "दफ़ा", "दफ़े", "दफे", "बार", "मर्तबा", "دفعہ", "دفعه", "بار", "مرتبہ"}


def parse_repeat(text):
    """('salam', 1000) from 'salam 1000 dafa likh do' / 'repeat hi 50 times', else None.
    Only a number right before a 'times' word counts, so normal sentences are left alone."""
    t = (text or "").translate(_DIG).strip()
    toks = t.split()
    low = [w.lower().strip(".,!?،") for w in toks]
    for i in range(len(toks)):
        num = low[i].replace(",", "")
        nxt = low[i + 1] if i + 1 < len(toks) else ""
        if num.endswith("x") and num[:-1].isdigit():
            num = num[:-1]
            nxt_ok = True
        else:
            nxt_ok = nxt in TIMES
        if num.isdigit() and nxt_ok:
            n = int(num)
            if n <= 0:
                return None
            skip = {i, i + 1} if nxt in TIMES else {i}
            words = [toks[j] for j in range(len(toks)) if j not in skip and low[j] not in DROP]
            phrase = " ".join(words).strip(" .,!?،\"'")
            return phrase, min(n, MAX_TIMES)
    return None


def build(phrase, n, sep="\n"):
    if not phrase:
        return ""
    n = max(1, min(n, MAX_TIMES, MAX_CHARS // max(1, len(phrase) + len(sep))))
    return sep.join([phrase] * n)


class AppPart48:

    def text_repeater(self, phrase="", times=100):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="", auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("Text Repeater", 20, TEXT, bold=True, halign="center"))
        box.add_widget(head)
        ti = TextInput(text=phrase, hint_text="Kya likhna hai (word / line)", multiline=False,
                       font_size=sp(17), size_hint_y=None, height=dp(50))
        box.add_widget(ti)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(6))
        cnt = TextInput(text=str(times), hint_text="Kitni dafa", input_filter="int", multiline=False,
                        font_size=sp(17), size_hint_x=0.35)
        row.add_widget(cnt)
        state = {"sep": "\n"}
        seps = []
        for lbl, sp_ in (("New line", "\n"), ("Space", " "), ("Comma", ", ")):
            b = PillButton(lbl + (" *" if sp_ == "\n" else ""))

            def pick(w, sp_=sp_, lbl=lbl):
                state["sep"] = sp_
                for bb, l2 in seps:
                    bb.text = l2 + (" *" if bb is w else "")
            b.bind(on_release=pick)
            seps.append((b, lbl))
            row.add_widget(b)
        box.add_widget(row)
        info = make_label("", 13, MUTED, height=22)
        box.add_widget(info)
        out = TextInput(readonly=True, font_size=sp(14))
        sv = ScrollView()
        out.size_hint_y = None
        out.bind(minimum_height=out.setter("height"))
        sv.add_widget(out)
        box.add_widget(sv)
        btns = BoxLayout(size_hint_y=None, height=dp(52), spacing=dp(8))
        go = PillButton("Likho")
        cp = PillButton("Copy")
        sh = PillButton("Share")
        btns.add_widget(go)
        btns.add_widget(cp)
        btns.add_widget(sh)
        box.add_widget(btns)
        sheet.add_widget(box)

        def make(*a):
            try:
                n = int(cnt.text or "1")
            except Exception:
                n = 1
            res = build(ti.text.strip(), n, state["sep"])
            # very long text: show the start only, copy/share gets all of it
            state["res"] = res
            out.text = res if len(res) < 60000 else res[:60000] + "\n..."
            done = res.count(state["sep"]) + 1 if res else 0
            info.text = "%d dafa likha gaya  (%d harf)" % (done, len(res)) if res else "Pehle kuch likhein"
            if res:
                Clipboard.copy(res)

        def share(*a):
            txt = state.get("res") or ""
            if not txt:
                return
            try:
                Intent = autoclass("android.content.Intent")
                String = autoclass("java.lang.String")
                PythonActivity = autoclass("org.kivy.android.PythonActivity")
                i = Intent(Intent.ACTION_SEND)
                i.setType("text/plain")
                i.putExtra(Intent.EXTRA_TEXT, String(txt))
                PythonActivity.mActivity.startActivity(Intent.createChooser(i, String("Share")))
            except Exception:
                Clipboard.copy(txt)

        go.bind(on_release=make)
        ti.bind(on_text_validate=make)
        cp.bind(on_release=lambda *a: state.get("res") and Clipboard.copy(state["res"]))
        sh.bind(on_release=share)
        sheet.open()
        if phrase:
            Clock.schedule_once(make, 0.2)

    def run_command(self, text, original=None):
        raw = original or text or ""
        low = raw.lower().strip(" .!?،")
        if low in ("text repeater", "repeater", "text repeat", "repeat text", "ٹیکسٹ ریپیٹر"):
            return self.text_repeater()
        r = parse_repeat(raw)
        if r:
            phrase, n = r
            if phrase:
                res = build(phrase, n)
                Clipboard.copy(res)
                try:
                    self.say("%d dafa likh diya, copy bhi ho gaya." % n)
                except Exception:
                    pass
            self.text_repeater(phrase, n)
            return None
        return super().run_command(text, original)


try:   # show it in the Tools screen too
    import affi_part12 as _p12
    if ("Text Repeater", "text repeater") not in _p12.TOOL_LIST:
        _p12.TOOL_LIST.insert(0, ("Text Repeater", "text repeater"))
except Exception:
    pass
