# AFFI part 40 - Termux tool screen + direct GitHub
#   Termux:
#     * Commands run in the background and the OUTPUT comes back into AFFI.
#     * If Termux refuses (permission / allow-external-apps off) AFFI opens Termux
#       and pastes the command by itself (Accessibility).
#     * "termux tool" -> screen inside AFFI: command box, Run, output, quick buttons,
#       status line (what is missing) and "Fix setup".
#   GitHub (AFFI talks to the GitHub API by itself):
#     * "github se <owner/repo> install karo" or a github.com link -> git clone in Termux
#       and auto install (requirements.txt / package.json / setup.py / install.sh / Makefile)
#     * "github search <name>" -> list of repos with Install / README buttons
#     * "mere github repos" -> his own repos (token in Settings for private ones)
#     * Gemini Live tools: termux_run, github_install, github_search
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import re
import ssl
import threading
import urllib.parse
import urllib.request

from kivy.core.clipboard import Clipboard
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.textinput import TextInput

GH_USER = "hness028-blip"
SETUP_CMDS = ("pkg update -y && pkg upgrade -y\n"
              "pkg install -y git python openjdk-17 nodejs clang\n"
              "mkdir -p ~/.termux\n"
              "echo \"allow-external-apps=true\" >> ~/.termux/termux.properties\n"
              "termux-reload-settings")
QUICK = [("pkg update", "pkg update -y && pkg upgrade -y"),
         ("python", "pkg install -y python"), ("java", "pkg install -y openjdk-17"),
         ("node", "pkg install -y nodejs"), ("git", "pkg install -y git"),
         ("ls", "ls -la"), ("storage", "termux-setup-storage"), ("clear", "")]

try:
    import affi_part31 as _p31
    _p31.TOOLS[0]["functionDeclarations"].extend([
        {"name": "termux_run",
         "description": ("Run a bash command in Termux in the background and get its output "
                         "back (stdout/stderr). Use for pkg install, pip, git, ls, python ... "
                         "cmd = full bash command."),
         "parameters": {"type": "OBJECT", "properties": {"cmd": {"type": "STRING"}},
                        "required": ["cmd"]}},
        {"name": "github_install",
         "description": ("Install a tool/project from GitHub into Termux: clones it and runs "
                         "its installer. repo = 'owner/name', a github.com link, or just a "
                         "name (then the best search match is used)."),
         "parameters": {"type": "OBJECT", "properties": {"repo": {"type": "STRING"}},
                        "required": ["repo"]}},
        {"name": "github_search",
         "description": "Search GitHub repositories. q = what to search. Returns top repos.",
         "parameters": {"type": "OBJECT", "properties": {"q": {"type": "STRING"}},
                        "required": ["q"]}},
    ])
except Exception:
    pass

try:
    import affi_part12 as _p12
    for _t in (("Termux tool", "termux tool"), ("GitHub", "github search")):
        if _t not in _p12.TOOL_LIST:
            _p12.TOOL_LIST.insert(0, _t)
except Exception:
    pass


def _ssl_ctx():
    try:
        import certifi
        return ssl.create_default_context(cafile=certifi.where())
    except Exception:
        return ssl.create_default_context()


def install_script(full, clone_url):
    name = full.split("/")[-1]
    q = lambda x: "'" + x.replace("'", "'\\''") + "'"  # noqa: E731
    return "; ".join([
        "command -v git >/dev/null 2>&1 || pkg install -y git",
        "mkdir -p ~/gh && cd ~/gh",
        "if [ -d %s ]; then cd %s && git pull; else git clone --depth 1 %s %s && cd %s; fi"
        % (q(name), q(name), q(clone_url), q(name), q(name)),
        "echo '== %s =='" % full,
        "if [ -f requirements.txt ]; then (command -v pip >/dev/null 2>&1 || pkg install -y python)"
        " && pip install -r requirements.txt; fi",
        "if [ -f setup.py ] || [ -f pyproject.toml ]; then (command -v pip >/dev/null 2>&1 || "
        "pkg install -y python) && pip install .; fi",
        "if [ -f package.json ]; then (command -v npm >/dev/null 2>&1 || pkg install -y nodejs)"
        " && npm install; fi",
        "for f in install.sh setup.sh build.sh; do if [ -f $f ]; then bash $f; break; fi; done",
        "if [ -f Makefile ]; then (command -v make >/dev/null 2>&1 || pkg install -y make clang)"
        " && make; fi",
        "echo; echo 'INSTALL KHATAM: ~/gh/%s'; ls" % name])


