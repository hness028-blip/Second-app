# AFFI part 42 - call never drops + Termux show/background mode + last output
#   * Live call: a dropped call comes back by itself (Java reconnects with the same
#     conversation). Python only gives up on a real key/setup error.
#   * Termux:
#       "show karo" / "installation aur output show karo" -> commands run in a visible
#           Termux window (live install), Termux comes to the front
#       "background mein chalao" -> back to silent mode, output comes into AFFI
#       "output dikhao" / "kya hua" -> last outputs screen + short summary spoken
#     Setting: Settings > "Termux: install/output screen par dikhao"
#   * Live tools: termux_run gets show=true/false, new termux_show_output
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import json
import re
import time

try:
    import affi_part31 as _p31
    for _f in _p31.TOOLS[0]["functionDeclarations"]:
        if _f.get("name") == "termux_run":
            _f["parameters"]["properties"]["show"] = {
                "type": "BOOLEAN",
                "description": "true = open Termux and show it live (installs). Use when he "
                               "says show/dikhao."}
    _p31.TOOLS[0]["functionDeclarations"].append({
        "name": "termux_show_output",
        "description": "Show him the last Termux command outputs on screen and read a summary. "
                       "Use for 'output dikhao', 'kya hua', 'result batao'.",
        "parameters": {"type": "OBJECT", "properties": {}}})
except Exception:
    pass

FATAL = ("api key", "api_key", "permission", "http 400", "http 401", "http 403")


class AppPart42:

    def on_start(self):
        # build 168 could switch the fine Live tuning off after its 1007 bug: turn it back on once
        try:
            if not self.settings.get("p42_reset"):
                self.settings["live_adv"] = True
                self.settings.pop("live_model", None)
                self.settings["p42_reset"] = True
                self.save_settings()
        except Exception:
            pass
        try:
            return super().on_start()
        except Exception:
            return None

    # ---------------------------------------------------------- call never drops
    def _p31_fail(self, err):
        e = str(err).lower()
        if self.settings.get("call_mode", True) and not any(k in e for k in FATAL) \
                and getattr(self, "listening_on", False):
            n = getattr(self, "_p42_tries", 0) + 1
            self._p42_tries = n
            if n <= 12:
                self._p31_failed = False
                self._p31_errs = 0
                try:
                    self._p31_stop()
                except Exception:
                    pass
                try:
                    self.mic_state_lbl.text = "Line wapas jor rahi hoon..."
                except Exception:
                    pass
                Clock.schedule_once(lambda dt: self.start_listening(), min(6, 0.8 * n))
                return None
        return super()._p31_fail(err)

    def _p31_begin(self):
        self._p42_tries = 0
        return super()._p31_begin()

    # ---------------------------------------------------------- termux show mode
    def _p42_log(self, cmd, out):
        log = getattr(self, "_tx_log", [])
        log.append((time.strftime("%H:%M"), cmd, out))
        self._tx_log = log[-20:]

    def termux_bg(self, cmd, cb, timeout=600, fallback=True):
        if cmd == "echo affi_ok":                     # the setup check stays silent
            return super().termux_bg(cmd, cb, timeout, fallback)
        if self.settings.get("tx_show", False) and ANDROID:
            try:
                r = self.termux_go(cmd)
            except Exception as e:
                r = "termux error: %s" % e
            self._p42_log(cmd, "(Termux screen par chala - output wahan hai)\n" + r)
            cb("Termux screen par chal raha hai (show mode). Output wahin dikh raha hai.", True)
            return None

        def done(txt, ok):
            self._p42_log(cmd, txt)
            cb(txt, ok)
        return super().termux_bg(cmd, done, timeout, fallback)

    def termux_front(self):
        try:
            Intent_ = autoclass("android.content.Intent")
            act = PythonActivity.mActivity
            it = act.getPackageManager().getLaunchIntentForPackage("com.termux")
            if it is not None:
                it.addFlags(Intent_.FLAG_ACTIVITY_NEW_TASK)
                act.startActivity(it)
                return True
        except Exception:
            pass
        return False

    def last_output(self, speak=True):
        log = getattr(self, "_tx_log", [])
        if not log:
            self.say("Abhi tak koi Termux command nahi chali.")
            return "koi output nahi"
        text = "\n\n".join("[%s] $ %s\n%s" % (t, c[:300], o) for t, c, o in log[-8:])
        self.show_text("Termux output", text[-30000:], copy=True)
        t, c, o = log[-1]
        lines = [l for l in o.strip().splitlines() if l.strip()]
        bad = any(re.search(r"\b(error|failed|not found|denied)\b", l, re.I) for l in lines[-6:])
        summary = ("Aakhri command mein error aaya: " + lines[-1][:120]) if bad and lines else \
            ("Aakhri command theek chali. " + (lines[-1][:120] if lines else ""))
        if speak:
            self.say(summary)
        return summary + "\n" + "\n".join(lines[-15:])

    def _p42_set_show(self, on):
        self.settings["tx_show"] = bool(on)
        self.save_settings()
        if on:
            self.say("Theek hai, ab Termux ki installation aur output screen par dikhega.")
            self.termux_front()
        else:
            self.say("Theek hai, ab commands background mein chalengi, output AFFI mein aayega.")

    # ---------------------------------------------------------- Live tools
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
        if name == "termux_show_output":
            send(self.last_output(speak=False))
            return None
        if name in ("termux_run", "termux") and "show" in a:
            want = bool(a.get("show"))
            old = self.settings.get("tx_show", False)
            self.settings["tx_show"] = want
            try:
                self.termux_bg(str(a.get("cmd", "")), lambda t, ok: send(t), timeout=120)
            finally:
                self.settings["tx_show"] = old
            return None
        return super()._p31_tool(raw)

    # ---------------------------------------------------------- voice commands
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?،").split())
        try:
            if re.search(r"\b(background|peeche|chupke)\b.*\b(chalao|chala|run|karo)\b", t) \
                    and ("termux" in t or "command" in t or "background mein" in t):
                self._p42_set_show(False)
                return None
            show_word = re.search(r"\b(show|dikhao|dikha do|screen par)\b", t)
            if show_word and (re.search(r"\b(install\w*|installation|sab|live)\b", t) or (
                    "termux" in t and not re.search(r"\b(output|result)\b", t))):
                self._p42_set_show(True)
                return None
            if re.search(r"\b(output|result|nateeja)\b.*\b(dikhao|dikha|batao|show)\b", t) \
                    or t in ("kya hua", "kya bana", "output", "last output"):
                self.last_output()
                return None
        except Exception as e:
            self.heard_lbl.text = "> termux show error: " + str(e)[:60]
            return None
        return super().run_command(text, original)
