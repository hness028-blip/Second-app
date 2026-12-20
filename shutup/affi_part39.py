# AFFI part 39 - Termux + Code Runner + more languages + noise filter
#   * "termux kholo" / "termux on karo"  -> opens Termux
#   * "termux setup"                    -> shows the one-time setup steps
#   * "code run karo" / "yeh code run karo" / "code chalao" -> runs the last code AFFI wrote
#     (Python, Java, JavaScript/Node, C, C++, Go, Rust, PHP, Ruby, Bash, Lua, Perl in Termux;
#      HTML/CSS/JS pages open inside AFFI)
#   * "code runner" -> a screen: pick a language, paste/type code, Run
#   * Live (Gemini call) gets a run_code tool: "python mein hello world likh kar chalao"
#   * Noise filter (background noise is sent as silence): "noise filter on / band"
#   * Many more spoken languages in Settings > Sunne ki zabaan
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import base64
import json
import re

from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.textinput import TextInput

# ---------------------------------------------------------------- languages
_MORE_LANGS = [
    ("en-GB", "English (UK)"), ("en-AU", "English (Australia)"), ("es-MX", "Spanish (Mexico)"),
    ("fr-CA", "French (Canada)"), ("ur-IN", "Urdu (India)"), ("sd-PK", "Sindhi"),
    ("as-IN", "Assamese"), ("or-IN", "Odia"), ("si-LK", "Sinhala"), ("my-MM", "Burmese"),
    ("km-KH", "Khmer"), ("lo-LA", "Lao"), ("fil-PH", "Filipino"), ("jv-ID", "Javanese"),
    ("su-ID", "Sundanese"), ("he-IL", "Hebrew"), ("el-GR", "Greek"), ("cs-CZ", "Czech"),
    ("sk-SK", "Slovak"), ("hu-HU", "Hungarian"), ("ro-RO", "Romanian"), ("bg-BG", "Bulgarian"),
    ("sr-RS", "Serbian"), ("hr-HR", "Croatian"), ("bs-BA", "Bosnian"), ("sl-SI", "Slovenian"),
    ("mk-MK", "Macedonian"), ("sq-AL", "Albanian"), ("sv-SE", "Swedish"),
    ("nb-NO", "Norwegian"), ("da-DK", "Danish"), ("fi-FI", "Finnish"), ("is-IS", "Icelandic"),
    ("et-EE", "Estonian"), ("lv-LV", "Latvian"), ("lt-LT", "Lithuanian"),
    ("ca-ES", "Catalan"), ("eu-ES", "Basque"), ("gl-ES", "Galician"), ("az-AZ", "Azerbaijani"),
    ("ka-GE", "Georgian"), ("hy-AM", "Armenian"), ("kk-KZ", "Kazakh"), ("uz-UZ", "Uzbek"),
    ("ky-KG", "Kyrgyz"), ("tg-TJ", "Tajik"), ("tk-TM", "Turkmen"), ("mn-MN", "Mongolian"),
    ("ku-TR", "Kurdish"), ("am-ET", "Amharic"), ("so-SO", "Somali"), ("ha-NG", "Hausa"),
    ("yo-NG", "Yoruba"), ("ig-NG", "Igbo"), ("zu-ZA", "Zulu"), ("xh-ZA", "Xhosa"),
    ("af-ZA", "Afrikaans"), ("zh-TW", "Chinese (Taiwan)"), ("yue-HK", "Cantonese"),
    ("ar-EG", "Arabic (Egypt)"), ("ar-AE", "Arabic (UAE)"),
]
try:
    import affi_part33 as _p33
    _have = {c for c, _ in _p33.LANG_OPTIONS}
    for _c, _n in _MORE_LANGS:
        if _c not in _have:
            _p33.LANG_OPTIONS.append((_c, _n))
    import affi_part2 as _p2
    for _c, _n in _p33.LANG_OPTIONS:
        _p2.LANG_NAMES.setdefault(_c, _n)
        if _c not in _p2.LANG_REPLY:
            _p2.LANG_REPLY[_c] = "IMPORTANT: Always reply in %s." % _n
except Exception:
    pass

