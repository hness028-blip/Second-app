# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
from affi_base import *  # noqa
from affi_widgets import *  # noqa


class AppPart3:
    def _ai_done(self, kind, question, answer, err, source="main", actions=()):
        self.busy = False
        if self.chat_open:
            self.chat_typing(False)
        Clock.schedule_once(lambda dt: self.restart_listening(), 4)
        self.set_status("LISTENING" if self.listening_on else "OFF")
        if err:
            if err.startswith("NET") or "TIMEOUT" in err and "HTTP" not in err:
                self.say("Internet slow hai ya connection nahi mil raha. Phir try kijiye.")
            elif "HTTP 503" in err or "HTTP 500" in err:
                self.say("Google ka server abhi busy hai. Ek do minute baad phir poochiye.")
            elif "429" in err:
                self.say("Free limit poori ho gayi. Thodi der baad try kijiye.")
            elif "400" in err or "403" in err or "API key" in err:
                self.say("Key sahi nahi lag rahi. Key button se dobara check kijiye.")
            else:
                self.say("Internet ya server ka masla hai. Phir try kijiye.")
            self.heard_lbl.text = "> error: " + " ".join(err.split())[:60]
            if self.chat_open and source == "main":
                self.add_bubble("ai", "Error: " + " ".join(err.split())[:120])
            if self.code_open and source == "coding":
                self.code_out.text = "Error: " + err[:300]
            return
        if kind == "site":
            html = self.extract_html(answer)
            self.last_site = html
            if source == "coding" and self.code_open:
                self.code_out.text = html
            path = self.save_site(html)
            self.show_html(html)
            self.say("Website tayyar hai. Band karne ke liye back dabaiye."
                     + (" Download, AFFI folder mein bhi save ho gayi." if path else ""))
        elif kind == "code":
            code = self.extract_code(answer)
            intro = answer.split("```")[0].strip() or "Code tayyar hai."
            self.save_snippet(question, code)
            if source == "coding" and self.code_open:
                self.code_out.text = code
                self.say("Code tayyar hai.")
            else:
                self.say(intro[:200])
                if self.chat_open:
                    self.add_bubble("ai", intro + "\n\n" + code)
                else:
                    self.show_text("Code", code, copy=True)
        else:
            if self.chat_open:
                self.add_bubble("ai", answer)
            self.say(answer)
            for act in actions:
                try:
                    self.do_action(act)
                except Exception as e:
                    self.heard_lbl.text = "> action error: " + str(e)[:60]


    # =============== CHAT SCREEN ===============
    def open_chat(self):
        view = ModalView(size_hint=(1, 1), background_color=BG, background="",
                         auto_dismiss=False)
        root = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        head.add_widget(back)
        head.add_widget(make_label("Chat  (%s)" % self.mood, 18, TEXT, bold=True,
                                   halign="center"))
        clear = PillButton("Clear", size_hint_x=None, width=dp(84))
        head.add_widget(clear)
        root.add_widget(head)

        self.chat_sv = ScrollView()
        self.chat_box = GridLayout(cols=1, spacing=dp(8), size_hint_y=None,
                                   padding=(0, dp(6)))
        self.chat_box.bind(minimum_height=self.chat_box.setter("height"))
        self.chat_sv.add_widget(self.chat_box)
        root.add_widget(self.chat_sv)

        self.chat_typing_lbl = make_label("", 13, MUTED, height=20)
        root.add_widget(self.chat_typing_lbl)

        bar = BoxLayout(size_hint_y=None, height=dp(52), spacing=dp(8))
        inp = TextInput(hint_text="Message likhiye...", multiline=False, font_size=sp(15),
                        background_color=CARD, foreground_color=TEXT,
                        hint_text_color=MUTED, cursor_color=(*CYAN, 1),
                        padding=(dp(12), dp(15)))
        send = PillButton("Send", size_hint_x=None, width=dp(70))
        mic = PillButton("Mic", size_hint_x=None, width=dp(58))
        pic = PillButton("Pic", size_hint_x=None, width=dp(58))
        pic.bind(on_release=lambda *a: self.pick_picture())

        def do_send(*a):
            t = inp.text.strip()
            inp.text = ""
            if getattr(self, "pending_image", None):
                # a picture is attached: always ask the AI about it
                self.ask_ai(t or "Is picture mein kya hai? Mujhe batao.")
            elif t:
                self.run_command(t.lower(), original=t)
        inp.bind(on_text_validate=do_send)
        send.bind(on_release=do_send)
        mic.bind(on_release=lambda *a: (setattr(self, "listening_on", True),
                                        self.mic_btn.set_active(True),
                                        self.start_listening()))
        bar.add_widget(pic)
        bar.add_widget(inp)
        bar.add_widget(mic)
        bar.add_widget(send)
        root.add_widget(bar)
        view.add_widget(root)

        def close(*a):
            self.chat_open = False
            view.dismiss()

        def do_clear(*a):
            self.history = []
            self.save_json("affi_chat.json", self.history)
            self.chat_box.clear_widgets()
            self.add_bubble("ai", "Chat saaf ho gayi. Nayi baat shuru karein?")
        back.bind(on_release=close)
        clear.bind(on_release=do_clear)

        self.chat_open = True
        for m in self.history[-20:]:
            role = "user" if m.get("role") == "user" else "ai"
            self.add_bubble(role, "".join(x.get("text", "") for x in m.get("parts", [])))
        if not self.history:
            self.add_bubble("ai", "Haan %s, bolo kya baat karni hai?" %
                            self.settings.get("name", "Aftab"))
        view.open()


    def add_bubble(self, role, text):
        if not getattr(self, "chat_box", None):
            return
        maxw = Window.width * 0.74
        row = BoxLayout(size_hint_y=None, height=dp(40))
        fill = BORDER if role == "user" else CARD
        card = Card(radius=16, fill=fill, size_hint=(None, None),
                    padding=(dp(12), dp(9)))
        lbl = Label(text=text, font_size=sp(15), color=TEXT, halign="left",
                    valign="top", size_hint=(None, None))
        lbl.text_size = (maxw - dp(24), None)

        def fit(*a):
            tw, th = lbl.texture_size
            lbl.size = (tw, th)
            card.size = (tw + dp(24), th + dp(18))
            row.height = card.height + dp(4)
        lbl.bind(texture_size=fit)
        card.add_widget(lbl)
        if role == "user":
            row.add_widget(Widget())
            row.add_widget(card)
        else:
            row.add_widget(card)
            row.add_widget(Widget())
        self.chat_box.add_widget(row)
        Clock.schedule_once(lambda dt: fit(), 0)
        Clock.schedule_once(lambda dt: setattr(self.chat_sv, "scroll_y", 0), 0.15)


    # ---------- picture in chat ----------
    PIC_REQUEST = 4242

    def pick_picture(self):
        if not ANDROID:
            self.add_bubble("ai", "Picture sirf phone pe chunn sakte hain.")
            return
        try:
            from android import activity
            if not getattr(self, "_pic_bound", False):
                activity.bind(on_activity_result=self._on_pic_result)
                self._pic_bound = True
            intent = Intent(Intent.ACTION_GET_CONTENT)
            intent.setType("image/*")
            intent.addCategory(Intent.CATEGORY_OPENABLE)
            PythonActivity.mActivity.startActivityForResult(intent, self.PIC_REQUEST)
        except Exception as e:
            self.add_bubble("ai", "Gallery nahi khuli: " + str(e)[:80])

    def _on_pic_result(self, request_code, result_code, data):
        if request_code != self.PIC_REQUEST:
            return
        if result_code != -1 or data is None:          # -1 = RESULT_OK
            return
        try:
            path = self._save_picture(data.getData())
            Clock.schedule_once(lambda dt: self._picture_ready(path))
        except Exception as e:
            err = str(e)[:80]
            Clock.schedule_once(lambda dt: self.add_bubble("ai", "Picture nahi lagi: " + err))

    def _save_picture(self, uri):
        """Copy the chosen picture into the app as a small JPEG (max 1280 px)."""
        BitmapFactory = autoclass("android.graphics.BitmapFactory")
        Options = autoclass("android.graphics.BitmapFactory$Options")
        Bitmap = autoclass("android.graphics.Bitmap")
        CompressFormat = autoclass("android.graphics.Bitmap$CompressFormat")
        FileOutputStream = autoclass("java.io.FileOutputStream")
        resolver = PythonActivity.mActivity.getContentResolver()

        # 1) read only the size, 2) load it shrunk, so big photos don't crash
        opts = Options()
        opts.inJustDecodeBounds = True
        st = resolver.openInputStream(uri)
        BitmapFactory.decodeStream(st, None, opts)
        st.close()
        sample = 1
        while max(opts.outWidth, opts.outHeight) // (sample * 2) >= 1280:
            sample *= 2
        opts2 = Options()
        opts2.inSampleSize = sample
        st = resolver.openInputStream(uri)
        bmp = BitmapFactory.decodeStream(st, None, opts2)
        st.close()
        if bmp is None:
            raise Exception("ye file picture nahi lag rahi")
        w, h = bmp.getWidth(), bmp.getHeight()
        scale = min(1.0, 1280.0 / max(w, h))
        if scale < 1.0:
            bmp = Bitmap.createScaledBitmap(bmp, max(1, int(w * scale)),
                                            max(1, int(h * scale)), True)

        folder = os.path.join(self.user_data_dir, "chat_pics")
        os.makedirs(folder, exist_ok=True)
        for old in os.listdir(folder):                 # keep only the newest one
            try:
                os.remove(os.path.join(folder, old))
            except Exception:
                pass
        path = os.path.join(folder, "pic_%d.jpg" % int(datetime.datetime.now().timestamp()))
        out = FileOutputStream(path)
        bmp.compress(CompressFormat.JPEG, 85, out)
        out.close()
        return path

    def _picture_ready(self, path):
        self.pending_image = path
        if not getattr(self, "chat_box", None):
            return
        from kivy.uix.image import Image
        row = BoxLayout(size_hint_y=None, height=dp(170))
        row.add_widget(Widget())
        row.add_widget(Image(source=path, size_hint=(None, None),
                             size=(dp(160), dp(160)), fit_mode="contain"))
        self.chat_box.add_widget(row)
        self.chat_typing_lbl.text = "Picture lag gayi - sawal likhein ya seedha Send dabayein"
        Clock.schedule_once(lambda dt: setattr(self.chat_sv, "scroll_y", 0), 0.15)


    def chat_typing(self, on):
        try:
            self.chat_typing_lbl.text = "AFFI likh rahi hai..." if on else ""
        except Exception:
            pass


    # =============== CODING SCREEN ===============
    def open_coding(self):
        view = ModalView(size_hint=(1, 1), background_color=BG, background="",
                         auto_dismiss=False)
        root = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        head.add_widget(back)
        head.add_widget(make_label("Coding Studio", 18, TEXT, bold=True, halign="center"))
        hist = PillButton("History", size_hint_x=None, width=dp(96))
        head.add_widget(hist)
        root.add_widget(head)

        root.add_widget(make_label("Language", 13, MUTED, height=20))
        self.code_lang = self.settings.get("code_lang", "Python")
        langs = GridLayout(cols=3, spacing=dp(6), size_hint_y=None, height=dp(138))
        lang_btns = []

        def paint():
            for b, v in lang_btns:
                b.border_color.rgba = (*CYAN, 1) if v == self.code_lang else BORDER

        for v in CODE_LANGS:
            b = PillButton(v)

            def pick(_b, v=v):
                self.code_lang = v
                self.settings["code_lang"] = v
                self.save_settings()
                paint()
            b.bind(on_release=pick)
            lang_btns.append((b, v))
            langs.add_widget(b)
        root.add_widget(langs)
        Clock.schedule_once(lambda dt: paint(), 0)

        prompt = TextInput(hint_text="Kya banana hai? jaise: calculator app, login page, "
                                     "snake game, restaurant ki website...",
                           multiline=True, font_size=sp(14), size_hint_y=None,
                           height=dp(90), background_color=CARD, foreground_color=TEXT,
                           hint_text_color=MUTED, cursor_color=(*CYAN, 1),
                           padding=(dp(12), dp(10)))
        root.add_widget(prompt)

        go_row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(8))
        gen = PillButton("Generate")
        fix = PillButton("Improve")
        go_row.add_widget(gen)
        go_row.add_widget(fix)
        root.add_widget(go_row)

        sv = ScrollView()
        self.code_out = TextInput(text="", readonly=False, font_name=MONO, font_size=sp(12),
                                  background_color=(0.02, 0.03, 0.06, 1),
                                  foreground_color=(0.6, 1, 0.7, 1), size_hint_y=None,
                                  hint_text="Code yahan aayega...",
                                  hint_text_color=(0.3, 0.5, 0.35, 1))
        self.code_out.bind(minimum_height=self.code_out.setter("height"))
        sv.add_widget(self.code_out)
        root.add_widget(sv)

        out_row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(8))
        cp = PillButton("Copy")
        run = PillButton("Preview")
        out_row.add_widget(cp)
        out_row.add_widget(run)
        root.add_widget(out_row)
        view.add_widget(root)

        def generate(*a):
            t = prompt.text.strip()
            if not t:
                self.heard_lbl.text = "> pehle likhiye kya banana hai"
                return
            self.code_out.text = "Bana raha hoon, thoda sabar..."
            if self.code_lang == "Website":
                self.ask_ai(t, force_kind="site", source="coding")
            else:
                self.ask_ai("Write %s code for: %s" % (self.code_lang, t),
                            force_kind="code", source="coding")

        def improve(*a):
            cur = self.code_out.text.strip()
            t = prompt.text.strip() or "Improve it, fix bugs, make it better"
            if not cur:
                return generate()
            self.code_out.text = "Behtar bana raha hoon..."
            if self.code_lang == "Website":
                self.ask_ai("Improve this website. Change request: %s\n\n%s" % (t, cur),
                            force_kind="site", source="coding")
            else:
                self.ask_ai("Improve this %s code. Change request: %s\n\n```\n%s\n```"
                            % (self.code_lang, t, cur), force_kind="code", source="coding")

        def copy(*a):
            Clipboard.copy(self.code_out.text)
            self.heard_lbl.text = "> code copy ho gaya"

        def preview(*a):
            html = self.code_out.text
            if "<html" in html.lower() or "<!doctype" in html.lower():
                self.show_html(html)
            else:
                self.heard_lbl.text = "> preview sirf HTML / website ka hota hai"

        def show_hist(*a):
            items = self.load_json("affi_code.json", [])
            if not items:
                self.show_text("Code History", "Abhi koi code save nahi hua.")
                return
            txt = "\n\n".join("[%s] %s\n%s" % (i.get("time", ""), i.get("q", ""),
                                               i.get("code", "")[:1500])
                              for i in reversed(items[-15:]))
            self.show_text("Code History", txt, copy=True)

        def close(*a):
            self.code_open = False
            view.dismiss()

        gen.bind(on_release=generate)
        fix.bind(on_release=improve)
        cp.bind(on_release=copy)
        run.bind(on_release=preview)
        hist.bind(on_release=show_hist)
        back.bind(on_release=close)
        self.code_open = True
        view.open()


    def save_snippet(self, q, code):
        items = self.load_json("affi_code.json", [])
        items.append({"time": datetime.datetime.now().strftime("%d %b %H:%M"),
                      "q": q[:200], "code": code})
        self.save_json("affi_code.json", items[-30:])


    # =============== CALCULATOR ===============
    def open_calc(self):
        view = ModalView(size_hint=(1, 1), background_color=BG, background="",
                         auto_dismiss=False)
        root = BoxLayout(orientation="vertical", padding=(dp(14), dp(10)), spacing=dp(10))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        head.add_widget(back)
        head.add_widget(make_label("Calculator", 18, TEXT, bold=True, halign="center"))
        head.add_widget(Widget(size_hint_x=None, width=dp(84)))
        root.add_widget(head)

        disp_card = Card(orientation="vertical", padding=(dp(16), dp(10)),
                         size_hint_y=None, height=dp(150))
        expr_lbl = make_label("", 22, MUTED, halign="right", font=MONO)
        res_lbl = make_label("0", 44, TEXT, bold=True, halign="right")
        disp_card.add_widget(expr_lbl)
        disp_card.add_widget(res_lbl)
        root.add_widget(disp_card)

        keys = ["C", "(", ")", "÷",
                "7", "8", "9", "×",
                "4", "5", "6", "−",
                "1", "2", "3", "+",
                "%", "0", ".", "⌫",
                "√", "^", "Ans", "="]
        grid = GridLayout(cols=4, spacing=dp(10))
        state = {"ans": "0"}

        def press(k):
            e = expr_lbl.text
            if k == "C":
                expr_lbl.text = ""
                res_lbl.text = "0"
            elif k == "⌫":
                expr_lbl.text = e[:-1]
            elif k == "=":
                try:
                    val = safe_calc(e.replace("×", "*").replace("÷", "/").replace("−", "-")
                                    .replace("^", "**").replace("√", "sqrt"))
                    res_lbl.text = fmt_num(val)
                    state["ans"] = fmt_num(val)
                except Exception:
                    res_lbl.text = "Error"
            elif k == "Ans":
                expr_lbl.text = e + state["ans"]
            elif k == "√":
                expr_lbl.text = e + "√("
            else:
                expr_lbl.text = e + k
        for k in keys:
            b = PillButton(k)
            if k == "=":
                b.fill_color.rgba = (*CYAN, 0.35)
            b.bind(on_release=lambda _b, k=k: press(k))
            grid.add_widget(b)
        root.add_widget(grid)
        view.add_widget(root)
        back.bind(on_release=lambda *a: view.dismiss())
        view.open()


