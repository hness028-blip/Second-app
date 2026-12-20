# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: 5 DAILY-LIFE TOOLS (pure Python, no permissions, everything guarded)
#   1) KHARCHA (expenses):  "kharcha 500 khana", "kharcha dikhao", "aaj ka kharcha", "kharcha saaf karo"
#   2) UDHAAR (ledger):     "Ali ko 2000 udhaar diya", "Ahmed se 500 udhaar liya", "Ali ne 1000 wapas kiye",
#                           "udhaar dikhao", "Ali ka udhaar saaf karo"
#   3) LIST (shopping):     "list mein doodh daalo", "list dikhao", "list se doodh hatao", "list saaf karo",
#                           "list share karo" (WhatsApp etc.)
#   4) COUNTDOWN:           "countdown eid 10 april", "countdown dikhao"
#   5) DAILY REPORT:        "subah ki report" / "daily report" / "aaj ka plan" - date, today's kharcha,
#                           udhaar, list, next countdowns.
import datetime
import re

from kivy.clock import Clock

from affi_base import *  # noqa
from affi_widgets import *  # noqa

try:
    import affi_part12 as _p12
    for _t in (("Kharcha", "kharcha dikhao"), ("Udhaar", "udhaar dikhao"), ("Shopping list", "list dikhao"),
               ("Countdown", "countdown dikhao"), ("Daily report", "subah ki report")):
        if _t not in _p12.TOOL_LIST:
            _p12.TOOL_LIST.append(_t)
except Exception:
    pass

MONTHS = {"jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9,
          "oct": 10, "nov": 11, "dec": 12}
F_EXP, F_DEBT, F_LIST, F_CD = "shutup_kharcha.json", "shutup_udhaar.json", "shutup_list.json", "shutup_countdown.json"


def _n(x):
    try:
        return "{:,.0f}".format(float(x))
    except Exception:
        return str(x)


def _parse_date(txt):
    """'10 april', '25-12', '25/12/2027', 'dec 25' -> datetime.date (next time it happens) or None."""
    t = txt.lower().strip()
    today = datetime.date.today()
    m = re.search(r"(\d{1,2})[\s/\-.]+([a-z]{3,})(?:[\s/\-.,]+(\d{4}))?", t)
    d = mo = y = None
    if m:
        d, mo, y = int(m.group(1)), MONTHS.get(m.group(2)[:3]), m.group(3)
    else:
        m = re.search(r"([a-z]{3,})\s+(\d{1,2})(?:[\s,]+(\d{4}))?", t)
        if m:
            mo, d, y = MONTHS.get(m.group(1)[:3]), int(m.group(2)), m.group(3)
        else:
            m = re.search(r"(\d{1,2})[/\-.](\d{1,2})(?:[/\-.](\d{2,4}))?", t)
            if m:
                d, mo, y = int(m.group(1)), int(m.group(2)), m.group(3)
    if not (d and mo):
        return None
    try:
        if y:
            y = int(y)
            y = y + 2000 if y < 100 else y
            return datetime.date(y, mo, d)
        dt = datetime.date(today.year, mo, d)
        return dt if dt >= today else datetime.date(today.year + 1, mo, d)
    except Exception:
        return None


CHIP_SETS = [
    [("Hello", "hello"), ("Open YouTube", "youtube kholo"), ("Time?", "time"), ("Weather", "weather")],
    [("Say hello", "hello"), ("Open WhatsApp", "whatsapp kholo"), ("Kharcha", "kharcha dikhao"), ("Joke", "joke")],
    [("Hello", "hello"), ("Open Chrome", "chrome kholo"), ("List", "list dikhao"), ("Daily report", "subah ki report")],
]


