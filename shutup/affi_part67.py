# AFFI part 67 - "always on" ear:
#   * noise filter / noise gate OFF for everyone (old setting ignored)
#   * earbuds / hands-free mic is used when connected (phone mic otherwise)
#   * she greets by herself when the call starts (done inside AffiLive.java)
#   * she starts talking herself when it is quiet for a while ("chup band" / "chup raho")
#   * never sleeps in call mode, answers fast
from affi_base import *  # noqa
from kivy.clock import Clock

try:   # more Hindi-letter app names (Gemini often writes his Urdu in Hindi letters)
    import affi_part26 as _p26
    _p26.URDU_APPS.update({
        "टर्मक्स": "termux", "टरमक्स": "termux", "मैप्स": "maps", "मैप": "maps", "मैप्स": "maps",
        "गूगल मैप्स": "maps", "जीमेल": "gmail", "गूगल": "google", "टिक टॉक": "tiktok",
        "टिकटॉक": "tiktok", "स्नैपचैट": "snapchat", "टेलीग्राम": "telegram", "मैसेंजर": "messenger",
        "मैसेज": "messages", "मैसेजेस": "messages", "फोन": "phone", "फ़ोन": "phone",
        "कैलकुलेटर": "calculator", "घड़ी": "clock", "अलार्म": "clock", "प्ले स्टोर": "play store",
        "स्पॉटिफाई": "spotify", "नेटफ्लिक्स": "netflix", "कैलेंडर": "calendar", "फाइल्स": "files",
        "फ़ाइल्स": "files", "चैटजीपीटी": "chatgpt", "चैट जीपीटी": "chatgpt", "क्लॉड": "claude",
        "सेटिंग्स": "settings", "कैमरे": "camera", "व्हाट्सऐप": "whatsapp", "वॉट्सऐप": "whatsapp",
        "इंस्टा": "instagram", "यूट्यूब म्यूजिक": "youtube music", "ब्रेव": "brave",
        "ब्रू": "brave", "ब्रेव ब्राउज़र": "brave", "ब्रीव": "brave", "बरेव": "brave",
    })
    _p26.OPEN_WORDS = tuple(_p26.OPEN_WORDS) + ("opan", "kholen", "kholein", "खोलें", "खोल", "खोलिए")
except Exception:
    pass


