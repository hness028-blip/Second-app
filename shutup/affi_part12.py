# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: everyday tools
#   "tools dikhao"            -> list of every tool (tap to use)
#   "photo se text"           -> pick a photo, AFFI writes out its text
#   "tasveer banao <idea>"    -> AI picture, saved in Pictures/AFFI
#   "note <text>", "notes dikhao", "notes clear"
#   (card, speed test, phone info, convert, age are in affi_part14.py)
#   "toss", "dice", "random 1 100"
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import random
import threading
import time

IMG_REQ = 5202

TOOL_LIST = [
    ("PDF Tools", "pdf tools"), ("Photo se text", "photo se text"),
    ("Tasveer banao", "tasveer banao"), ("Text card", "card banao"),
    ("To-do list", "todo list"), ("Notes", "notes dikhao"),
    ("Speed test", "speed test"), ("Phone info", "phone info"),
    ("SIM info", "sim info"), ("Secret codes", "secret codes"),
    ("Packages", "packages"), ("QR scan", "qr scan"),
    ("WiFi check", "wifi check"), ("Security scan", "security check"),
    ("Password banao", "password banao"), ("Toss / Dice", "toss"),
    ("Meri SIMs (CNIC)", "meri sims"),
]


# Urdu-script words the mic may give -> Roman words the tools know
URDU_TOOL_WORDS = [
    ("پی ڈی ایف", "pdf"), ("ٹولز", "tools"), ("ٹول", "tools"), ("اوزار", "tools"),
    ("سم", "sim"), ("سِم", "sim"), ("نوٹس", "notes"), ("نوٹ", "notes"),
    ("اسپیڈ ٹیسٹ", "speed test"), ("سپیڈ ٹیسٹ", "speed test"), ("انٹرنیٹ اسپیڈ", "speed test"),
    ("پاس ورڈ", "password"), ("پاسورڈ", "password"), ("کیو آر", "qr"),
    ("سیکرٹ کوڈ", "secret codes"), ("خفیہ کوڈ", "secret codes"), ("پیکجز", "packages"),
    ("پیکج", "packages"), ("فون انفو", "phone info"), ("ٹاس", "toss"), ("ڈائس", "dice"),
    ("میری سمز", "meri sims"), ("میری سم", "meri sims"), ("تصویر بناؤ", "tasveer banao"),
    ("ویب سائٹ چیک", "website check"), ("وائی فائی", "wifi"),
]
FILLER = ("kholo", "khol do", "khol", "open", "dikhao", "dikha do", "dikha", "karo",
          "kar do", "chalao", "chala do", "please", "plz", "zara", "mujhe", "meri app",
          "ko", "wala", "wali", "check karo", "batao", "show", "start")
# what is left after the filler -> the tool's command
TOOL_ALIASES = {
    "pdf": "pdf tools", "pdf tools": "pdf tools", "pdf tool": "pdf tools",
    "tools": "tools dikhao", "tool": "tools dikhao", "saare tools": "tools dikhao",
    "sim": "sim info", "sim info": "sim info", "sim details": "sim info",
    "meri sims": "meri sims", "sims": "meri sims", "meri sim": "sim info",
    "notes": "notes dikhao", "speed test": "speed test", "speed": "speed test",
    "password": "password banao", "qr": "qr scan", "qr scan": "qr scan",
    "secret codes": "secret codes", "codes": "secret codes", "packages": "packages",
    "phone info": "phone info", "toss": "toss", "dice": "dice",
    "wifi": "wifi check", "security": "security check", "todo": "todo list",
}


def tool_alias(t):
    s = " " + t + " "
    for ur, ro in URDU_TOOL_WORDS:
        if ur in s:
            s = s.replace(ur, " " + ro + " ")
    s = " ".join(s.split())
    if any("\u0600" <= ch <= "\u06ff" for ch in s):
        # leftover Urdu words (verbs like کھولو / دکھاؤ) are dropped only
        # when a tool word was found
        rest = " ".join(w for w in s.split() if not any("\u0600" <= c <= "\u06ff" for c in w))
        if rest in TOOL_ALIASES:
            return TOOL_ALIASES[rest]
        return None
    core = " " + s + " "
    for f in sorted(FILLER, key=len, reverse=True):
        core = core.replace(" " + f + " ", " ")
    core = " ".join(core.split())
    if core in TOOL_ALIASES and core != s:
        return TOOL_ALIASES[core]
    if s in TOOL_ALIASES and TOOL_ALIASES[s] != s:
        return TOOL_ALIASES[s]
    return None


# ---- language fix: the mic hears Urdu, but AFFI answers in ROMAN Urdu,
# because most phones have no Urdu voice and the Hindi voice can't read Urdu script
try:
    import affi_part2 as _p2
    _p2.LANG_REPLY["ur-PK"] = ("IMPORTANT: The user speaks Urdu. Always reply in Urdu "
                               "written in ROMAN (English letters), like 'Ji, main "
                               "aap ki madad karti hoon'. Never use Urdu script.")