class AppPart64:

    # ---------------- suggestion chips under the answer text (read one aloud or tap it) ----------------
    def on_start(self):
        r = super().on_start()
        Clock.schedule_once(lambda dt: self._p64_chips(), 4)
        Clock.schedule_interval(lambda dt: self._p64_rotate(), 12)
        Clock.schedule_once(lambda dt: self._p64_top(), 5)
        Clock.schedule_interval(lambda dt: self._p64_hint(), 6)
        return r

    # ---------------- rotating "say: ..." hint while idle ----------------
    def _p64_hint(self):
        try:
            if str(self.heard_lbl.text).startswith("> say"):
                hints = ["AFFI", "hello", "open youtube", "kharcha dikhao", "logo banao", "subah ki report"]
                self._p64_h = (getattr(self, "_p64_h", -1) + 1) % len(hints)
                self.heard_lbl.text = "> say: " + hints[self._p64_h]
        except Exception:
            pass

    # ---------------- top-right "Daily" hub (where the Assistant button used to be) ----------------
    def _p64_top(self):
        try:
            if getattr(self, "_p64_daily", None) is not None and self._p64_daily.parent is not None:
                return
            top = self.set_btn.parent
            b = PillButton("Daily", size_hint_x=None, width=dp(104))
            b.bind(on_release=lambda *a: self._p64_hub())
            self._p64_daily = b
            top.add_widget(b)
        except Exception:
            self._p64_daily = None

    def _p64_hub(self):
        try:
            from kivy.uix.modalview import ModalView
            from kivy.uix.gridlayout import GridLayout
            v = ModalView(size_hint=(0.94, None), height=dp(470), background_color=(0, 0, 0, 0.75), background="")
            box = Card(orientation="vertical", radius=22, fill=SHEET, padding=dp(14), spacing=dp(8))
            box.add_widget(make_label("Daily tools", 20, TEXT, bold=True, halign="center", height=34))
            grid = GridLayout(cols=2, spacing=dp(8))
            for label, cmd in (("Kharcha", "kharcha dikhao"), ("Udhaar", "udhaar dikhao"),
                               ("Shopping list", "list dikhao"), ("Countdown", "countdown dikhao"),
                               ("Money Calc", "money calc"), ("Daily report", "subah ki report"),
                               ("Notes", "notes dikhao"), ("All tools", "tools")):
                b = PillButton(label)
                b.bind(on_release=lambda w, c=cmd: (v.dismiss(), Clock.schedule_once(
                    lambda dt: self.run_command(c), 0.2)))
                grid.add_widget(b)
            box.add_widget(grid)
            hint = make_label("Bolo: 'kharcha 500 khana' / 'Ali ko 2000 udhaar diya' / 'list mein doodh daalo'",
                              12, MUTED, halign="center", height=40)
            box.add_widget(hint)
            c = PillButton("Close", size_hint_y=None, height=dp(46))
            c.bind(on_release=lambda *a: v.dismiss())
            box.add_widget(c)
            v.add_widget(box)
            v.open()
        except Exception as e:
            try:
                self.say("Daily error: %s" % str(e)[:80])
            except Exception:
                pass

    # ---------------- mic on -> she speaks first ("Haan bolo") ----------------
    def toggle_mic(self, *args):
        was_on = bool(getattr(self, "listening_on", False))
        r = super().toggle_mic(*args)
        try:
            if not was_on and getattr(self, "listening_on", False):
                Clock.schedule_once(lambda dt: self._p64_greet(), 3)
        except Exception:
            pass
        return r

    def _p64_greet(self):
        try:
            if getattr(self, "listening_on", False):
                self._live().sendText("(System: the mic was just switched on. Say ONE very short friendly line in "
                                      "Roman Urdu, like 'Haan bolo, main sun rahi hoon.' Then wait for him.)")
        except Exception:
            pass

    def _p64_chips(self):
        try:
            if getattr(self, "_p64_row", None) is not None and self._p64_row.parent is not None:
                return
            box = self.heard_lbl.parent.parent.parent          # label -> scroll -> answer card
            holder = box.parent
            row = BoxLayout(size_hint_y=None, height=dp(42), spacing=dp(6))
            self._p64_row = row
            self._p64_i = 0
            self._p64_fill()
            holder.add_widget(row, index=holder.children.index(box))
        except Exception:
            self._p64_row = None

    def _p64_fill(self):
        row = self._p64_row
        row.clear_widgets()
        for label, cmd in CHIP_SETS[self._p64_i % len(CHIP_SETS)]:
            b = PillButton(label, size_hint_y=None, height=dp(40))
            try:
                b.children[0].font_size = sp(13)
            except Exception:
                pass
            b.bind(on_release=lambda w, c=cmd, l=label: self._p64_chip(c, l))
            row.add_widget(b)

    def _p64_rotate(self):
        try:
            if getattr(self, "_p64_row", None) is not None and self._p64_row.parent is not None:
                self._p64_i += 1
                self._p64_fill()
        except Exception:
            pass

    def _p64_chip(self, cmd, label):
        try:
            if cmd == "hello":
                return self.say("Hello! Boliye, main sun rahi hoon.")
            if cmd == "time":
                return self.say("Abhi %s baje hain." % datetime.datetime.now().strftime("%I:%M %p"))
            if cmd == "joke":
                return self.run_command("ek joke sunao")
            self.run_command(cmd)
        except Exception as e:
            try:
                self.say("Error: %s" % str(e)[:60])
            except Exception:
                pass

    # chips also work as spoken/typed words: "hello"
    def _p64_hello(self, t):
        if t in ("hello", "hi", "say hello", "hello bolo", "salam", "assalam o alaikum", "assalamualaikum"):
            self.say("Hello! Boliye, main sun rahi hoon.")
            return True
        return False

    # ------------------------------------------------------------ helpers
    def _p64_out(self, title, text, spoken=None):
        try:
            self.show_text(title, text)
        except Exception:
            pass
        try:
            self.say(spoken or text.split("\n")[0])
        except Exception:
            pass

    def _p64_load(self, f, default):
        try:
            return self.load_json(f, default)
        except Exception:
            return default

    def _p64_save(self, f, data):
        try:
            self.save_json(f, data)
        except Exception:
            pass

    # ------------------------------------------------------------ 1) kharcha
    def _p64_kharcha(self, t):
        m = re.match(r"^(?:kharcha|kharch|expense)\s+(\d+(?:\.\d+)?)\s*(?:rs|rupay|rupees|rupaye)?\s*(.*)$", t) or \
            re.match(r"^(\d+(?:\.\d+)?)\s*(?:rs|rupay|rupees|rupaye)?\s*(?:ka\s+)?(?:kharcha|kharch)\s*(.*)$", t)
        if m:
            amt, note = float(m.group(1)), re.sub(r"\b(par|pe|ka|ki|ke liye|hua|howa)\b", " ", m.group(2)).strip() or "other"
            data = self._p64_load(F_EXP, [])
            data.append({"d": datetime.date.today().isoformat(), "a": amt, "n": " ".join(note.split())})
            self._p64_save(F_EXP, data)
            today = sum(x["a"] for x in data if x["d"] == datetime.date.today().isoformat())
            self.say("%s rupay %s save. Aaj ka kul kharcha %s." % (_n(amt), note, _n(today)))
            return True
        if t in ("kharcha saaf karo", "kharcha clear", "kharcha delete", "saara kharcha saaf karo"):
            self._p64_save(F_EXP, [])
            self.say("Kharcha ka hisaab saaf kar diya.")
            return True
        if re.match(r"^(kharcha|kharch|expense|aaj ka kharcha|mahine ka kharcha|kharcha report|kharcha dikhao)", t) \
                or t in ("mera kharcha", "kitna kharcha hua"):
            data = self._p64_load(F_EXP, [])
            if not data:
                self.say("Abhi koi kharcha save nahi. Bolein: kharcha 500 khana.")
                return True
            td = datetime.date.today()
            day = [x for x in data if x["d"] == td.isoformat()]
            mon = [x for x in data if x["d"][:7] == td.isoformat()[:7]]
            cats = {}
            for x in mon:
                cats[x["n"]] = cats.get(x["n"], 0) + x["a"]
            lines = ["AAJ: %s" % _n(sum(x["a"] for x in day))]
            lines += ["  %s - %s" % (x["n"], _n(x["a"])) for x in day[-10:]]
            lines += ["", "IS MAHINE: %s" % _n(sum(x["a"] for x in mon)), ""]
            lines += ["  %s: %s" % (k, _n(v)) for k, v in sorted(cats.items(), key=lambda kv: -kv[1])[:12]]
            lines += ["", "Naya kharcha: 'kharcha 500 khana'"]
            self._p64_out("Kharcha", "\n".join(lines), "Aaj %s rupay, is mahine %s rupay kharcha hua." % (
                _n(sum(x["a"] for x in day)), _n(sum(x["a"] for x in mon))))
            return True
        return False

    # ------------------------------------------------------------ 2) udhaar
    def _p64_udhaar(self, t):
        data = self._p64_load(F_DEBT, {})          # name -> balance (+ they owe me, - I owe)

        def add(name, amt, sign, msg):
            name = name.strip().title()
            data[name] = data.get(name, 0) + sign * amt
            self._p64_save(F_DEBT, data)
            b = data[name]
            self.say("%s. %s ka hisaab: %s." % (msg, name, ("wo aap ko %s dene hain" % _n(b)) if b > 0 else
                                               ("aap ko %s dene hain" % _n(-b)) if b < 0 else "barabar"))
            return True
        m = re.match(r"^(.+?) ko (\d+) (?:rupay |rs )?udhaar (?:diya|dia|de diya|dediya)$", t)
        if m:
            return add(m.group(1), float(m.group(2)), 1, "Udhaar likh liya")
        m = re.match(r"^(.+?) se (\d+) (?:rupay |rs )?udhaar (?:liya|lia|le liya|leliya)$", t)
        if m:
            return add(m.group(1), float(m.group(2)), -1, "Udhaar likh liya")
        m = re.match(r"^(.+?) ne (\d+) (?:rupay |rs )?(?:wapas|wapis|return) (?:kiye|kiya|kar diye|kar diya|diye|diya)$", t)
        if m:
            return add(m.group(1), float(m.group(2)), -1, "Wapsi likh li")
        m = re.match(r"^(.+?) ko (\d+) (?:rupay |rs )?(?:wapas|wapis) (?:kiye|kiya|kar diye|kar diya|diye|diya)$", t)
        if m:
            return add(m.group(1), float(m.group(2)), 1, "Wapsi likh li")
        m = re.match(r"^(.+?) ka udhaar (?:saaf|clear|khatam|delete)(?: karo| kar do)?$", t)
        if m:
            name = m.group(1).strip().title()
            data.pop(name, None)
            self._p64_save(F_DEBT, data)
            self.say("%s ka hisaab saaf kar diya." % name)
            return True
        if t in ("udhaar dikhao", "udhaar", "udhaar list", "kis ka udhaar hai", "mera udhaar", "udhaar ka hisaab"):
            rows = [(k, v) for k, v in data.items() if v]
            if not rows:
                self.say("Koi udhaar baqi nahi. Likhne ke liye bolein: Ali ko 2000 udhaar diya.")
                return True
            lines = []
            for k, v in sorted(rows, key=lambda kv: -abs(kv[1])):
                lines.append("%s: %s %s" % (k, _n(abs(v)), "wo aap ko dega" if v > 0 else "aap ne dena hai"))
            get = sum(v for _, v in rows if v > 0)
            give = -sum(v for _, v in rows if v < 0)
            lines += ["", "Kul lena: %s" % _n(get), "Kul dena: %s" % _n(give)]
            self._p64_out("Udhaar", "\n".join(lines), "Aap ne lena hai %s aur dena hai %s." % (_n(get), _n(give)))
            return True
        return False

    # ------------------------------------------------------------ 3) shopping list
    def _p64_list(self, t):
        items = self._p64_load(F_LIST, [])
        m = re.match(r"^(?:list|shopping list|saman ki list|saman list)\s*(?:mein|me|main)\s+(.+?)\s*(?:daalo|dalo|daal do|dal do|add karo|add kar do|likho|likh do)$", t)
        if m:
            new = [x.strip() for x in re.split(r"\s*(?:,| aur | and )\s*", m.group(1)) if x.strip()]
            items += [x for x in new if x not in items]
            self._p64_save(F_LIST, items)
            self.say("%s list mein daal diya. Ab list mein %d cheezein hain." % (", ".join(new), len(items)))
            return True
        m = re.match(r"^(?:list|shopping list|saman ki list)\s*se\s+(.+?)\s*(?:hatao|hata do|nikalo|nikal do|delete karo)$", t)
        if m:
            x = m.group(1).strip()
            items = [i for i in items if i != x]
            self._p64_save(F_LIST, items)
            self.say("%s list se hata diya." % x)
            return True
        if t in ("list saaf karo", "list clear", "list khali karo", "shopping list saaf karo"):
            self._p64_save(F_LIST, [])
            self.say("List khali kar di.")
            return True
        if t in ("list share karo", "list bhejo", "list send karo", "list whatsapp karo"):
            if not items:
                self.say("List khali hai.")
                return True
            try:
                Intent = autoclass("android.content.Intent")
                it = Intent(Intent.ACTION_SEND)
                it.setType("text/plain")
                it.putExtra(Intent.EXTRA_TEXT, "Saman ki list:\n" + "\n".join("- " + i for i in items))
                ch = Intent.createChooser(it, "List bhejein")
                ch.addFlags(0x10000000)
                autoclass("org.kivy.android.PythonActivity").mActivity.startActivity(ch)
                self.say("List bhejne ke liye app chunein.")
            except Exception as e:
                self.say("List share nahi hui: %s" % str(e)[:60])
            return True
        if t in ("list dikhao", "list", "shopping list", "saman ki list", "meri list", "list batao"):
            if not items:
                self.say("List khali hai. Bolein: list mein doodh daalo.")
                return True
            self._p64_out("Shopping list", "\n".join("%d. %s" % (i + 1, x) for i, x in enumerate(items)) +
                          "\n\nShare: 'list share karo'", "List mein %d cheezein hain: %s." % (len(items), ", ".join(items[:8])))
            return True
        return False

    # ------------------------------------------------------------ 4) countdown
    def _p64_countdown(self, t):
        data = self._p64_load(F_CD, [])
        m = re.match(r"^countdown\s+(?!dikhao)(.+)$", t)
        if m:
            rest = m.group(1)
            dt = _parse_date(rest)
            if not dt:
                self.say("Date samajh nahi aayi. Aise bolein: countdown eid 10 april.")
                return True
            words, nm = rest.split(), []
            for w_ in words:
                if re.match(r"^\d", w_) or w_[:3] in MONTHS:
                    break
                nm.append(w_)
            name = " ".join(nm) or "event"
            data = [x for x in data if x["n"] != name] + [{"n": name, "d": dt.isoformat()}]
            self._p64_save(F_CD, data)
            self.say("%s mein %d din hain." % (name, (dt - datetime.date.today()).days))
            return True
        if t in ("countdown dikhao", "countdown", "kitne din reh gaye", "events dikhao"):
            td = datetime.date.today()
            rows = sorted(((datetime.date.fromisoformat(x["d"]) - td).days, x["n"]) for x in data)
            rows = [r for r in rows if r[0] >= 0]
            if not rows:
                self.say("Koi countdown nahi. Bolein: countdown eid 10 april.")
                return True
            self._p64_out("Countdown", "\n".join("%s: %d din" % (n, d) for d, n in rows),
                          "%s mein %d din hain." % (rows[0][1], rows[0][0]))
            return True
        m = re.match(r"^(.+?) mein kitne din(?: hain| reh gaye)?$", t)
        if m:
            for x in data:
                if x["n"] == m.group(1).strip():
                    d = (datetime.date.fromisoformat(x["d"]) - datetime.date.today()).days
                    self.say("%s mein %d din hain." % (x["n"], d))
                    return True
        return False

    # ------------------------------------------------------------ 5) daily report
    def _p64_report(self, t):
        if t not in ("subah ki report", "daily report", "aaj ka plan", "meri report", "aaj ki report", "daily briefing"):
            return False
        td = datetime.date.today()
        lines = [td.strftime("%A, %d %B %Y"), ""]
        exp = [x for x in self._p64_load(F_EXP, []) if x["d"] == td.isoformat()]
        lines.append("Aaj ka kharcha: %s" % _n(sum(x["a"] for x in exp)))
        debt = self._p64_load(F_DEBT, {})
        get = sum(v for v in debt.values() if v > 0)
        give = -sum(v for v in debt.values() if v < 0)
        if get or give:
            lines.append("Udhaar: lena %s, dena %s" % (_n(get), _n(give)))
        items = self._p64_load(F_LIST, [])
        if items:
            lines.append("Saman list: %s" % ", ".join(items[:8]))
        cds = sorted(((datetime.date.fromisoformat(x["d"]) - td).days, x["n"]) for x in self._p64_load(F_CD, []))
        cds = [c for c in cds if c[0] >= 0][:3]
        for d, n in cds:
            lines.append("%s: %d din" % (n, d))
        try:
            tasks = self._p64_load("affi_todo.json", [])
            if tasks:
                lines.append("To-do: %d kaam baqi" % len(tasks))
        except Exception:
            pass
        self._p64_out("Daily report", "\n".join(lines), "Aaj ki report screen par hai.")
        return True

    # ------------------------------------------------------------ routing
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            if t and (self._p64_hello(t) or self._p64_report(t) or self._p64_kharcha(t) or self._p64_udhaar(t)
                      or self._p64_list(t) or self._p64_countdown(t)):
                return None
        except Exception as e:
            try:
                self.say("Tool error: %s" % str(e)[:80])
            except Exception:
                pass
            return None
        return super().run_command(text, original)