class AppPart67:

    def on_start(self):
        r = None
        try:
            r = super().on_start()
        except AttributeError:
            pass
        try:
            self.settings["noise_gate"] = False
            self.save_settings()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._p67_perm(), 4)
        return r

    def _p67_perm(self):
        if not ANDROID:
            return
        try:
            from android.permissions import request_permissions, check_permission
            p = "android.permission.BLUETOOTH_CONNECT"
            if not check_permission(p):
                request_permissions([p])
        except Exception:
            pass

    # noise gate can never come back on
    def _p39_gate(self, on):
        try:
            return super()._p39_gate(False)
        except Exception:
            return None

    # the old Python greeting is replaced by the one in AffiLive (no double hello)
    def _p64_greet(self):
        return None

    def _p31_open(self):
        L = self._live()
        if L is not None:
            try:
                L.setGate(False)
                L.setChatty(bool(self.settings.get("chatty", True)))
            except Exception:
                pass
        return super()._p31_open()

    def _p31_poll(self):
        L = self._live()
        try:
            if L is not None and self.settings.get("call_mode", True):
                L.keepAwake()                       # call mode: 24 hours awake
        except Exception:
            pass
        r = super()._p31_poll()
        # app opening / search / reading is done by AffiLive.java itself now (works in background)
        try:
            if L is not None:
                m = str(L.micName())
                name = {"earbuds": "Earbuds mic", "handsfree": "Hands-free mic"}.get(m, "Phone mic")
                if getattr(self, "_p67_mic", "") != name:
                    self._p67_mic = name
                    self.mic_state_lbl.text = "Live - %s - sun rahi hoon" % name
                    self._p67_top_mic(m)
                t = self.heard_lbl.text or ""
                if t.startswith("Suna (Live): "):
                    self.heard_lbl.text = t[len("Suna (Live): "):]
                elif t.startswith("Suna (Live):"):
                    self.heard_lbl.text = t[len("Suna (Live):"):].lstrip()
        except Exception:
            pass
        return r

    # Live heard "X open karo / kholo": open it right here ourselves, don't wait for Gemini's tool
    def _p67_direct_open(self):
        try:
            import re as _re
            from affi_part26 import OPEN_WORDS, clean_app_name
            h = str(getattr(self, "_p31_heard", "") or "")
            if not h.strip():
                return
            # only the last sentence that has the open word in it
            parts = [x for x in _re.split(r"[.!?\u061f\u06d4]+", h.lower()) if x.strip()]
            seg = ""
            for x in reversed(parts):
                if any(w in x for w in OPEN_WORDS):
                    seg = x
                    break
            t = " " + " ".join(_re.sub(r"[,\u060c]", " ", seg).split()) + " "
            hit = None
            for w in OPEN_WORDS:
                i = t.rfind(" " + w + " ")
                if i >= 0:
                    hit = t[:i + len(w) + 2]
                    break
            if not hit:
                return
            # the last few words before "open/kholo" are the app name
            words = hit.split()
            name = clean_app_name(" ".join(words[-6:]))
            if not name:
                return
            # same request still growing in the same utterance: already done
            if name == getattr(self, "_p67_last", "") and h.startswith(getattr(self, "_p67_h0", "\x00")):
                return
            self._p67_last, self._p67_h0 = name, h
            if self._p67_open_fuzzy(name):
                try:
                    self._live().nudge("(System: the app '%s' was opened for him just now. "
                                          "Just say in a few words that it is open.)" % name)
                except Exception:
                    pass
        except Exception as e:
            write_crash("p67 open: %s" % e)

    # ---------- Gemini Live models: newest first; if one fails, the next one is tried ----------
    def _p67_list(self, key):
        import json as _json
        import re as _re
        import urllib.request as _u
        try:
            from affi_part31 import _ctx
            ctx = _ctx()
        except Exception:
            ctx = None
        url = "https://generativelanguage.googleapis.com/v1beta/models?pageSize=300&key=" + key
        with _u.urlopen(url, timeout=15, context=ctx) as r:
            data = _json.loads(r.read().decode("utf-8"))
        names = [m["name"] for m in data.get("models", [])
                 if "bidiGenerateContent" in (m.get("supportedGenerationMethods") or [])]

        def ver(n):
            m = _re.search(r"(\d+(?:\.\d+)?)", n.split("/")[-1])
            return float(m.group(1)) if m else 0.0

        def rank(n):
            l = n.lower()
            return (("native-audio" in l) * 4 + ("live" in l) * 2 + ("flash" in l)
                    - ("exp" in l), ver(l), l)
        return sorted(names, key=rank, reverse=True)

    def _p31_model(self, key):
        import time as _t
        try:
            if self.settings.get("live_model_fixed"):
                return self.settings["live_model_fixed"]
            lst = self.settings.get("live_models")
            if not lst or _t.time() - self.settings.get("live_models_at", 0) > 86400:
                lst = self._p67_list(key)[:6]            # up to 6 Live versions
                self.settings["live_models"] = lst
                self.settings["live_models_at"] = _t.time()
                self.settings["live_model_i"] = 0
                self.save_settings()
            if lst:
                m = lst[int(self.settings.get("live_model_i", 0)) % len(lst)]
                self.settings["live_model"] = m
                return m
        except Exception as e:
            write_crash("p67 models: %s" % e)
        return super()._p31_model(key)

    def _p31_fail(self, err):
        try:
            lst = self.settings.get("live_models") or []
            self._p67_tries = getattr(self, "_p67_tries", 0) + 1
            if lst and self._p67_tries < len(lst) and not self.settings.get("live_model_fixed"):
                self.settings["live_model_i"] = (int(self.settings.get("live_model_i", 0)) + 1) % len(lst)
                self.save_settings()
                self._p31_errs = 0                       # try the next model, not the old way
        except Exception:
            pass
        return super()._p31_fail(err)

    def _p67_next_model(self):
        lst = self.settings.get("live_models") or []
        if not lst:
            self.say("Abhi model list nahi mili - mic band kar ke on karein.")
            return
        self.settings.pop("live_model_fixed", None)
        i = (int(self.settings.get("live_model_i", 0)) + 1) % len(lst)
        self.settings["live_model_i"] = i
        self.save_settings()
        self._p31_stop()
        self._p31_failed = False
        try:
            self.heard_lbl.text = "Model: %s (%d/%d)" % (lst[i].split("/")[-1], i + 1, len(lst))
        except Exception:
            pass
        from kivy.clock import Clock as _C
        _C.schedule_once(lambda dt: self.restart_listening(), 0.5)

    # "brew"/"breve" -> Brave, "kroom" -> Chrome: match by sound (consonants), Hindi letters too
    def _p67_open_fuzzy(self, name):
        try:
            if self.open_any_app(name):
                return True
        except Exception:
            pass
        import difflib as _dl
        import re as _re
        rn = roman_urdu(name)
        if rn != name:
            try:
                if self.open_any_app(rn):
                    return True
            except Exception:
                pass

        def key(x):
            x = _re.sub(r"[^a-z]", "", (x or "").lower())
            x = x.replace("ph", "f").replace("ck", "k").replace("q", "k").replace("c", "k")
            x = x.replace("w", "v").replace("z", "j").replace("x", "ks")
            if not x:
                return ""
            return x[0] + _re.sub(r"[aeiouyh]", "", x[1:])
        want = key(rn)
        if len(want) < 2:
            return False
        try:
            if not self.app_list:
                self.app_list = self.load_apps()
            best, score = None, 0.0
            for label, pkg in (self.app_list or {}).items():
                k = key(label)
                if not k:
                    continue
                sc = 1.0 if k == want else _dl.SequenceMatcher(None, want, k).ratio()
                if k.startswith(want) and len(want) >= 3:
                    sc = max(sc, 0.9)
                if sc > score:
                    best, score = (label, pkg), sc
            if best and score >= 0.8:
                self.open_app(best[0], best[1])
                return True
        except Exception as e:
            write_crash("p67 fuzzy: %s" % e)
        try:
            self._live().nudge("(System: he asked to open '%s' but no such app was found. Tell him "
                               "briefly and ask him to say the app name again.)" % rn)
        except Exception:
            pass
        return False

    def _p31_system(self):
        s = super()._p31_system()
        return s + (" Division of work: YOU listen and talk. The ShutUp app itself opens apps, "
                    "searches Google, reads his screen, and presses Back/Home when he asks - you will then "
                    "get a '(System: ...)' note with the result; just tell him that result in his language. "
                    "Do NOT call phone_action to open apps, search or read the screen, and never say "
                    "something is opened/searched/done unless a System note told you so. For other phone "
                    "jobs (WhatsApp, call, SMS, email, alarm, timer, torch, volume) you may use phone_action. "
                    "EVERYTHING ELSE he asks to be done on the phone or on the screen: call do_on_screen at once. "
                    "Never go silent: after every System note or tool result, speak.")

    # small mic sign up in the title (under "ShutUp"), instead of in the text line
    def _p67_top_mic(self, m):
        try:
            from kivy.uix.label import Label
            lb = getattr(self, "_p67_title", None)
            if lb is None:
                for w in self.root.walk():
                    if isinstance(w, Label) and ">_ AI ASSISTANT" in (w.text or ""):
                        lb = w
                        break
                self._p67_title = lb
                self._p67_title0 = lb.text if lb is not None else ""
            if lb is None:
                return
            tag = {"earbuds": "  [BT EARBUDS]", "handsfree": "  [HANDSFREE]"}.get(m, "")
            lb.text = self._p67_title0.replace(">_ AI ASSISTANT", ">_ AI ASSISTANT" + tag)
        except Exception:
            pass

    # facts she saved while another app was open (AffiLive.java writes files/live_memory.txt)
    def _p67_pull_memories(self):
        import os as _os
        try:
            path = None
            try:
                D = autoclass("org.affi.access.AffiDo")
                if D.app is not None:
                    path = _os.path.join(str(D.app.getFilesDir().getAbsolutePath()), "live_memory.txt")
            except Exception:
                pass
            if not path or not _os.path.exists(path):
                path = _os.path.join(self.user_data_dir, "live_memory.txt")
            if not _os.path.exists(path):
                return
            with open(path, encoding="utf-8") as f:
                lines = [x.strip() for x in f.read().splitlines() if x.strip()]
            _os.remove(path)
            mem = list(getattr(self, "memories", []) or [])
            for x in lines:
                if x not in mem:
                    mem.append(x)
            self.memories = mem[-80:]
            self.save_json("affi_memory.json", self.memories)
        except Exception as e:
            write_crash("p67 mem: %s" % e)

    def _p67_show_memories(self):
        self._p67_pull_memories()
        mem = list(getattr(self, "memories", []) or [])
        log = list(getattr(self, "_p28_log", None) or self.load_json("affi_log.json", []) or [])
        lines = []
        if mem:
            lines.append("Yaad hai (%d):" % len(mem))
            lines += ["- " + roman_urdu(str(x)) for x in mem[-20:]]
        else:
            lines.append("Abhi koi khaas baat save nahi. Kahein: 'yaad rakho ...'")
        talk = [x for x in log if isinstance(x, dict)][-12:]
        if talk:
            lines.append("")
            lines.append("Pichli baatein:")
            for x in talk:
                who = "Aap" if x.get("w") == "u" else "ShutUp"
                lines.append("%s: %s" % (who, roman_urdu(str(x.get("x", "")))[:120]))
        try:
            self.heard_lbl.text = "\n".join(lines)
        except Exception:
            pass
        try:
            from kivy.uix.popup import Popup
            from kivy.uix.label import Label
            from kivy.uix.scrollview import ScrollView
            lb = Label(text="\n".join(lines), size_hint_y=None, halign="left", valign="top",
                       text_size=(dp(300), None), font_size=dp(14))
            lb.bind(texture_size=lambda w, ts: setattr(w, "height", ts[1]))
            sv = ScrollView()
            sv.add_widget(lb)
            Popup(title="Memories", content=sv, size_hint=(0.92, 0.8)).open()
        except Exception as e:
            write_crash("p67 mem popup: %s" % e)

    def run_command(self, text, original=None):
        t0 = " ".join((original or text or "").lower().strip(" .!?").split())
        if t0 in ("kya yaad hai", "tumhe kya yaad hai", "what do you remember", "memory", "memories",
                  "yaad dikhao", "meri baatein"):
            self._p67_show_memories()
            return None
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t in ("model badlo", "model change", "next model", "dusra model", "doosra model"):
            self._p67_next_model()
            return None
        if t in ("model kaunsa hai", "kaunsa model", "which model", "model batao"):
            lst = self.settings.get("live_models") or []
            cur = str(self.settings.get("live_model", "?")).split("/")[-1]
            self.heard_lbl.text = "Model: %s\nList: %s" % (cur, ", ".join(x.split("/")[-1] for x in lst))
            return None
        if t in ("screen nazar band", "screen watch band", "screen dekhna band"):
            try:
                self._live().setWatch(False)
            except Exception:
                pass
            self.say("Theek hai, screen pe nazar band.")
            return None
        if t in ("screen nazar on", "screen watch on", "screen dekhti raho"):
            try:
                self._live().setWatch(True)
            except Exception:
                pass
            self.say("Theek hai, screen pe nazar rakhungi.")
            return None
        if t in ("chup band", "khud bolo", "chatty on"):
            self.settings["chatty"] = True
            self.save_settings()
            try:
                self._live().setChatty(True)
            except Exception:
                pass
            self.say("Theek hai, chup hone par main khud baat karungi.")
            return None
        if t in ("chup raho", "khud mat bolo", "chatty off"):
            self.settings["chatty"] = False
            self.save_settings()
            try:
                self._live().setChatty(False)
            except Exception:
                pass
            self.say("Theek hai, sirf jab aap bolenge tab bolungi.")
            return None
        return super().run_command(text, original)