except Exception:
    pass


class AppPart12:

    # ---------------- voice for Urdu = Hindi/Indian voice (reads Roman Urdu well) ----
    def tts_setup_lang(self):
        if self.tts is not None and self.settings.get("lang") == "ur-PK":
            for lang, country in (("hi", "IN"), ("en", "IN"), ("ur", "PK")):
                try:
                    if self.tts.setLanguage(Locale(lang, country)) >= 0:
                        self.tts_lang = "%s-%s" % (lang, country)
                        return
                except Exception:
                    pass
        return super().tts_setup_lang()

    # ---------------- "Tools" button on the main screen ----------------
    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._add_tools_button(), 1.0)

    def _add_tools_button(self):
        if getattr(self, "_tools_btn_added", False):
            return
        try:
            for w in self.root.walk():
                if isinstance(w, PillButton) and w.children and \
                        getattr(w.children[0], "text", "") == "Calculator":
                    row = w.parent
                    b = PillButton("Tools")
                    b.bind(on_release=lambda *a: self.tools_menu())
                    row.add_widget(b, index=0)
                    self._tools_btn_added = True
                    return
        except Exception as e:
            write_crash("tools button: " + str(e))

    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = (text or "").lower().strip()
        canon = tool_alias(t)
        if canon and canon != t:
            # "pdf tools kholo", "ٹولز دکھاؤ" ... -> the tool's own command
            return self.run_command(canon, canon)
        try:
            if self._p12_handle(t, raw):
                return
        except Exception as e:
            self._t12("Tool error: " + str(e)[:70], "Tool mein masla aaya.")
            return
        return super().run_command(text, original)

    def _t12(self, text, speak=None):
        def ui(dt):
            try:
                self.heard_lbl.text = "> " + text
            except Exception:
                pass
            try:
                self.say(speak or text)
            except Exception:
                pass
        Clock.schedule_once(ui)

    def _p12_handle(self, t, raw):
        if t in ("tools", "tools dikhao", "all tools", "saare tools", "tool list", "menu"):
            self.tools_menu()
            return True
        if t in ("photo se text", "text nikalo", "snap text", "photo text", "image to text",
                 "tasveer se text", "scan text"):
            self._img_pick("ocr")
            return True
        for w in ("tasveer banao", "tasveer bana do", "image banao", "picture banao",
                  "photo banao", "image create", "draw "):
            if t.startswith(w):
                idea = raw[len(w):].strip(" :")
                if not idea:
                    self._ask_text("Kis cheez ki tasveer?", "jaise: pahaar par chand raat",
                                   lambda s: self.image_create(s))
                else:
                    self.image_create(idea)
                return True
        if t.startswith("note "):
            note = raw[5:].strip()
            notes = self.load_json("affi_notes.json", [])
            notes.append({"t": time.strftime("%d %b %H:%M"), "n": note})
            self.save_json("affi_notes.json", notes)
            self._t12("Note save: " + note, "Note save ho gaya.")
            return True
        if t in ("notes", "notes dikhao", "meri notes", "my notes"):
            notes = self.load_json("affi_notes.json", [])
            if not notes:
                self._t12("Koi note nahi. Likhein: note doodh lana hai")
            else:
                self.show_text("Notes", "\n\n".join("%d) [%s] %s" % (i + 1, x["t"], x["n"])
                                                     for i, x in enumerate(notes)), copy=True)
            return True
        if t in ("notes clear", "notes saaf karo", "notes delete"):
            self.save_json("affi_notes.json", [])
            self._t12("Saari notes mita di.")
            return True
        if t in ("toss", "coin", "sikka", "coin toss", "toss karo"):
            r = random.choice(["Head", "Tail"])
            self._t12("Toss: " + r, r + " aaya!")
            return True
        if t in ("dice", "dice roll", "paasa", "ludo dice"):
            r = random.randint(1, 6)
            self._t12("Dice: %d" % r, "%d aaya!" % r)
            return True
        if t.startswith("random"):
            nums = [int(x) for x in re.findall(r"\d+", t)]
            a, b = (nums[0], nums[1]) if len(nums) >= 2 else (1, nums[0] if nums else 100)
            r = random.randint(min(a, b), max(a, b))
            self._t12("Random (%d-%d): %d" % (min(a, b), max(a, b), r), str(r))
            return True
        return False

    # ---------------- tools menu ----------------
    def tools_menu(self):
        sheet = ModalView(size_hint=(0.95, 0.88), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label("AFFI Tools", 22, TEXT, bold=True, height=34))
        box.add_widget(make_label("Built by SHUTUP", 13, MUTED, height=22))
        sv = ScrollView()
        grid = GridLayout(cols=2, spacing=dp(8), size_hint_y=None)
        grid.bind(minimum_height=grid.setter("height"))
        for label, cmd in TOOL_LIST:
            b = PillButton(label, size_hint_y=None, height=dp(54))

            def go(_b, cmd=cmd):
                sheet.dismiss()
                Clock.schedule_once(lambda dt: self.run_command(cmd), 0.2)
            b.bind(on_release=go)
            grid.add_widget(b)
        sv.add_widget(grid)
        box.add_widget(sv)
        close = PillButton("Close", size_hint_y=None, height=dp(50))
        close.bind(on_release=lambda *a: sheet.dismiss())
        box.add_widget(close)
        sheet.add_widget(box)
        sheet.open()

    def _ask_text(self, title, hint, on_ok):
        sheet = ModalView(size_hint=(0.92, 0.4), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label(title, 19, TEXT, bold=True, height=30))
        ti = TextInput(hint_text=hint, font_size=sp(16),
                       background_color=(0.02, 0.03, 0.06, 1),
                       foreground_color=TEXT, hint_text_color=MUTED)
        box.add_widget(ti)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        ok = PillButton("Banao")

        def do(*a):
            s = ti.text.strip()
            sheet.dismiss()
            if s:
                on_ok(s)
        ok.bind(on_release=do)
        cancel = PillButton("Close")
        cancel.bind(on_release=lambda *a: sheet.dismiss())
        row.add_widget(ok)
        row.add_widget(cancel)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()

    # ---------------- photo -> text (uses AFFI's AI) ----------------
    def _img_pick(self, why):
        if not ANDROID:
            self._t12("Ye sirf phone par chalta hai.")
            return
        self._img_why = why
        try:
            from android import activity
            if not getattr(self, "_img12_bound", False):
                activity.bind(on_activity_result=self._img12_result)
                self._img12_bound = True
            it = Intent(Intent.ACTION_GET_CONTENT)
            it.setType("image/*")
            it.addCategory(Intent.CATEGORY_OPENABLE)
            PythonActivity.mActivity.startActivityForResult(it, IMG_REQ)
            self._t12("Photo chuniye...", "Photo chuniye.")
        except Exception as e:
            self._t12("Gallery nahi khuli: " + str(e)[:60])

    def _img12_result(self, request_code, result_code, data):
        if request_code != IMG_REQ or result_code != -1 or data is None:
            return
        try:
            path = self._save_picture(data.getData())
        except Exception as e:
            self._t12("Photo nahi lagi: " + str(e)[:60])
            return

        def go(dt):
            self.pending_image = path
            self.ask_ai("Is tasveer mein jo bhi likha hai woh bilkul waisa hi likh do, "
                        "usi zabaan mein. Sirf likha hua text do, aur kuch nahi.")
        Clock.schedule_once(go, 0.3)

    # ---------------- AI picture (free Pollinations service, no key) ----------------
    def image_create(self, idea):
        self._t12("Tasveer ban rahi hai, 20-30 second...", "Tasveer bana rahi hoon.")
        threading.Thread(target=self._image_worker, args=(idea,), daemon=True).start()

    def _image_worker(self, idea):
        try:
            url = ("https://image.pollinations.ai/prompt/%s?width=1024&height=1024&nologo=true"
                   % urllib.parse.quote(idea))
            try:
                import certifi
                ctx = ssl.create_default_context(cafile=certifi.where())
            except Exception:
                ctx = ssl.create_default_context()
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 AFFI"})
            with urllib.request.urlopen(req, timeout=90, context=ctx) as r:
                data = r.read()
            if len(data) < 2000:
                raise Exception("tasveer nahi aayi")
            uri = self._save_bytes_picture(data, "AFFI_art")
            self._t12("Tasveer ban gayi - Pictures/AFFI mein.", "Tasveer ban gayi, gallery dekhein.")
            self._view_image(uri)
        except Exception as e:
            self._t12("Tasveer nahi bani: " + str(e)[:60], "Tasveer nahi ban saki.")
        finally:
            self._detach12()

    def _save_bytes_picture(self, data, base):
        ContentValues = autoclass("android.content.ContentValues")
        MediaColumns = autoclass("android.provider.MediaStore$MediaColumns")
        Media = autoclass("android.provider.MediaStore$Images$Media")
        res = PythonActivity.mActivity.getContentResolver()
        cv = ContentValues()
        cv.put(MediaColumns.DISPLAY_NAME, "%s_%s.jpg" % (base, time.strftime("%Y%m%d_%H%M%S")))
        cv.put(MediaColumns.MIME_TYPE, "image/jpeg")
        cv.put(MediaColumns.RELATIVE_PATH, "Pictures/AFFI")
        uri = res.insert(Media.EXTERNAL_CONTENT_URI, cv)
        out = res.openOutputStream(uri)
        out.write(data)
        out.close()
        return uri

    def _view_image(self, uri):
        def go(dt):
            try:
                it = Intent(Intent.ACTION_VIEW)
                it.setDataAndType(uri, "image/*")
                it.addFlags(1 | 0x10000000)
                PythonActivity.mActivity.startActivity(it)
            except Exception:
                pass
        Clock.schedule_once(go, 1.0)

    # ---------------- text card ----------------
    def _detach12(self):
        try:
            from jnius import detach
            detach()
        except Exception:
            pass
            