# ---------------------------------------------------------------- code runner
# language -> (file name, termux package, run command)
RUNNERS = {
    "python": ("main.py", "python", "python main.py"),
    "java": ("Main.java", "openjdk-17", "java Main.java"),
    "javascript": ("main.js", "nodejs", "node main.js"),
    "c": ("main.c", "clang", "clang main.c -o main && ./main"),
    "cpp": ("main.cpp", "clang", "clang++ main.cpp -o main && ./main"),
    "go": ("main.go", "golang", "go run main.go"),
    "rust": ("main.rs", "rust", "rustc main.rs -o main && ./main"),
    "php": ("main.php", "php", "php main.php"),
    "ruby": ("main.rb", "ruby", "ruby main.rb"),
    "bash": ("main.sh", "", "bash main.sh"),
    "lua": ("main.lua", "lua54", "lua5.4 main.lua"),
    "perl": ("main.pl", "perl", "perl main.pl"),
    "kotlin": ("main.kts", "kotlin", "kotlinc -script main.kts"),
    "html": ("index.html", "", ""),
}
LANG_WORDS = [("python", "python"), ("py", "python"), ("java", "java"),
              ("javascript", "javascript"), ("js", "javascript"), ("node", "javascript"),
              ("c++", "cpp"), ("cpp", "cpp"), ("golang", "go"), ("go", "go"),
              ("rust", "rust"), ("php", "php"), ("ruby", "ruby"), ("bash", "bash"),
              ("shell", "bash"), ("sh", "bash"), ("termux", "bash"), ("lua", "lua"),
              ("perl", "perl"), ("kotlin", "kotlin"), ("html", "html"), ("css", "html"),
              ("website", "html"), ("c", "c")]
TOOL_NAMES = ["python", "java", "javascript", "c", "cpp", "go", "rust", "php", "ruby", "bash",
              "lua", "perl", "kotlin", "html"]

TERMUX_STEPS = (
    "TERMUX SETUP (sirf ek dafa)\n\n"
    "1. Termux F-Droid ya GitHub se install karein (Play Store wala purana hai).\n"
    "2. Termux kholein aur yeh likhein:\n"
    "   pkg update -y && pkg upgrade -y\n"
    "   pkg install -y python openjdk-17 nodejs clang\n"
    "   mkdir -p ~/.termux\n"
    "   echo \"allow-external-apps=true\" >> ~/.termux/termux.properties\n"
    "   termux-reload-settings\n"
    "3. Phone Settings > Apps > ShutUp (AFFI) > Permissions > 'Run commands in Termux "
    "environment' ko Allow karein.\n"
    "4. Termux ko 'Display over other apps' ki ijazat bhi de dein.\n\n"
    "Phir bolein: 'termux kholo', 'code run karo', 'python mein hello likh kar chalao', "
    "'termux mein pkg update karo', 'code runner'.")


def guess_lang(code, hint=""):
    h = (hint or "").lower()
    for w, lang in LANG_WORDS:
        if re.search(r"(^|[^a-z+])%s([^a-z+]|$)" % re.escape(w), h):
            return lang
    c = code or ""
    if re.search(r"<html|<!doctype|<body|<div", c, re.I):
        return "html"
    if "public static void main" in c or re.search(r"\bclass \w+\s*\{", c) and "System.out" in c:
        return "java"
    if "#include" in c:
        return "cpp" if ("std::" in c or "iostream" in c) else "c"
    if re.search(r"\bfn main\s*\(", c):
        return "rust"
    if re.search(r"^package main", c, re.M):
        return "go"
    if c.lstrip().startswith("<?php"):
        return "php"
    if re.search(r"console\.log|\bconst \w+ =|\blet \w+ =|=> *\{", c):
        return "javascript"
    if re.search(r"^\s*(pkg|apt|cd|ls|echo|mkdir|git|curl|wget) ", c, re.M) or c.startswith("#!"):
        return "bash"
    if re.search(r"\bputs\b|\bend$", c, re.M) and "def " in c and ":" not in c.split("\n")[0]:
        return "ruby"
    return "python"