# ---------- Hindi (Devanagari) letters -> Roman Urdu, for the "Suna" line ----------
_DV_CONS = {
    "क": "k", "ख": "kh", "ग": "g", "घ": "gh", "ङ": "n", "च": "ch", "छ": "chh", "ज": "j",
    "झ": "jh", "ञ": "n", "ट": "t", "ठ": "th", "ड": "d", "ढ": "dh", "ण": "n", "त": "t",
    "थ": "th", "द": "d", "ध": "dh", "न": "n", "प": "p", "फ": "f", "ब": "b", "भ": "bh",
    "म": "m", "य": "y", "र": "r", "ल": "l", "व": "w", "श": "sh", "ष": "sh", "स": "s",
    "ह": "h", "क़": "q", "ख़": "kh", "ग़": "gh", "ज़": "z", "फ़": "f", "ड़": "r", "ढ़": "rh",
}
_DV_VOW = {"अ": "a", "आ": "aa", "इ": "i", "ई": "ee", "उ": "u", "ऊ": "oo", "ए": "e", "ऐ": "ai",
           "ओ": "o", "औ": "au", "ऋ": "ri", "ऑ": "o"}
_DV_SIGN = {"ा": "a", "ि": "i", "ी": "i", "ु": "u", "ू": "u", "े": "e", "ै": "ai", "ो": "o",
            "ौ": "au", "ृ": "ri", "ॉ": "o"}
