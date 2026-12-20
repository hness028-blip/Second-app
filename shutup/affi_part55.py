# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: OFFLINE MODE + CODE AGENT (owner)
#   OFFLINE: when the phone has no internet, Gemini Live is switched off and ShutUp uses the
#     phone's own mic (offline speech pack if installed) and the phone voice. Everything kept
#     on the phone still works: memories ("kya yaad hai"), reminders, to-do, notes, shopping,
#     time/date, battery, calculator, torch/volume/brightness/settings, apps, calls/SMS,
#     screen read/copy/paste. Questions that need AI get a short "internet chahiye" answer.
#     When the internet comes back, the Live call starts again by itself.
#   CODE AGENT (owner only, Claude thinks, Termux runs - like a person doing it):
#     "ek JavaScript likho jo 1 se 10 tak gine aur chala ke dikhao",
#     "python script banao jo ... ", "termux mein ... karo / chalao".
#     Claude writes the code, ShutUp saves it in Termux (~/shutup_code/), installs what is
#     missing, runs it with the Termux LIVE screen, reads the result; if it fails it sends the
#     error back to Claude and tries again (max 3 times), then says a short summary.
#     Anything that deletes files, changes the system or downloads a lot is asked first ("karun?").
import base64
import json
import re
import threading
import time

from affi_base import *  # noqa
from affi_widgets import *  # noqa

YES = ("haan", "han", "ji", "ji haan", "yes", "haan karo", "kar do", "karo", "ok", "theek hai", "chalao", "haan chalao")
NO = ("nahi", "nahin", "no", "mat karo", "cancel", "rehne do")

RISKY_RE = re.compile(r"(\brm\s|\brmdir\b|\bdd\s|\bmkfs|\bchmod\s+-R|\bchown\b|>\s*/dev/|\bshutdown\b|\breboot\b|"
                      r"\bkill\b|\bpkill\b|\bsu\b|\bcurl\b[^|]*\|\s*(ba)?sh|\bwget\b[^|]*\|\s*(ba)?sh|\bformat\b|"
                      r"\bgit clone\b|\bpip install\b|\bnpm install\b|\bapt (?:upgrade|dist-upgrade)\b)")

AGENT_RULES = (
    "You are a coding agent that runs code on an Android phone inside Termux (bash, no root). "
    "Reply with ONLY one JSON object, no markdown: {\"lang\": \"python|node|bash|html\", "
    "\"filename\": \"short_name.ext\", \"code\": \"full file content\", \"packages\": [\"termux pkg names "
    "needed, e.g. python, nodejs\"], \"run\": \"shell command to run it from the folder with the file\", "
    "\"risky\": true/false (true if it deletes files, changes system settings, or downloads a lot), "
    "\"note\": \"one short line in Roman Urdu: what it does\"}. Keep programs small, print clear output, "
    "never need keyboard input, and finish within 60 seconds. TASK: ")


def _json_from(text):
    s = text.find("{")
    e = text.rfind("}")
    if s < 0 or e <= s:
        raise ValueError("Claude ne JSON nahi diya")
    return json.loads(text[s:e + 1])