def termux_script(lang, code):
    fname, pkg, run = RUNNERS.get(lang, RUNNERS["python"])
    b64 = base64.b64encode(code.encode("utf-8")).decode("ascii")
    parts = ["mkdir -p ~/affi_code", "cd ~/affi_code"]
    if pkg:
        first = run.split()[0]
        parts.append("command -v %s >/dev/null 2>&1 || pkg install -y %s" % (first, pkg))
    parts.append("echo %s | base64 -d > %s" % (b64, fname))
    parts.append("echo '--- %s chal raha hai ---'" % lang)
    parts.append(run)
    parts.append("echo; echo '--- khatam (Enter dabayein) ---'; read _")
    return "; ".join(parts[:2]) + "; " + " && ".join(parts[2:4]) + "; " + "; ".join(parts[4:])


try:
    import affi_part31 as _p31
    _p31.TOOLS[0]["functionDeclarations"].append({
        "name": "run_code",
        "description": ("Run code on his phone. language = python, java, javascript, c, cpp, go, "
                        "rust, php, ruby, bash, lua, perl, kotlin or html. code = the full code. "
                        "Use when he says run/chalao/execute. HTML opens inside AFFI, the rest "
                        "runs in Termux and he sees the output there."),
        "parameters": {"type": "OBJECT", "properties": {
            "language": {"type": "STRING"}, "code": {"type": "STRING"}},
            "required": ["code"]}})
except Exception:
    pass

try:
    import affi_part12 as _p12
    for _t in (("Code Runner", "code runner"), ("Termux kholo", "termux kholo"),
               ("Termux setup", "termux setup"), ("Last code chalao", "code run karo"),
               ("Noise filter", "noise filter")):
        if _t not in _p12.TOOL_LIST:
            _p12.TOOL_LIST.insert(0, _t)
except Exception:
    pass