_DV_NUKTA = "\u093c"
_DV_HALANT = "\u094d"


def roman_urdu(text):
    """Turns Hindi letters into Roman Urdu; other text stays as it is."""
    if not text or not any("\u0900" <= c <= "\u097f" for c in text):
        return text
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if i + 1 < n and text[i + 1] == _DV_NUKTA and (c + _DV_NUKTA) in _DV_CONS:
            c = c + _DV_NUKTA
            i += 1
        if c in _DV_CONS:
            out.append(_DV_CONS[c])
            nxt = text[i + 1] if i + 1 < n else ""
            if nxt in _DV_SIGN:
                out.append(_DV_SIGN[nxt])
                i += 1
            elif nxt == _DV_HALANT:
                i += 1
            elif nxt and ("\u0900" <= nxt <= "\u097f") and nxt not in "ंँः":
                out.append("a")                    # inside a word: short a
            # end of word: no extra 'a' (kar, nahin)
        elif c in _DV_VOW:
            out.append(_DV_VOW[c])
        elif c in "ंँ":
            out.append("n")
        elif c == "ः":
            out.append("h")
        elif c in "।॥":
            out.append(".")
        elif "\u0966" <= c <= "\u096f":
            out.append(str(ord(c) - 0x966))
        else:
            out.append(c)
        i += 1
    return "".join(out)


_old_poll67 = AppPart67._p31_poll


def _poll_roman(self):
    r = _old_poll67(self)
    try:
        t = self.heard_lbl.text or ""
        rt = roman_urdu(t)
        if rt != t:
            self.heard_lbl.text = rt
    except Exception:
        pass
    return r


AppPart67._p31_poll = _poll_roman

