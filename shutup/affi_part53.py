# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: DAILY ROUTINE TOOLS + CLAUDE & GEMINI TOGETHER (owner)
#   1. REMINDERS (phone's own clock alarm, so they ring even if ShutUp is closed):
#        "5 baje yaad dilana doodh lana", "kal subah 8 baje alarm", "10 minute baad yaad dilana chai",
#        "roz raat 10 baje yaad dilana dawai", "paani reminder", "reminders dikhao", "reminders clear"
#   2. SHOPPING LIST: "shopping mein daalo anday aur doodh", "shopping list", "shopping clear"
#   3. AAJ KA PLAN / SUBAH KI KHABAR
#   4. PHONE DHOONDO (rings loud 30 s; "bas" / "mil gaya" stops)
#   5. SCREEN KA KHULASA
#   6. AAJ KI DUA / QUOTE SUNAO
#   7. DND ON / DND OFF
#   8. OWNER ONLY: Gemini Live gets an "ask_claude" tool; Claude and Gemini work at the same
#      time, the first answer goes back to Live (Gemini's voice), both show on screen.
import datetime
import json
import re
import threading
import time

from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView

ASK_CLAUDE = {
    "name": "ask_claude",
    "description": (
        "Ask Claude (a strong AI helper) and Gemini together; returns the first good answer as "
        "text. Use it for hard work: writing or fixing code, long writing (emails, posts, "
        "letters), plans, deep explanations, or whenever he says 'Claude se poocho' / 'Claude se "
        "karwao'. Then speak a short summary in your own voice; the full answer shows on his screen."),
    "parameters": {"type": "OBJECT", "properties": {
        "question": {"type": "STRING", "description": "the full question / job, with all details"}},
        "required": ["question"]},
}

DUAS = [
    "Rabbana atina fid-dunya hasanah, wa fil-akhirati hasanah, wa qina azaban-nar.",
    "Rabbi zidni ilma - Aye mere Rab, mere ilm mein izafa farma.",
    "Hasbunallahu wa ni'mal wakeel - Allah humein kaafi hai aur woh behtareen kaarsaaz hai.",
    "Rabbi yassir wa la tu'assir - Aye Allah, aasani farma, mushkil na kar.",
    "Allahumma inni as'aluka al-afiyah - Aye Allah, main tujh se afiyat maangta hoon.",
    "La hawla wa la quwwata illa billah.",
    "Rabbish rahli sadri wa yassirli amri.",
]
QUOTES = [
    "Chhote qadam roz uthao, bade kaam khud ho jaate hain.",
    "Jo kaam aaj ho sakta hai, usay kal par mat chhoro.",
    "Mehnat ka phal der se milta hai, magar meetha milta hai.",
    "Har mushkil ke saath aasani hai.",
    "Waqt ki qadar karo, waqt tumhari qadar karega.",
    "Galti se seekhna hi asal kamyabi hai.",
    "Pehle khud par yaqeen karo, phir duniya karegi.",
]

WATER_HOURS = (9, 11, 13, 15, 17, 19, 21)

REMIND_WORDS = re.compile(r"\b(yaad dilana|yaad dila dena|yaad dilao|yaad karwana|remind(?: me)?|reminder|"
                          r"alarm(?: laga do| lagao| set karo)?|jaga dena|utha dena|uthana)\b")