class AppPart55:

    # ================================================================ offline mode
    def is_online(self):
        if not ANDROID:
            return True
        try:
            PA = autoclass("org.kivy.android.PythonActivity")
            NC = autoclass("android.net.NetworkCapabilities")
            cm = PA.mActivity.getSystemService("connectivity")
            net = cm.getActiveNetwork()
            if net is None:
                return False
            caps = cm.getNetworkCapabilities(net)
            return caps is not None and caps.hasCapability(NC.NET_CAPABILITY_INTERNET) and \
                caps.hasCapability(NC.NET_CAPABILITY_VALIDATED)
        except Exception:
            return True

    def on_start(self):
        try:
            r = super().on_start()
        except Exception:
            r = None
        self._p55_offline = not self.is_online()
        Clock.schedule_interval(lambda dt: self._p55_check(), 8)
        return r

    def _p55_check(self):
        now_off = not self.is_online()
        was_off = getattr(self, "_p55_offline", False)
        if now_off == was_off:
            return
        self._p55_offline = now_off
        if now_off:
            try:
                self._p31_stop()
            except Exception:
                pass
            self.say("Internet band hai - offline mode. Phone mein jo save hai woh sab chalega.")
        else:
            self._p31_failed = False
            self._p31_errs = 0
            self.say("Internet wapas aa gaya.")
        try:
            self.mic_state_lbl.text = "OFFLINE" if now_off else "LISTENING"
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self.restart_listening(), 1.0)

    def _p31_wanted(self):
        if getattr(self, "_p55_offline", False):
            return False
        return super()._p31_wanted()

    def start_listening(self):
        if getattr(self, "_p55_offline", False):
            # skip Live and the Gemini ear (both need internet): plain phone mic
            try:
                from affi_part29 import AppPart29
                return super(AppPart29, self).start_listening()
            except Exception:
                pass
        return super().start_listening()

    def ask_ai(self, text, force_kind=None, source="main"):
        if getattr(self, "_p55_offline", False) and not self.is_online():
            self.say("Internet band hai, is sawal ke liye internet chahiye. Offline mein: yaad, reminders, "
                     "waqt, battery, calculator, apps, settings aur screen wale kaam chal rahe hain.")
            return None
        return super().ask_ai(text, force_kind, source)

    # ================================================================ code agent
    def _p55_owner(self):
        try:
            return bool(self.is_owner())
        except Exception:
            return False

    def _p55_start(self, task):
        if not self.settings.get("claude_pass"):
            self.say("Pehle 'claude kholo' bol kar Claude ka password daal dein.")
            return
        if getattr(self, "_p55_busy", False):
            self.say("Pichla kaam abhi chal raha hai.")
            return
        self._p55_busy = True
        self.say("Theek hai, Claude se code banwa rahi hoon...")
        self._p55_job = {"task": task, "try": 0, "history": []}
        self._p55_ask_claude(AGENT_RULES + task)

    def _p55_ask_claude(self, prompt):
        job = self._p55_job

        def run():
            try:
                msgs = job["history"] + [{"role": "user", "content": prompt}]
                txt = self.ask_claude_text(prompt, messages=msgs)
                job["history"] = (msgs + [{"role": "assistant", "content": txt}])[-6:]
                plan = _json_from(txt)
                err = None
            except Exception as e:
                plan, err = None, str(e)[:150]
            Clock.schedule_once(lambda dt: self._p55_got(plan, err))
        threading.Thread(target=run, daemon=True).start()

    def _p55_got(self, plan, err):
        if err or not plan:
            self._p55_busy = False
            return self.say("Code nahi ban saka: %s" % err)
        code = str(plan.get("code", ""))
        run = str(plan.get("run", "")).strip()
        name = re.sub(r"[^A-Za-z0-9_.-]", "_", str(plan.get("filename") or "shutup_job.txt"))[:40]
        plan["filename"] = name
        self._p55_job["plan"] = plan
        risky = bool(plan.get("risky")) or bool(RISKY_RE.search(run)) or bool(RISKY_RE.search(code))
        note = str(plan.get("note", "")).strip()
        try:
            self.show_text("Claude ka code: " + name, "%s\n\nRun: %s\n\n%s" % (note, run, code), copy=True)
        except Exception:
            pass
        if risky and self._p55_job["try"] == 0:
            self._p55_pending = time.time() + 90
            self.say("%s. Is mein files mitana, system badalna ya zyada download ho sakta hai. Chalaun? "
                     "'haan' ya 'nahi' bolein." % (note or "Code tayyar hai"))
            return
        self._p55_run()

    def _p55_run(self):
        job = self._p55_job
        plan = job["plan"]
        name = plan["filename"]
        b64 = base64.b64encode(str(plan.get("code", "")).encode("utf-8")).decode("ascii")
        pk = [re.sub(r"[^a-z0-9.+-]", "", str(p).lower()) for p in (plan.get("packages") or [])][:5]
        pk = [p for p in pk if p]
        lines = ["mkdir -p $HOME/shutup_code && cd $HOME/shutup_code",
                 "echo '%s' | base64 -d > %s" % (b64, name),
                 "echo '== %s save ho gaya =='" % name]
        if pk:
            lines.append("for p in %s; do command -v $p >/dev/null 2>&1 || pkg install -y $p; done"
                         % " ".join(pk))
        lang = str(plan.get("lang", "")).lower()
        run = str(plan.get("run", "")).strip()
        if lang == "html" and not run:
            run = "echo 'HTML file: '$HOME/shutup_code/%s" % name
        if run:
            lines.append("echo '== chal raha hai: %s =='" % run.replace("'", ""))
            lines.append("timeout 120 " + run if not run.startswith("timeout") else run)
        cmd = "\n".join(lines)
        job["try"] += 1
        self.termux_bg(cmd, self._p55_done, 300, False)
        try:
            Clock.schedule_once(lambda dt: self.termux_live(), 0.5)
        except Exception:
            pass

    def _p55_done(self, out, ok):
        job = getattr(self, "_p55_job", None) or {}
        out = str(out or "")
        if ok:
            self._p55_busy = False
            tail = out.strip().splitlines()[-4:]
            self.say("Ho gaya. Natija: " + " ".join(tail)[:250])
            try:
                self._p28_add("a", "[Code agent] %s - ok" % job.get("task", "")[:200])
            except Exception:
                pass
            return
        if job.get("try", 0) >= 3:
            self._p55_busy = False
            self.say("3 dafa koshish ki, phir bhi error aa raha hai. Output screen par hai.")
            return
        self.say("Error aaya, Claude se theek karwa rahi hoon...")
        self._p55_ask_claude("It failed. Output/error:\n%s\nFix it. Reply with the same JSON format only." % out[-3000:])

    # ================================================================ commands
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        raw = (original or text or "").strip()
        if getattr(self, "_p55_pending", 0) and time.time() < self._p55_pending:
            if t in YES:
                self._p55_pending = 0
                self.say("Chala rahi hoon.")
                self._p55_run()
                return None
            if t in NO:
                self._p55_pending = 0
                self._p55_busy = False
                self.say("Theek hai, nahi chalaya.")
                return None
        if self._p55_owner():
            m = re.match(r"^(?:claude se\s+)?(?:ek\s+)?(?:(?:java ?script|python|bash|node|shell)\s+)?"
                         r"(?:code|script|program)\s+(?:likho|banao|likh do|bana do)\s+(.+)$", t) or \
                re.match(r"^(?:claude se\s+)?(?:ek\s+)?((?:java ?script|python|bash|node|shell)\s+.+?)\s+"
                         r"(?:likho|banao|likh do|bana do)(?:\s+aur\s+.*)?$", t) or \
                re.match(r"^(?:termux mein|termux me|termux par)\s+(.+?)\s+(?:karo|chalao|run karo|install karo|kar do|"
                         r"install karke chalao)$", t) or \
                re.match(r"^(.+?)\s+(?:ka|ki)\s+(?:code|script|program)\s+(?:likho|banao)(?:\s+aur\s+.*)?$", t)
            if m:
                task = raw if len(raw) > len(m.group(1)) else m.group(1)
                self._p55_start(task)
                return None
        return super().run_command(text, original)