def parse_repo(text):
    m = re.search(r"github\.com[/:]([\w.-]+)/([\w.-]+)", text or "")
    if m:
        return "%s/%s" % (m.group(1), m.group(2).replace(".git", ""))
    m = re.search(r"\b([\w.-]+)\s*/\s*([\w.-]+)\b", text or "")
    if m and not m.group(1).isdigit():
        return "%s/%s" % (m.group(1), m.group(2))
    return None


class AppPart40:

    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        self._tx_ready = None
        Clock.schedule_once(lambda dt: self.termux_check(), 10)

    # ================================================================ Termux core
    def _D(self):
        return autoclass("org.affi.access.AffiDo")

    def termux_check(self, done=None):
        """Finds what is missing. done(status_text, ready_bool)."""
        if not ANDROID:
            if done:
                done("Sirf phone par", False)
            return
        try:
            D = self._D()
            if not D.termuxInstalled():
                self._tx_ready = False
                if done:
                    done("Termux install nahi hai (F-Droid/GitHub se lein)", False)
                return
            if not D.termuxPermission():
                self._tx_ready = False
                try:
                    from android.permissions import request_permissions
                    request_permissions(["com.termux.permission.RUN_COMMAND"])
                except Exception:
                    pass
                if done:
                    done("Ijazat nahi: ShutUp > Permissions > 'Run commands in Termux' Allow", False)
                return
        except Exception as e:
            if done:
                done("check error: %s" % e, False)
            return

        def got(out, ok):
            if ok and "affi_ok" in out:
                self._tx_ready = True
                msg, r = "Termux tayyar hai", True
            elif "allow-external-apps" in out or "external" in out.lower():
                self._tx_ready = False
                msg, r = "allow-external-apps band hai - 'Fix setup' dabayein", False
            else:
                self._tx_ready = None
                msg, r = "Termux jawab nahi de raha - Termux ek dafa khol kar band karein", False
            if done:
                done(msg, r)
        self.termux_bg("echo affi_ok", got, timeout=8, fallback=False)

    def termux_go(self, cmd):
        """Visible run. If Termux isn't set up, AFFI opens it and pastes the command."""
        D = self._D()
        if getattr(self, "_tx_ready", None) is False:
            return str(D.termuxType(cmd))
        return str(D.termux(cmd))

    def _p38_termux(self, cmd):
        if not ANDROID or not cmd:
            return "command nahi mili"
        try:
            return self.termux_go(cmd)
        except Exception as e:
            return "termux error: %s" % e

    def termux_bg(self, cmd, cb, timeout=600, fallback=True):
        """Background run with output. cb(text, ok)."""
        if not ANDROID:
            cb("Termux sirf phone par chalta hai", False)
            return
        try:
            rid = str(self._D().termuxBg(cmd))
        except Exception as e:
            rid = "failed: %s" % e
        if rid.startswith("failed"):
            if fallback:
                try:
                    r = self.termux_go(cmd)
                except Exception as e:
                    r = str(e)
                cb("Output wapas nahi aa sakta (%s).\n%s" % (rid[8:], r), False)
            else:
                cb(rid, False)
            return
        st = {"t": 0.0}

        def poll(dt):
            st["t"] += 0.5
            try:
                r = str(self._D().termuxResult(rid))
            except Exception as e:
                r = json.dumps({"errmsg": str(e)})
            if r:
                try:
                    o = json.loads(r)
                except Exception:
                    o = {"stdout": r}
                out = (o.get("stdout") or "").rstrip()
                err = (o.get("stderr") or "").rstrip()
                em = (o.get("errmsg") or "").strip()
                txt = out
                if err:
                    txt += ("\n" if txt else "") + err
                if em and em != "null":
                    txt += ("\n" if txt else "") + "[termux] " + em
                ok = not em or em == "null"
                if not ok and "allow-external-apps" in em:
                    self._tx_ready = False
                cb(txt or "(koi output nahi, exit %s)" % o.get("exit", "?"), ok)
                return False
            if st["t"] >= timeout:
                cb("Abhi tak chal raha hai... (Termux notification dekhein)", True)
                return False
        Clock.schedule_interval(poll, 0.5)

    # ================================================================ Termux screen
    def termux_screen(self, first_cmd=None):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="",
                          auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("Termux", 20, TEXT, bold=True, halign="center"))
        gh = PillButton("GitHub", size_hint_x=None, width=dp(96))
        gh.bind(on_release=lambda *a: self.github_screen())
        head.add_widget(gh)
        box.add_widget(head)
        status = make_label("Check ho raha hai...", 13, CYAN, height=36)
        box.add_widget(status)
        srow = BoxLayout(size_hint_y=None, height=dp(44), spacing=dp(6))
        fix = PillButton("Fix setup")
        chk = PillButton("Dobara check")
        opn = PillButton("Termux kholo")
        for w in (fix, chk, opn):
            srow.add_widget(w)
        box.add_widget(srow)
        out = TextInput(text="", readonly=True, font_name=MONO, font_size=sp(12),
                        background_color=(0.0, 0.0, 0.0, 1), foreground_color=(0.5, 1, 0.6, 1))
        box.add_widget(out)
        quick = GridLayout(cols=4, spacing=dp(4), size_hint_y=None, height=dp(84))
        box.add_widget(quick)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(6))
        cmd = TextInput(hint_text="command likhein, e.g. pkg install git", multiline=False,
                        font_name=MONO, font_size=sp(14), background_color=(0.02, 0.03, 0.06, 1),
                        foreground_color=TEXT, cursor_color=CYAN)
        run = PillButton("Run", size_hint_x=None, width=dp(80))
        row.add_widget(cmd)
        row.add_widget(run)
        box.add_widget(row)
        sheet.add_widget(box)

        def show_status(msg, ok):
            status.text = ("OK  " if ok else "!!  ") + msg
            status.color = CYAN if ok else (1, 0.45, 0.45, 1)

        def go(c):
            c = (c or "").strip()
            if not c:
                out.text = ""
                return
            out.text += "\n$ %s\n... chal raha hai\n" % c

            def done(txt, ok):
                out.text = out.text.replace("... chal raha hai\n", "", 1) + txt + "\n"
                if len(out.text) > 20000:
                    out.text = out.text[-20000:]
            self.termux_bg(c, done)
        run.bind(on_release=lambda *a: (go(cmd.text), setattr(cmd, "text", "")))
        cmd.bind(on_text_validate=lambda *a: (go(cmd.text), setattr(cmd, "text", "")))
        for label, c in QUICK:
            b = PillButton(label, size_hint_y=None, height=dp(38))
            b.bind(on_release=lambda w, c=c: go(c))
            quick.add_widget(b)

        def do_fix(*a):
            Clipboard.copy(SETUP_CMDS)
            out.text += ("\nSetup commands copy ho gayi. Termux khul raha hai - lamba daba kar "
                         "Paste karein aur Enter dabayein. Phir ShutUp ki App info > Permissions "
                         "mein 'Run commands in Termux environment' Allow karein.\n\n"
                         + SETUP_CMDS + "\n")
            try:
                self._D().termuxType(SETUP_CMDS)
            except Exception:
                pass
        fix.bind(on_release=do_fix)
        chk.bind(on_release=lambda *a: self.termux_check(show_status))
        opn.bind(on_release=lambda *a: self.open_termux())
        sheet.open()
        self.termux_check(show_status)
        if first_cmd:
            Clock.schedule_once(lambda dt: go(first_cmd), 1.5)
        self._tx_go = go
        return go

    # ================================================================ GitHub API
    def gh_api(self, path, raw=False):
        url = path if path.startswith("http") else "https://api.github.com" + path
        req = urllib.request.Request(url, headers={
            "User-Agent": "AFFI-ShutUp", "Accept": "application/vnd.github+json"})
        tok = (self.settings.get("gh_token") or "").strip()
        if tok:
            req.add_header("Authorization", "Bearer " + tok)
        with urllib.request.urlopen(req, timeout=20, context=_ssl_ctx()) as r:
            data = r.read().decode("utf-8", "replace")
        return data if raw else json.loads(data)

    def _bg(self, fn, done):
        def run():
            try:
                r, e = fn(), None
            except Exception as ex:
                r, e = None, ex
            Clock.schedule_once(lambda dt: done(r, e))
        threading.Thread(target=run, daemon=True).start()

    def gh_search(self, q, done):
        self._bg(lambda: self.gh_api("/search/repositories?per_page=10&q="
                                     + urllib.parse.quote(q))["items"], done)

    def gh_resolve(self, text, done):
        """'owner/repo', a link, or a name -> repo dict."""
        full = parse_repo(text)

        def fn():
            if full:
                return self.gh_api("/repos/" + full)
            items = self.gh_api("/search/repositories?per_page=1&q="
                                + urllib.parse.quote(text))["items"]
            if not items:
                raise ValueError("GitHub par '%s' nahi mila" % text)
            return items[0]
        self._bg(fn, done)

    def gh_install(self, text, report=None):
        """Clone + install in Termux. report(text) gets the result."""
        report = report or (lambda t: None)

        def got(repo, err):
            if err:
                msg = "GitHub error: %s" % str(err)[:120]
                self.say("GitHub se repo nahi mila.")
                report(msg)
                return
            full = repo["full_name"]
            url = repo.get("clone_url") or "https://github.com/%s.git" % full
            tok = (self.settings.get("gh_token") or "").strip()
            if repo.get("private") and tok:
                url = url.replace("https://", "https://x-access-token:%s@" % tok)
            self.say("%s Termux mein install kar rahi hoon." % repo.get("name", full))
            go = self.termux_screen()
            go_cmd = install_script(full, url)
            go(go_cmd)
            report("%s install shuru: git clone + installer, output Termux screen par" % full)
        self.gh_resolve(text, got)

    def gh_readme(self, full, show=True):
        def fn():
            return self.gh_api("/repos/%s/readme" % full, raw=False)

        def done(r, e):
            if e:
                self.show_text("README", "README nahi mila: %s" % e)
                return
            import base64
            txt = base64.b64decode(r.get("content", "")).decode("utf-8", "replace")
            blocks = re.findall(r"```[a-zA-Z]*\n(.*?)```", txt, re.S)
            steps = [b.strip() for b in blocks if re.search(
                r"\b(pkg|apt|pip|pip3|npm|git clone|bash|chmod|python|make|cargo|go install)\b", b)]
            self._gh_steps = "\n".join(steps)
            if show:
                head = ("INSTALL COMMANDS (README se):\n" + self._gh_steps + "\n\n" if steps
                        else "")
                self._gh_readme_sheet(full, head + txt[:12000])
        self._bg(fn, done)

    def _gh_readme_sheet(self, full, text):
        sheet = ModalView(size_hint=(0.97, 0.92), background_color=(0, 0, 0, 0.7), background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(12), dp(10)), spacing=dp(8))
        box.add_widget(make_label(full, 17, TEXT, bold=True, height=30))
        ti = TextInput(text=text, readonly=True, font_name=MONO, font_size=sp(11),
                       background_color=(0.02, 0.03, 0.06, 1), foreground_color=TEXT)
        box.add_widget(ti)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(6))
        inst = PillButton("Auto install")
        inst.bind(on_release=lambda *a: (sheet.dismiss(), self.gh_install(full)))
        steps = PillButton("README commands chalao")

        def run_steps(*a):
            s = getattr(self, "_gh_steps", "")
            if not s:
                self.say("README mein install commands nahi milin.")
                return
            sheet.dismiss()
            name = full.split("/")[-1]
            go = self.termux_screen()
            go("mkdir -p ~/gh && cd ~/gh && ([ -d %s ] || git clone --depth 1 https://github.com/%s.git %s)"
               " && cd %s && %s" % (name, full, name, name,
                                    " && ".join(l.strip() for l in s.splitlines()
                                                if l.strip() and not l.strip().startswith("#"))))
        steps.bind(on_release=run_steps)
        close = PillButton("Close")
        close.bind(on_release=lambda *a: sheet.dismiss())
        for w in (inst, steps, close):
            row.add_widget(w)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()

    def github_screen(self, query=""):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="",
                          auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("GitHub", 20, TEXT, bold=True, halign="center"))
        mine = PillButton("Mere repos", size_hint_x=None, width=dp(120))
        head.add_widget(mine)
        box.add_widget(head)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(6))
        q = TextInput(text=query, hint_text="search ya owner/repo ya link", multiline=False,
                      font_size=sp(15), background_color=(0.02, 0.03, 0.06, 1),
                      foreground_color=TEXT, cursor_color=CYAN)
        sb = PillButton("Search", size_hint_x=None, width=dp(96))
        row.add_widget(q)
        row.add_widget(sb)
        box.add_widget(row)
        info = make_label("", 13, MUTED, height=24)
        box.add_widget(info)
        sv = ScrollView()
        lst = GridLayout(cols=1, spacing=dp(6), size_hint_y=None)
        lst.bind(minimum_height=lst.setter("height"))
        sv.add_widget(lst)
        box.add_widget(sv)
        sheet.add_widget(box)

        def fill(items, err):
            lst.clear_widgets()
            if err:
                info.text = "Error: %s" % str(err)[:80]
                return
            info.text = "%d repos" % len(items)
            for it in items:
                full = it["full_name"]
                c = Card(orientation="vertical", radius=16, size_hint_y=None, height=dp(120),
                         padding=(dp(10), dp(6)), spacing=dp(2))
                c.add_widget(make_label("%s   * %s" % (full, it.get("stargazers_count", 0)),
                                        14, TEXT, bold=True, height=22))
                c.add_widget(make_label((it.get("description") or "")[:110], 12, MUTED,
                                        height=34))
                r = BoxLayout(size_hint_y=None, height=dp(40), spacing=dp(6))
                b1 = PillButton("Install")
                b1.bind(on_release=lambda w, f=full: (sheet.dismiss(), self.gh_install(f)))
                b2 = PillButton("README")
                b2.bind(on_release=lambda w, f=full: self.gh_readme(f))
                b3 = PillButton("Link")
                b3.bind(on_release=lambda w, u=it.get("html_url", ""): self.open_url(u))
                for b in (b1, b2, b3):
                    r.add_widget(b)
                c.add_widget(r)
                lst.add_widget(c)

        def search(*a):
            t = q.text.strip()
            if not t:
                return
            full = parse_repo(t)
            info.text = "dhoond rahi hoon..."
            if full:
                self._bg(lambda: [self.gh_api("/repos/" + full)], fill)
            else:
                self.gh_search(t, fill)

        def my_repos(*a):
            info.text = "aapke repos..."
            tok = (self.settings.get("gh_token") or "").strip()
            path = ("/user/repos?per_page=50&sort=updated" if tok
                    else "/users/%s/repos?per_page=50&sort=updated" % GH_USER)
            self._bg(lambda: self.gh_api(path), fill)
        sb.bind(on_release=search)
        q.bind(on_text_validate=search)
        mine.bind(on_release=my_repos)
        sheet.open()
        if query:
            Clock.schedule_once(search, 0.3)

    # ================================================================ Live tools
    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        name = c.get("name")
        a = c.get("args") or {}
        cid = str(c.get("id", ""))

        def send(txt):
            try:
                self._live().sendToolResult(cid, name, str(txt)[-3000:])
            except Exception:
                pass
        if name in ("termux_run", "termux"):
            self.termux_bg(str(a.get("cmd", "")), lambda t, ok: send(t), timeout=120)
            return None
        if name == "github_install":
            self.gh_install(str(a.get("repo", "")), send)
            return None
        if name == "github_search":
            def got(items, err):
                if err:
                    send("error: %s" % err)
                    return
                send("\n".join("%s - %s" % (i["full_name"], (i.get("description") or "")[:80])
                               for i in items[:8]) or "kuch nahi mila")
            self.gh_search(str(a.get("q", "")), got)
            return None
        return super()._p31_tool(raw)

    # ================================================================ commands
    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = " ".join(raw.lower().strip(" .!?،").split())
        try:
            if self._p40_cmd(t, raw):
                return None
        except Exception as e:
            self.heard_lbl.text = "> termux/github error: " + str(e)[:60]
            return None
        return super().run_command(text, original)

    def _p40_cmd(self, t, raw):
        if t in ("termux tool", "termux tools", "termux screen", "termux panel", "terminal",
                 "termux andar", "termux check", "termux status"):
            self.termux_screen()
            return True
        m = re.match(r"termux (?:mein|me|main|par|pe)\s+(.+?)(?:\s+(?:chalao|karo|run karo|"
                     r"chala do|kar do|install karo))?$", t)
        if m and not re.search(r"\b(setup|kholo|on karo)\b", t):
            c = m.group(1)
            w = re.match(r"(.+?) install$", c)
            if w and not c.startswith(("pkg", "pip", "npm", "apt")):
                c = "pkg install -y " + w.group(1)
            elif c in ("update", "pkg update", "sab update"):
                c = "pkg update -y && pkg upgrade -y"
            self.termux_screen(first_cmd=c)
            return True
        if "github" in t or "گٹ ہب" in t or "github.com/" in raw:
            if re.search(r"\b(mere|meri|my|apne)\b.*\brepos?\b", t):
                self.github_screen()
                return True
            m = re.search(r"github(?: se| say| sy| ka| ki| par| pe)?\s+(.+?)\s+(?:install|"
                          r"daal|dal|download|clone|laga)\w*(?: karo| kar do| do)?$", t)
            if m or re.search(r"\b(install|clone)\b", t):
                target = parse_repo(raw) or (m.group(1) if m else "")
                target = re.sub(r"^(se|say|ka|ki|par|pe)\s+", "", target or "").strip()
                if target:
                    self.gh_install(target)
                    return True
            m = re.search(r"github(?: par| pe| mein| me)?\s+(?:search\s+)?(.+?)(?:\s+(?:search|"
                          r"dhoondo|dhundo|talash)\w*(?: karo)?)?$", t)
            q = m.group(1).strip() if m else ""
            q = re.sub(r"^(search|par|pe|se)\s+", "", q)
            self.github_screen(q if q not in ("", "search", "kholo", "open") else "")
            return True
        return False