class AppPart39:

    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._p39_perm(), 6)
        Clock.schedule_once(lambda dt: self._p39_gate(self.settings.get("noise_gate", True)), 3)

    def _p39_perm(self):
        if not ANDROID:
            return
        try:
            from android.permissions import request_permissions, check_permission
            p = "com.termux.permission.RUN_COMMAND"
            if not check_permission(p):
                request_permissions([p])
        except Exception as e:
            write_crash("p39 perm: %s" % e)

    def _p39_gate(self, on):
        if not ANDROID:
            return
        try:
            autoclass("org.affi.access.AffiLive").setGate(bool(on))
        except Exception:
            pass

    # remember the last code AFFI wrote (and its language)
    def extract_code(self, answer):
        code = super().extract_code(answer)
        try:
            m = re.search(r"```([a-zA-Z0-9+#-]*)\n", answer or "")
            self._p39_code = code
            self._p39_lang = guess_lang(code, m.group(1) if m else "")
        except Exception:
            pass
        return code

    # ---------- running ----------
    def run_code(self, code, lang=None):
        code = (code or "").strip()
        if not code:
            self.say("Abhi koi code nahi hai. Pehle code likhwaiye, phir 'code run karo' boliye.")
            return "no code"
        lang = lang if lang in RUNNERS else guess_lang(code, lang or "")
        if lang == "html":
            try:
                self.show_html(code)
            except Exception as e:
                return "html error: %s" % e
            self.say("Page khol diya. Band karne ke liye back dabaiye.")
            return "html page khol diya"
        if not ANDROID:
            return "phone par hi chalega"
        try:
            res = str(self.termux_go(termux_script(lang, code)))
        except Exception as e:
            res = "termux error: %s" % e
        if res.startswith(("Termux mein chala", "Termux khol kar")):
            self.say("%s code Termux mein chala diya, output wahan dekhiye." % lang.capitalize())
            return "%s code Termux mein chal raha hai" % lang
        self.say("Termux ne code nahi liya. Termux setup ke steps screen par hain.")
        self.show_text("Termux", res + "\n\n" + TERMUX_STEPS, copy=True)
        return res

    def termux_go(self, cmd):
        D = autoclass("org.affi.access.AffiDo")
        return str(D.termux(cmd))

    def open_termux(self):
        if not ANDROID:
            return
        try:
            r = str(autoclass("org.affi.access.AffiDo").openApp("Termux"))
        except Exception as e:
            r = str(e)
        if r.startswith("opened"):
            self.say("Termux khol diya.")
        else:
            self.say("Termux phone mein nahi mila. Setup ke steps screen par hain.")
            self.show_text("Termux", TERMUX_STEPS, copy=True)

    def code_runner(self):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="",
                          auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("Code Runner", 19, TEXT, bold=True, halign="center"))
        box.add_widget(head)
        st = {"lang": getattr(self, "_p39_lang", "python") or "python"}
        langs = GridLayout(cols=5, spacing=dp(4), size_hint_y=None, height=dp(120))
        btns = {}

        def pick(l):
            st["lang"] = l
            for k, b in btns.items():
                b.text = ("> " + k) if k == l else k
        for l in TOOL_NAMES:
            b = PillButton(l, size_hint_y=None, height=dp(36))
            b.bind(on_release=lambda w, l=l: pick(l))
            btns[l] = b
            langs.add_widget(b)
        box.add_widget(langs)
        ti = TextInput(text=getattr(self, "_p39_code", "") or "print('Hello from AFFI')",
                       font_size=sp(14), background_color=(0.02, 0.03, 0.06, 1),
                       foreground_color=TEXT, cursor_color=CYAN, font_name=MONO)
        box.add_widget(ti)
        row = BoxLayout(size_hint_y=None, height=dp(52), spacing=dp(8))
        run = PillButton("RUN")
        run.bind(on_release=lambda *a: self.run_code(ti.text, st["lang"]))
        auto = PillButton("Auto language")
        auto.bind(on_release=lambda *a: pick(guess_lang(ti.text)))
        tx = PillButton("Termux setup")
        tx.bind(on_release=lambda *a: self.show_text("Termux", TERMUX_STEPS, copy=True))
        for w in (run, auto, tx):
            row.add_widget(w)
        box.add_widget(row)
        pick(st["lang"])
        sheet.add_widget(box)
        sheet.open()

    # ---------- Live tool ----------
    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        if c.get("name") == "run_code":
            a = c.get("args") or {}
            code = str(a.get("code", "")) or getattr(self, "_p39_code", "")
            res = self.run_code(code, str(a.get("language", "")).lower())
            try:
                self._live().sendToolResult(str(c.get("id", "")), "run_code", res)
            except Exception:
                pass
            return None
        return super()._p31_tool(raw)

    # ---------- voice / typed commands ----------
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?،").split())
        try:
            if self._p39_cmd(t, original or text or ""):
                return None
        except Exception as e:
            self.heard_lbl.text = "> code runner error: " + str(e)[:60]
            return None
        return super().run_command(text, original)

    def _p39_cmd(self, t, raw):
        if re.search(r"\btermux\b.*\b(setup|set up|steps|kaise)\b", t):
            self.show_text("Termux", TERMUX_STEPS, copy=True)
            self.say("Termux setup ke steps screen par hain.")
            return True
        if re.fullmatch(r"(termux|ٹرمکس)( app)? ?(on|chalu|open|khol|kholo|khol do|on karo|"
                        r"on kar do|start|start karo|chalao)?", t):
            self.open_termux()
            return True
        if t in ("code runner", "code runner kholo", "runner", "code chalane wala"):
            self.code_runner()
            return True
        if re.search(r"\b(noise filter|shor filter)\b", t):
            on = not re.search(r"\b(band|off|hatao)\b", t)
            if t in ("noise filter", "shor filter"):
                on = not self.settings.get("noise_gate", True)
            self.settings["noise_gate"] = on
            self.save_settings()
            self._p39_gate(on)
            self.say("Noise filter %s." % ("on hai, peeche ka shor nahi jayega" if on else "band"))
            return True
        if re.search(r"\b(code|program|script)\b.*\b(run|chalao|chala do|chalaao|execute)\b", t) \
                or re.search(r"\b(run|chalao|execute)\b.*\b(code|program|script)\b", t):
            code = getattr(self, "_p39_code", "")
            m = re.search(r"```[a-zA-Z0-9+#-]*\n(.*?)```", raw, re.S)
            if m:
                code = m.group(1)
            lang = None
            for w, l in LANG_WORDS:
                if len(w) > 1 and re.search(r"\b%s\b" % re.escape(w), t):
                    lang = l
                    break
            self.run_code(code, lang or getattr(self, "_p39_lang", None))
            return True
        return False

    # Tools button: always the tools screen
    def tools_menu(self):
        try:
            return super().tools_menu()
        except Exception as e:
            write_crash("p39 tools: %s" % e)
            self.show_text("Tools", "\n".join(l for l, _ in _p12.TOOL_LIST))