def _parse_time(t):
    """(hour, minute, daily, ok, leftover_text) from a Roman Urdu sentence."""
    now = datetime.datetime.now()
    daily = bool(re.search(r"\b(roz|rozana|har roz|daily|har din|everyday)\b", t))
    m = re.search(r"\b(\d{1,3})\s*(minute|minutes|min|mint|ghante|ghanta|ghanton|hour|hours)\s*"
                  r"(baad|mein|me|bad|after)?\b", t)
    if m:
        n = int(m.group(1))
        mins = n * 60 if m.group(2).startswith(("ghant", "hour")) else n
        at = now + datetime.timedelta(minutes=max(1, mins))
        return at.hour, at.minute, False, True, t[:m.start()] + " " + t[m.end():]
    m = re.search(r"\b(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm|baje|bajay|bje)?\b", t)
    if not m or not (m.group(3) or m.group(2)):
        return 0, 0, daily, False, t
    h, mi = int(m.group(1)), int(m.group(2) or 0)
    if h > 23 or mi > 59:
        return 0, 0, daily, False, t
    if re.search(r"\b(saarhe|sarhe|saade)\b", t):
        mi = 30
    part = (m.group(3) or "").lower()
    if h <= 12:
        if part == "pm" or re.search(r"\b(sham|shaam|evening)\b", t):
            h = h % 12 + 12
        elif re.search(r"\b(raat|night)\b", t):
            h = h % 12 + 12 if h >= 6 else h % 12
        elif re.search(r"\b(dopahar|dopehar)\b", t):
            h = 12 if h == 12 else h % 12 + 12
        elif part == "am" or re.search(r"\b(subah|subha|morning|savere)\b", t):
            h = h % 12
        elif h <= 6:
            h += 12
    return h % 24, mi, daily, True, t[:m.start()] + " " + t[m.end():]


def _clean_label(rest):
    rest = REMIND_WORDS.sub(" ", rest)
    rest = re.sub(r"\b(kal|aaj|parson|subah|subha|sham|shaam|raat|dopahar|dopehar|roz|rozana|har|din|daily|"
                  r"ko|ke|ki|baje|bje|saarhe|sarhe|saade|mujhe|mujhko|please|plz|zara|ka|ek|morning|"
                  r"evening|night|everyday|set|karo|kar|do|dena|am|pm)\b", " ", rest)
    rest = " ".join(rest.split()).strip(" ,.-:")
    return rest[:60] or "ShutUp reminder"


