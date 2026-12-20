# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
from affi_base import *  # noqa
from affi_widgets import *  # noqa



# Which language AFFI replies in, for each "Sunne ki zabaan" choice.
# The voice reads the reply, so it must be in that language's own script.
LANG_REPLY = {
    "en-IN": "",                                   # default: Roman Urdu (rules above)
    "ur-PK": "IMPORTANT: Always reply in Urdu, written in Urdu script (اردو), "
             "not in English letters.",
    "hi-IN": "IMPORTANT: Always reply in Hindi, written in Devanagari script (हिन्दी).",
    "fa-IR": "IMPORTANT: Always reply in Persian (Farsi), written in Persian script (فارسی).",
    "en-US": "IMPORTANT: Always reply in simple English.",
    "auto": "IMPORTANT: Reply in the same language he speaks in this message (Urdu/Hindi "
            "speech -> Roman Urdu; English -> English; Pashto -> Pashto; any other language "
            "-> that language in its own script).",
    "hinglish": "IMPORTANT: Reply in Hinglish: Roman Hindi/Urdu mixed naturally with English words.",
    "bn-IN": "IMPORTANT: Always reply in Bengali (বাংলা).",
    "ne-NP": "IMPORTANT: Always reply in Nepali (नेपाली).",
    "es-ES": "IMPORTANT: Always reply in Spanish.",
    "ru-RU": "IMPORTANT: Always reply in Russian (Русский).",
    "pt-BR": "IMPORTANT: Always reply in Portuguese.",
    "ja-JP": "IMPORTANT: Always reply in Japanese (日本語).",
    "tr-TR": "IMPORTANT: Always reply in Turkish.",
    "id-ID": "IMPORTANT: Always reply in Indonesian (Bahasa Indonesia).",
}
LANG_NAMES = {"en-IN": "Roman Urdu", "ur-PK": "Urdu", "hi-IN": "Hindi",
              "fa-IR": "Farsi", "en-US": "English", "auto": "Auto", "hinglish": "Hinglish",
              "bn-IN": "Bengali", "ne-NP": "Nepali", "es-ES": "Spanish", "ru-RU": "Russian",
              "pt-BR": "Portuguese", "ja-JP": "Japanese", "tr-TR": "Turkish",
              "id-ID": "Indonesian"}

