# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: SHE REMEMBERS THE CONVERSATION
#   Every thing he says and every thing AFFI answers (also quick jobs like
#   "YouTube kholo", tools, timers) is written to a log on the phone
#   (affi_log.json, last 1000 lines). The last 150 lines (about 12000 letters) plus a
#   short running summary of the older talk go to Gemini (and to Claude for the owner)
#   with every question, so both know what was talked about before - even after the
#   app was closed or the phone restarted. Gemini Live gets it when the call starts.
#   "pichli baat" / "kya baat ho rahi thi" -> she tells what you talked about.
#   "baat bhool jao" -> clears this log (saved facts from "yaad rakho" stay).
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import datetime
import json
import os
import time

LOG_FILE = "affi_log.json"
LOG_KEEP = 1000
LOG_SEND = 150
SEND_CHARS = 12000
SUMMARY_FILE = "affi_summary.json"
SUMMARY_EVERY = 80


def _app():
    try:
        return App.get_running_app()
    except Exception:
        return None


def _lines(log, n=LOG_SEND, chars=SEND_CHARS):
    out, size = [], 0
    for e in reversed(log[-n:]):
        t = datetime.datetime.fromtimestamp(e.get("t", 0)).strftime("%d %b %H:%M")
        who = "He" if e.get("w") == "u" else "AFFI"
        ln = "[%s] %s: %s" % (t, who, e.get("x", "")[:300])
        if size + len(ln) > chars:
            break
        out.append(ln)
        size += len(ln)
    return out[::-1]


def summary_text():
    a = _app()
    s = getattr(a, "_p28_sum", None)
    if s is None and a is not None:
        try:
            s = a._p28_sum = a.load_json(SUMMARY_FILE, {}).get("s", "")
        except Exception:
            s = ""
    return s or ""


def recent_talk(n=LOG_SEND, chars=SEND_CHARS):
    a = _app()
    log = getattr(a, "_p28_log", None) or []
    summ = summary_text()
    out = ""
    if summ:
        out += " EARLIER TALK (summary): " + summ
    if log:
        out += (" RECENT CONVERSATION (oldest first, use it to understand what he means "
                "and to continue the same topic; lines marked [Claude] were answered by Claude): "
                + " | ".join(_lines(log, n, chars)))
    return out


def shared_context():
    """Same memory for Claude: saved facts + summary + recent talk (plain text)."""
    a = _app()
    mem = getattr(a, "memories", []) or []
    parts = []
    if mem:
        parts.append("Saved facts about him: " + "; ".join(mem[-60:]))
    rt = recent_talk(100, 9000).strip()
    if rt:
        parts.append(rt)
    return "\n".join(parts)


class _LiveRules(str):
    """ACTION_RULES that also carry the recent conversation every time."""
    def format(self, *a, **kw):
        return str.format(self, *a, **kw) + recent_talk()


def _wrap_rules():
    # done at app start, after every part has added its own rules
    try:
        import affi_part2 as _p2
        if not isinstance(_p2.ACTION_RULES, _LiveRules):
            _p2.ACTION_RULES = _LiveRules(_p2.ACTION_RULES)
    except Exception:
        pass


class AppPart28:

    def on_start(self):
        self._p28_log = self.load_json(LOG_FILE, [])
        _wrap_rules()
        try:
            return super().on_start()
        except Exception:
            pass

    def _p28_add(self, who, text):
        text = " ".join(str(text or "").split())
        if not text:
            return
        log = getattr(self, "_p28_log", None)
        if log is None:
            log = self._p28_log = self.load_json(LOG_FILE, [])
        if log and log[-1].get("w") == who and log[-1].get("x") == text:
            return
        log.append({"t": int(time.time()), "w": who, "x": text[:600]})
        if len(log) > LOG_KEEP:
            del log[:-LOG_KEEP]
        self.save_json(LOG_FILE, log)
        self._p28_new = getattr(self, "_p28_new", 0) + 1
        if self._p28_new >= SUMMARY_EVERY and len(log) > LOG_SEND:
            self._p28_new = 0
            self._p28_summarise()

    def _p28_summarise(self):
        """Folds the talk older than the last LOG_SEND lines into a short summary (background)."""
        if getattr(self, "_p28_busy", False) or not hasattr(self, "ask_gemini_text"):
            return
        log = list(getattr(self, "_p28_log", []))
        old = log[:-LOG_SEND][-400:]
        if not old:
            return
        self._p28_busy = True
        prev = summary_text()

        def run():
            try:
                txt = "\n".join("%s: %s" % ("He" if e.get("w") == "u" else "AFFI", e.get("x", "")[:200]) for e in old)
                s = self.ask_gemini_text(
                    "Update this running summary of my past conversations with my assistant. Keep names, "
                    "plans, decisions, numbers, places and open tasks. Max 1200 characters, Roman Urdu.\n\n"
                    "OLD SUMMARY:\n%s\n\nOLDER TALK:\n%s" % (prev or "(none)", txt[-15000:]))
                s = " ".join((s or "").split())[:1500]
                if s:
                    self._p28_sum = s
                    self.save_json(SUMMARY_FILE, {"s": s, "t": int(time.time())})
            except Exception:
                pass
            self._p28_busy = False
        import threading
        threading.Thread(target=run, daemon=True).start()

    def on_heard(self, text):
        r = super().on_heard(text)
        try:
            if self._is_awake():
                self._p28_add("u", text)
        except Exception:
            self._p28_add("u", text)
        return r

    def say(self, text):
        self._p28_add("a", text)
        return super().say(text)

    def run_command(self, text, original=None):
        raw = (original or text or "")
        t = " ".join(raw.lower().strip(" .!?").split())
        if t in ("baat bhool jao", "baatein bhool jao", "log saaf karo", "clear chat"):
            self._p28_log = []
            self._p28_sum = ""
            self.save_json(LOG_FILE, [])
            self.save_json(SUMMARY_FILE, {})
            self.say("Theek hai, pichli baatein bhool gayi. Yaad rakhi hui cheezein abhi bhi yaad hain.")
            return None
        if t in ("pichli baat", "kya baat ho rahi thi", "pehle kya baat ho rahi thi",
                 "hum kya baat kar rahe the", "پچھلی بات"):
            log = [e for e in getattr(self, "_p28_log", []) if e.get("w") == "u"][-5:]
            if not log:
                self.say("Abhi tak koi pichli baat yaad nahi.")
            else:
                self.say("Aap ne aakhri baar ye baatein ki thin: " +
                         ", ".join(e["x"][:60] for e in log))
            return None
        return super().run_command(text, original)