class AppPart53:

    # =========================================================== reminders
    def _p53_alarm(self, h, m, label, daily=False):
        if ANDROID:
            try:
                Intent = autoclass("android.content.Intent")
                AlarmClock = autoclass("android.provider.AlarmClock")
                ArrayList = autoclass("java.util.ArrayList")
                Integer = autoclass("java.lang.Integer")
                String = autoclass("java.lang.String")
                PA = autoclass("org.kivy.android.PythonActivity")
                it = Intent(AlarmClock.ACTION_SET_ALARM)
                it.putExtra(AlarmClock.EXTRA_HOUR, int(h))
                it.putExtra(AlarmClock.EXTRA_MINUTES, int(m))
                it.putExtra(AlarmClock.EXTRA_MESSAGE, String(label))
                it.putExtra(AlarmClock.EXTRA_SKIP_UI, True)
                if daily:
                    days = ArrayList()
                    for d in range(1, 8):
                        days.add(Integer(d))
                    it.putIntegerArrayListExtra(AlarmClock.EXTRA_DAYS, days)
                it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                PA.mActivity.startActivity(it)
                return True
            except Exception as e:
                write_crash("p53 alarm: %s" % e)
        try:
            self.set_alarm(int(h), int(m), label)
            return True
        except Exception:
            return False

    def _p53_dismiss(self, label):
        if not ANDROID:
            return
        try:
            Intent = autoclass("android.content.Intent")
            AlarmClock = autoclass("android.provider.AlarmClock")
            String = autoclass("java.lang.String")
            PA = autoclass("org.kivy.android.PythonActivity")
            it = Intent(AlarmClock.ACTION_DISMISS_ALARM)
            it.putExtra(AlarmClock.EXTRA_ALARM_SEARCH_MODE, String(AlarmClock.ALARM_SEARCH_MODE_LABEL))
            it.putExtra(AlarmClock.EXTRA_MESSAGE, String(label))
            it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            PA.mActivity.startActivity(it)
        except Exception:
            pass

    def _p53_list(self):
        return self.load_json("affi_reminders.json", [])

    def _p53_add(self, h, m, label, daily):
        items = [x for x in self._p53_list()
                 if not (x.get("h") == h and x.get("m") == m and x.get("label") == label)]
        items.append({"h": h, "m": m, "label": label, "daily": daily, "at": time.time()})
        self.save_json("affi_reminders.json", items[-60:])

    def _p53_today(self):
        out = [x for x in self._p53_list() if x.get("daily") or time.time() - x.get("at", 0) < 86400]
        out.sort(key=lambda x: (x["h"], x["m"]))
        return out

    def _p53_fmt(self, x):
        h, m = x["h"], x["m"]
        ap = "subah" if 4 <= h < 12 else ("dopahar" if 12 <= h < 16 else ("sham" if 16 <= h < 19 else "raat"))
        return "%d:%02d %s - %s%s" % ((h % 12) or 12, m, ap, x["label"], "  (roz)" if x.get("daily") else "")

    def _p53_screen(self):
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="", auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("Reminders", 20, TEXT, bold=True, halign="center"))
        box.add_widget(head)
        lst = BoxLayout(orientation="vertical", size_hint_y=None, spacing=dp(6))
        lst.bind(minimum_height=lst.setter("height"))
        items = sorted(self._p53_list(), key=lambda x: (x["h"], x["m"]))
        if not items:
            lst.add_widget(make_label("Koi reminder nahi. Kahein: '5 baje yaad dilana doodh lana'",
                                      14, MUTED, height=60))
        for x in items:
            r = BoxLayout(size_hint_y=None, height=dp(54), spacing=dp(6))
            r.add_widget(make_label(self._p53_fmt(x), 14, TEXT))
            b = PillButton("Delete", size_hint_x=None, width=dp(86))

            def rm(w, x=x):
                left = [y for y in self._p53_list()
                        if not (y["h"] == x["h"] and y["m"] == x["m"] and y["label"] == x["label"])]
                self.save_json("affi_reminders.json", left)
                self._p53_dismiss(x["label"])
                sheet.dismiss()
                self._p53_screen()
            b.bind(on_release=rm)
            r.add_widget(b)
            lst.add_widget(r)
        sv = ScrollView(do_scroll_x=False)
        sv.add_widget(lst)
        box.add_widget(sv)
        box.add_widget(make_label("Delete par clock app khul sakti hai - wahan bhi alarm band kar dein.",
                                  12, MUTED, height=30))
        sheet.add_widget(box)
        sheet.open()

    # =========================================================== briefing
    def _p53_battery(self):
        if not ANDROID:
            return ""
        try:
            PA = autoclass("org.kivy.android.PythonActivity")
            BM = autoclass("android.os.BatteryManager")
            bm = PA.mActivity.getSystemService("batterymanager")
            return "%d%%" % bm.getIntProperty(BM.BATTERY_PROPERTY_CAPACITY)
        except Exception:
            return ""

    def _p53_plan(self):
        now = datetime.datetime.now()
        days = ["Peer", "Mangal", "Budh", "Jumeraat", "Jumma", "Hafta", "Itwaar"]
        lines = ["%s, %s" % (days[now.weekday()], now.strftime("%d %b %Y")),
                 "Waqt: %s" % now.strftime("%I:%M %p")]
        bat = self._p53_battery()
        if bat:
            lines.append("Battery: " + bat)
        rem = self._p53_today()
        lines += ["", "Reminders (%d):" % len(rem)]
        lines += ["  - " + self._p53_fmt(x) for x in rem] or ["  - koi nahi"]
        try:
            todo = self._todo_load()
        except Exception:
            todo = []
        lines.append("Kaam / to-do (%d):" % len(todo))
        lines += ["  - %s" % x for x in todo[:10]] or ["  - koi nahi"]
        shop = self.load_json("affi_shopping.json", [])
        if shop:
            lines.append("Shopping (%d): %s" % (len(shop), ", ".join(shop[:12])))
        lines += ["", "Aaj ki baat: " + QUOTES[now.toordinal() % len(QUOTES)]]
        spoken = "Aaj %s hai. Aap ke %d reminder aur %d kaam hain." % (days[now.weekday()], len(rem), len(todo))
        if rem:
            spoken += " Pehla: %s." % self._p53_fmt(rem[0]).replace("  (roz)", "")
        self.show_text("Aaj ka plan", "\n".join(lines), copy=True)
        self.say(spoken)

    # =========================================================== find phone
    def _p53_ring(self):
        if not ANDROID:
            return self.say("Ye sirf phone par chalta hai.")
        try:
            PA = autoclass("org.kivy.android.PythonActivity")
            RM = autoclass("android.media.RingtoneManager")
            AM = autoclass("android.media.AudioManager")
            ctx = PA.mActivity
            am = ctx.getSystemService("audio")
            for s in (AM.STREAM_ALARM, AM.STREAM_RING, AM.STREAM_MUSIC):
                try:
                    am.setStreamVolume(s, am.getStreamMaxVolume(s), 0)
                except Exception:
                    pass
            uri = RM.getDefaultUri(RM.TYPE_ALARM) or RM.getDefaultUri(RM.TYPE_RINGTONE)
            self._p53_tone = RM.getRingtone(ctx, uri)
            self._p53_tone.play()
            Clock.schedule_once(lambda dt: self._p53_stop_ring(), 30)
            try:
                self.heard_lbl.text = "> Phone baj raha hai - 'bas' ya 'mil gaya' bolein"
            except Exception:
                pass
        except Exception as e:
            self.say("Ring nahi ho saka: " + str(e)[:60])

    def _p53_stop_ring(self):
        t = getattr(self, "_p53_tone", None)
        if t is None:
            return False
        try:
            t.stop()
        except Exception:
            pass
        self._p53_tone = None
        return True

    # =========================================================== DND
    def _p53_dnd(self, on):
        if not ANDROID:
            return
        try:
            PA = autoclass("org.kivy.android.PythonActivity")
            NM = autoclass("android.app.NotificationManager")
            ctx = PA.mActivity
            nm = ctx.getSystemService("notification")
            if not nm.isNotificationPolicyAccessGranted():
                Intent = autoclass("android.content.Intent")
                it = Intent("android.settings.NOTIFICATION_POLICY_ACCESS_SETTINGS")
                it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                ctx.startActivity(it)
                return self.say("Pehle ShutUp ko 'Do Not Disturb access' de dein, phir dobara bolein.")
            nm.setInterruptionFilter(NM.INTERRUPTION_FILTER_PRIORITY if on else NM.INTERRUPTION_FILTER_ALL)
            self.say("Do not disturb on." if on else "Do not disturb band.")
        except Exception as e:
            self.say("DND nahi hua: " + str(e)[:60])

    # =========================================================== AI helpers
    def ask_gemini_text(self, question, system=None):
        sysm = system or ("You are a helpful assistant for Aftab. Answer clearly. Reply in the language "
                          "he writes in (Roman Urdu/Hindi if he writes that). Code in English.")
        contents = [{"role": "user", "parts": [{"text": question}]}]
        key = ""
        try:
            key = self._voice_key() or ""
        except Exception:
            pass
        return self._call_gemini(key, sysm, contents, max_wait=60, fast=False)

    def _p53_memory(self, question):
        """Claude gets the same memory as Gemini: saved facts + summary + recent talk."""
        try:
            import affi_part28 as p28
            ctx = p28.shared_context()
        except Exception:
            mem = getattr(self, "memories", [])[-25:]
            ctx = ("Saved facts about him: " + "; ".join(mem)) if mem else ""
        if not ctx:
            return question
        return "(CONTEXT - my memory and our recent talk, use it to understand me:\n" + ctx + ")\n\n" + question

    def _p53_log(self, who, text):
        try:
            self._p28_add(who, text)
        except Exception:
            pass

    def ask_claude_text(self, question, messages=None):
        from affi_part52 import _post
        pw = self.settings.get("claude_pass", "")
        if not pw:
            raise Exception("Claude password abhi set nahi ('claude kholo' se set karein)")
        msgs = messages or [{"role": "user", "content": self._p53_memory(question)}]
        code, d = _post("/ai", {"pass": pw, "messages": msgs}, timeout=120)
        if code == 403:
            raise Exception("Claude password ghalat")
        if not d.get("text"):
            raise Exception(str(d.get("error") or code))
        return d["text"]

    def ask_both(self, question, first_cb, all_cb=None):
        """Claude and Gemini work at the same time. first_cb(name, text) gets the first good
        answer; all_cb({name: text}) runs when both are done."""
        res, lock, st = {}, threading.Lock(), {"first": False}

        def worker(name, fn):
            try:
                txt, ok = fn(question), True
            except Exception as e:
                txt, ok = "Error: " + str(e)[:150], False
            with lock:
                res[name] = txt
                go = ok and not st["first"]
                if go:
                    st["first"] = True
                done = len(res) == 2
                none_ok = done and not st["first"]
            if go:
                Clock.schedule_once(lambda dt: first_cb(name, txt))
            if none_ok:
                msg = "Dono se jawab nahi mila: " + " | ".join(res.values())
                Clock.schedule_once(lambda dt: first_cb("", msg))
            if done and all_cb:
                snap = dict(res)
                Clock.schedule_once(lambda dt: all_cb(snap))
        threading.Thread(target=worker, args=("Claude", self.ask_claude_text), daemon=True).start()
        threading.Thread(target=worker, args=("Gemini", self.ask_gemini_text), daemon=True).start()

    def _p53_show_both(self, question, res):
        txt = "Sawal: %s\n\n===== Claude ka jawab =====\n%s\n\n===== Gemini ka jawab =====\n%s" % (
            question, res.get("Claude", "-"), res.get("Gemini", "-"))
        self.show_text("Claude + Gemini", txt, copy=True)

    # ---- Live: the ask_claude tool exists only for the owner
    def _p53_owner(self):
        try:
            return bool(self.is_owner())
        except Exception:
            return False

    def _p31_open(self):
        try:
            import affi_part31 as _p31
            decls = _p31.TOOLS[0]["functionDeclarations"]
            decls[:] = [d for d in decls if d.get("name") != "ask_claude"]
            if self._p53_owner():
                decls.append(ASK_CLAUDE)
        except Exception:
            pass
        return super()._p31_open()

    def _p31_system(self):
        s = super()._p31_system()
        if self._p53_owner():
            s += (" You have an ask_claude tool: for code, long writing, plans or deep "
                  "questions, or when he says 'Claude se poocho', call it, then say a short "
                  "summary of its answer in your own voice.")
        return s

    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        if c.get("name") != "ask_claude":
            return super()._p31_tool(raw)
        q = str((c.get("args") or {}).get("question", "")).strip()
        cid = str(c.get("id", ""))
        if not q or not self._p53_owner():
            try:
                self._live().sendToolResult(cid, "ask_claude", "not available")
            except Exception:
                pass
            return
        try:
            self.heard_lbl.text = "> Claude aur Gemini dono soch rahe hain..."
        except Exception:
            pass

        def first(name, text):
            if name:
                self._p53_log("a", "[%s] %s" % (name, text[:600]))
            try:
                self._live().sendToolResult(cid, "ask_claude", ("[%s] " % name if name else "") + text[:3500])
            except Exception:
                pass
        self.ask_both(q, first, lambda res: self._p53_show_both(q, res))

    # =========================================================== commands
    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        try:
            done = self._p53_cmd(t)
        except Exception as e:
            try:
                self.heard_lbl.text = "> daily tools error: " + str(e)[:80]
            except Exception:
                pass
            done = False
        if done:
            return None
        return super().run_command(text, original)

    def _p53_cmd(self, t):
        if t in ("bas", "ruk jao", "band karo", "mil gaya", "phone mil gaya") and self._p53_stop_ring():
            self.say("Theek hai.")
            return True
        if t in ("phone dhoondo", "phone dhundo", "mera phone kahan hai", "find my phone", "phone bajao"):
            self._p53_ring()
            return True
        if t in ("aaj ka plan", "aaj ka din", "subah ki khabar", "briefing", "morning briefing",
                 "daily briefing", "aaj kya karna hai"):
            self._p53_plan()
            return True
        day = datetime.date.today().toordinal()
        if t in ("aaj ki dua", "dua sunao", "koi dua sunao"):
            d = DUAS[day % len(DUAS)]
            self.show_text("Aaj ki dua", d, copy=True)
            self.say(d)
            return True
        if t in ("quote sunao", "aaj ki baat", "achhi baat sunao", "motivation do"):
            self.say(QUOTES[(day + int(time.time() // 3600)) % len(QUOTES)])
            return True
        if t in ("dnd on", "do not disturb on", "disturb mat karo"):
            self._p53_dnd(True)
            return True
        if t in ("dnd off", "dnd band", "do not disturb off"):
            self._p53_dnd(False)
            return True
        if t in ("screen ka khulasa", "screen ka khulasa karo", "khulasa karo", "screen summary",
                 "iska khulasa karo"):
            try:
                txt = str(autoclass("org.affi.access.AffiText").allText() or "")
            except Exception:
                txt = ""
            if not txt:
                self.say("Screen nahi parh saki. ShutUp ki Accessibility on karein.")
                return True
            self.say("Parh rahi hoon...")

            def run():
                try:
                    out = self.ask_gemini_text("Is screen ke text ka 3-5 lines mein khulasa Roman Urdu mein "
                                               "karo:\n\n" + txt[:6000])
                except Exception as e:
                    out = "Khulasa nahi ho saka: " + str(e)[:80]
                Clock.schedule_once(lambda dt: (self.show_text("Khulasa", out, copy=True), self.say(out[:400])))
            threading.Thread(target=run, daemon=True).start()
            return True
        m = re.match(r"^(?:shopping mein daalo|shopping mein dalo|shopping add|shopping list mein daalo|"
                     r"sauda mein daalo)\s+(.+)$", t)
        if m:
            items = self.load_json("affi_shopping.json", [])
            new = [x.strip() for x in re.split(r",| aur | and ", m.group(1)) if x.strip()]
            items += [x for x in new if x not in items]
            self.save_json("affi_shopping.json", items)
            self.say("Shopping list mein daal diya: " + ", ".join(new))
            return True
        if t in ("shopping list", "sauda list", "kya khareedna hai", "shopping dikhao"):
            items = self.load_json("affi_shopping.json", [])
            if not items:
                self.say("Shopping list khaali hai. Kahein: 'shopping mein daalo anday aur doodh'.")
            else:
                self.show_text("Shopping list", "\n".join("%d. %s" % (i + 1, x) for i, x in enumerate(items)),
                               copy=True)
                self.say("Shopping mein %d cheezein: %s" % (len(items), ", ".join(items[:6])))
            return True
        if t in ("shopping clear", "shopping saaf karo", "shopping list clear"):
            self.save_json("affi_shopping.json", [])
            self.say("Shopping list saaf kar di.")
            return True
        if t in ("reminders", "reminders dikhao", "reminder dikhao", "mere reminders", "reminder list"):
            n = len(self._p53_list())
            self._p53_screen()
            self.say("Aap ke %d reminder hain." % n if n else "Abhi koi reminder nahi.")
            return True
        if t in ("reminders clear", "reminders saaf karo", "sab reminders delete karo"):
            for x in self._p53_list():
                self._p53_dismiss(x["label"])
            self.save_json("affi_reminders.json", [])
            self.say("Saare reminder hata diye. Clock app mein bhi check kar lein.")
            return True
        if t in ("paani reminder", "pani reminder", "paani yaad dilana", "pani yaad dilana", "water reminder"):
            for h in WATER_HOURS:
                self._p53_alarm(h, 0, "Paani piyo", daily=True)
                self._p53_add(h, 0, "Paani piyo", True)
            self.say("Roz subah 9 se raat 9 baje tak har 2 ghante paani ka reminder laga diya.")
            return True
        if REMIND_WORDS.search(t) and not t.startswith(("timer", "stopwatch")):
            h, mi, daily, ok, rest = _parse_time(t)
            if ok:
                label = _clean_label(rest)
                if self._p53_alarm(h, mi, label, daily):
                    self._p53_add(h, mi, label, daily)
                    self.say("Theek hai, %s yaad dila dungi."
                             % self._p53_fmt({"h": h, "m": mi, "label": label, "daily": daily}))
                else:
                    self.say("Reminder nahi lag saka.")
                return True
        return False