class AppPart2:
    # ---------- settings screen ----------
    def open_settings(self):
        sheet = ModalView(size_hint=(0.96, 0.92), background_color=(0, 0, 0, 0.6),
                          background="", auto_dismiss=True)
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(16), dp(12)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(44))
        head.add_widget(make_label("Settings", 22, TEXT, bold=True))
        close = PillButton("Close", size_hint_x=None, width=dp(90))
        close.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(close)
        box.add_widget(head)

        sv = ScrollView()
        body = GridLayout(cols=1, spacing=dp(8), size_hint_y=None,
                          padding=(0, dp(4), 0, dp(20)))
        body.bind(minimum_height=body.setter("height"))

        def title(t, sub=None):
            body.add_widget(make_label(t, 16, TEXT, bold=True, height=28))
            if sub:
                body.add_widget(make_label(sub, 12, MUTED, height=20))

        def choice(key, options, labels=None, after=None):
            row = GridLayout(cols=min(len(options), 3), spacing=dp(8),
                             size_hint_y=None,
                             height=dp(50) * ((len(options) + 2) // 3))
            btns = []

            def paint():
                for b, v in btns:
                    b.border_color.rgba = (*CYAN, 1) if self.settings.get(key) == v else BORDER

            for i, v in enumerate(options):
                b = PillButton(labels[i] if labels else str(v))
                btns.append((b, v))

                def pick(_b, v=v):
                    self.settings[key] = v
                    self.save_settings()
                    paint()
                    if after:
                        after(v)
                b.bind(on_release=pick)
                row.add_widget(b)
            body.add_widget(row)
            Clock.schedule_once(lambda dt: paint(), 0)

        # name
        title("Aapka naam")
        name_row = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        name_in = TextInput(text=self.settings["name"], multiline=False, font_size=sp(15),
                            background_color=CARD, foreground_color=TEXT,
                            cursor_color=(*CYAN, 1), padding=(dp(12), dp(14)))
        name_row.add_widget(name_in)
        save_name = PillButton("Save", size_hint_x=None, width=dp(80))

        def do_name(*a):
            n = name_in.text.strip() or "Aftab"
            self.settings["name"] = n
            self.save_settings()
            self.name_lbl.text = n
            self.heard_lbl.text = "> naam save: " + n
        save_name.bind(on_release=do_name)
        name_row.add_widget(save_name)
        body.add_widget(name_row)

        # key (not needed when AFFI runs through the owner's server)
        if True:   # own key: backup when the server can't be reached
            title("Apni Gemini key (backup)",
                  "Saved: " + self.mask(getattr(self, "own_key", self.get_key)()))
            kb = PillButton("Key badlo / Test karo", size_hint_y=None, height=dp(50))
            kb.bind(on_release=lambda *a: (sheet.dismiss(), self.open_key_sheet()))
            body.add_widget(kb)

        # theme
        title("Theme / Design", "Badalne ke baad app band karke dobara kholiye")
        choice("theme", THEME_NAMES, after=lambda v: setattr(
            self.heard_lbl, "text", "> theme '%s' agli baar app kholne pe lagegi" % v))

        # language
        title("Sunne ki zabaan", "Mic aapki baat kis zabaan mein samjhe")
        choice("lang", ["auto", "en-IN", "ur-PK", "hinglish", "en-US", "hi-IN", "pa-IN", "ps-AF",
                        "fa-IR", "ar-SA", "bn-IN", "ne-NP", "es-ES", "ru-RU", "pt-BR", "ja-JP",
                        "tr-TR", "id-ID"],
               ["Auto (khud pehchane)", "Roman Urdu", "Urdu", "Hinglish", "English", "Hindi",
                "Punjabi", "Pashto", "Farsi", "Arabic", "Bengali", "Nepali", "Spanish",
                "Russian", "Portuguese", "Japanese", "Turkish", "Indonesian"],
               after=lambda v: self.language_changed(v))

        # speed
        title("Bolne ki speed")
        choice("speed", ["Slow", "Normal", "Fast"])

        # speak replies
        title("Jawab bol ke sunaye?")
        choice("speak", [True, False], ["Haan", "Nahi"])

        # auto mic
        title("App khulte hi mic on ho?")
        choice("auto_mic", [True, False], ["Haan", "Nahi"])

        # memory
        title("Yaadein", "AFFI ko %d baatein yaad hain" % len(self.memories))
        mem_row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(8))
        see = PillButton("Dekho")
        see.bind(on_release=lambda *a: self.show_text(
            "AFFI ko yaad hai", "\n".join("- " + m for m in self.memories) or "Abhi kuch yaad nahi."))
        forget = PillButton("Sab mitao")

        def do_forget(*a):
            self.memories = []
            self.save_json("affi_memory.json", self.memories)
            self.heard_lbl.text = "> saari yaadein mit gayin"
        forget.bind(on_release=do_forget)
        mem_row.add_widget(see)
        mem_row.add_widget(forget)
        body.add_widget(mem_row)

        title("Baat-cheet ki history")
        chat_clear = PillButton("Chat history mitao", size_hint_y=None, height=dp(50))

        def do_chat_clear(*a):
            self.history = []
            self.save_json("affi_chat.json", self.history)
            self.heard_lbl.text = "> chat history mit gayi"
        chat_clear.bind(on_release=do_chat_clear)
        body.add_widget(chat_clear)

        st = PillButton("Self Test (sab check karo)", size_hint_y=None, height=dp(50))
        st.bind(on_release=lambda *a: (sheet.dismiss(), self.self_test()))
        body.add_widget(st)
        body.add_widget(make_label("AFFI v1.6", 12, MUTED, halign="center", height=30))

        sv.add_widget(body)
        box.add_widget(sv)
        sheet.add_widget(box)
        sheet.open()


    # ---------- API key ----------
    def key_file(self):
        return os.path.join(self.user_data_dir, "affi_key.txt")


    def get_key(self):
        # read from the plain file first, then the json store
        try:
            with open(self.key_file(), encoding="utf-8") as f:
                k = f.read().strip()
            if k:
                return k
        except Exception:
            pass
        try:
            return self.store.get("ai")["key"] if self.store.exists("ai") else ""
        except Exception:
            return ""


    def save_key(self, key):
        key = "".join(key.split())          # remove spaces / new lines
        ok = False
        try:
            os.makedirs(self.user_data_dir, exist_ok=True)
            with open(self.key_file(), "w", encoding="utf-8") as f:
                f.write(key)
            ok = True
        except Exception:
            pass
        try:
            self.store.put("ai", key=key)
            ok = True
        except Exception:
            pass
        return ok and self.get_key() == key


    @staticmethod
    def mask(key):
        return (key[:4] + "..." + key[-4:]) if len(key) > 10 else "(khaali)"


    def open_key_sheet(self):
        sheet = ModalView(size_hint=(0.94, None), height=dp(330),
                          pos_hint={"center_x": 0.5, "top": 0.97},
                          background_color=(0, 0, 0, 0.6), background="",
                          auto_dismiss=True)
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(18), dp(14)), spacing=dp(10))
        box.add_widget(make_label("Gemini API key", 20, TEXT, bold=True, height=30))
        status = make_label("Saved key: " + self.mask(getattr(self, "own_key", self.get_key)()),
                            13, MUTED, height=22)
        box.add_widget(status)
        key_in = TextInput(text="", multiline=False,
                           hint_text="Key yahan paste karein (AIza...)", font_size=sp(14),
                           background_color=CARD, foreground_color=TEXT,
                           hint_text_color=MUTED, cursor_color=(*CYAN, 1),
                           size_hint_y=None, height=dp(48), padding=(dp(12), dp(14)))
        box.add_widget(key_in)
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        paste = PillButton("Paste")
        save = PillButton("Save")
        test = PillButton("Test")

        def do_paste(*a):
            try:
                key_in.text = (Clipboard.paste() or "").strip()
            except Exception:
                key_in.text = ""
            if not key_in.text:
                status.text = "Clipboard khaali hai. Pehle key copy karein."

        def do_save(*a):
            k = "".join(key_in.text.split())
            if len(k) < 20:
                status.text = "Key bahut chhoti hai, poori paste karein."
                return
            if self.save_key(k):
                status.text = "Saved: " + self.mask(k) + "  (ab Test dabaiye)"
                key_in.text = ""
                self.heard_lbl.text = "> key save ho gayi"
            else:
                status.text = "Save nahi hui. Screenshot bhejein."

        def do_test(*a):
            if not self.get_key():
                status.text = "Pehle key save karein."
                return
            status.text = "Test ho raha hai..."
            sheet.dismiss()
            self.ask_ai("Sirf itna bolo: AFFI tayyar hai")

        paste.bind(on_release=do_paste)
        save.bind(on_release=do_save)
        test.bind(on_release=do_test)
        for b in (paste, save, test):
            row.add_widget(b)
        box.add_widget(row)
        box.add_widget(make_label("Key sirf is phone mein save hoti hai.", 12, MUTED, height=20))
        box.add_widget(Widget())
        sheet.add_widget(box)
        sheet.open()


    # ---------- AI ----------
    def send_typed(self):
        text = self.input.text.strip()
        self.input.text = ""
        if text:
            self.heard_lbl.text = "> " + text
            self.run_command(text.lower(), original=text)


    def ask_ai(self, text, force_kind=None, source="main"):
        key = self.get_key()
        if not key:
            self.say("Pehle upar Key button dabaa ke Gemini ki key daaliye.")
            return
        if self.busy:
            return                      # still working on the last question
        low = text.lower()
        if force_kind:
            kind = force_kind
        elif any(w in low for w in SITE_WORDS):
            kind = "site"
        elif any(w in low for w in CODE_WORDS):
            kind = "code"
        else:
            kind = "chat"
        img = getattr(self, "pending_image", None) if source == "main" else None
        self.pending_image = None
        if img:
            kind = "chat"
        if self.chat_open and source == "main":
            self.add_bubble("user", ("[Picture]  " if img else "") + text)
            self.chat_typing(True)
        self.busy = True
        self.stop_listening()
        self.set_status("THINKING")
        self.heard_lbl.text = {"chat": "> soch raha hoon...",
                               "site": "> website ban rahi hai, 1 minute...",
                               "code": "> code likh raha hoon..."}[kind]
        threading.Thread(target=self._ai_worker, args=(text, kind, key, source, img),
                         daemon=True).start()


    def _ai_worker(self, text, kind, key, source="main", img=None):
        actions = []
        try:
            if kind == "code" and source == "coding":
                system = ("You are an expert programmer. " + CODE_RULES)
                contents = [{"role": "user", "parts": [{"text": text}]}]
            elif kind == "site":
                system = SITE_RULES
                contents = [{"role": "user", "parts": [{"text": text}]}]
            else:
                name = self.settings.get("name", "Aftab")
                facts = "; ".join(self.memories[-40:]) or "nothing yet"
                now = datetime.datetime.now().strftime("%A %d %B %Y, %H:%M")
                system = (BASE_RULES.format(name=name) + MOOD_STYLE.get(self.mood, "")
                          + MEMORY_RULES.format(name=name, facts=facts)
                          + ACTION_RULES.format(name=name, now=now))
                system += " " + LANG_REPLY.get(self.settings.get("lang", "en-IN"), "")
                if self.last_sms:
                    system += " Recent SMS he got: " + " | ".join(
                        "%s: %s" % (a, b[:150]) for a, b in self.last_sms[:5])
                if kind == "code":
                    system += " " + CODE_RULES
                contents = self.history[-12:] + [{"role": "user", "parts": [{"text": text}]}]
                if img:
                    import base64
                    with open(img, "rb") as f:
                        data = base64.b64encode(f.read()).decode("ascii")
                    contents[-1] = {"role": "user", "parts": [
                        {"inline_data": {"mime_type": "image/jpeg", "data": data}},
                        {"text": text}]}
                    text = "[Picture] " + text       # history keeps only the text
            answer = self._call_gemini(key, system, contents,
                                       max_wait=90 if kind == "site" else (60 if kind == "code" else 40),
                                       fast=(kind == "chat"))
            if kind == "chat":
                answer, actions = self.take_actions(answer)
            if kind != "site" and source != "coding":
                answer = self.take_memories(answer)
                self.history.append({"role": "user", "parts": [{"text": text}]})
                self.history.append({"role": "model", "parts": [{"text": answer}]})
                self.history = self.history[-20:]
                self.save_json("affi_chat.json", self.history)
            Clock.schedule_once(lambda dt: self._ai_done(kind, text, answer, None,
                                                         source, actions))
        except Exception as e:
            err = str(e)
            Clock.schedule_once(lambda dt: self._ai_done(kind, text, "", err, source, []))


    def _call_gemini(self, key, system, contents, max_wait=40, fast=True):
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()

        def make_body(model, think_off):
            body = {"system_instruction": {"parts": [{"text": system}]},
                    "contents": contents}
            cfg = {}
            if fast:
                cfg["maxOutputTokens"] = 400          # short spoken replies
            if think_off:
                # answer straight away instead of "thinking" first (much faster)
                if "2.5" in model:
                    cfg["thinkingConfig"] = {"thinkingBudget": 0}
                else:
                    cfg["thinkingConfig"] = {"thinkingLevel": "minimal"}
            if cfg:
                body["generationConfig"] = cfg
            return json.dumps(body).encode("utf-8")

        last_err = "unknown error"
        import time
        deadline = time.time() + max_wait        # chat: 40s, website: 90s
        for attempt in range(2):                 # 2 rounds over all models
            models = list(self.pick_models(key, ctx))
            if not fast:   # code / website: stronger (non-lite) models first
                models.sort(key=lambda m: "lite" in m)
            for model in models:
                think_off = True
                for _try in range(2):            # 2nd try = without the speed setting
                    left = deadline - time.time()
                    if left < 3:
                        raise Exception("TIMEOUT " + last_err)
                    Clock.schedule_once(lambda dt, m=model: setattr(
                        self.heard_lbl, "text", "> soch raha hoon... (%s)" % m))
                    req = urllib.request.Request(
                        GEMINI_URL.format(model=model), data=make_body(model, think_off),
                        method="POST",
                        headers={"Content-Type": "application/json", "x-goog-api-key": key})
                    try:
                        with urllib.request.urlopen(req, timeout=min(20 if fast else 45, left),
                                                    context=ctx) as r:
                            data = json.loads(r.read().decode("utf-8"))
                        parts = data["candidates"][0]["content"]["parts"]
                        text = "".join(p.get("text", "") for p in parts
                                       if not p.get("thought")).strip()
                        if text:
                            return text
                        last_err = "empty answer"
                        break
                    except urllib.error.HTTPError as e:
                        msg = e.read().decode("utf-8", "ignore")[:300]
                        last_err = "HTTP %d: %s" % (e.code, msg)
                        if e.code in (401, 403) or "API_KEY" in msg or "API key" in msg:
                            raise Exception(last_err)   # bad key: no point retrying
                        if e.code == 400 and think_off:
                            think_off = False            # speed setting not supported
                            continue
                        break   # 404 = model not found, 429 = limit, 5xx = busy
                    except (KeyError, IndexError):
                        last_err = "blocked or empty answer"
                        break
                    except Exception as e:          # timeout / no internet / ssl
                        last_err = "NET " + str(e)[:120]
                        break
            Clock.schedule_once(lambda dt: setattr(self.heard_lbl, "text",
                                                   "> server busy, dobara try..."))
            if time.time() + 2 < deadline:
                time.sleep(1)
        raise Exception(last_err)


