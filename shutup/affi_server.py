# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
# This part: AFFI talks to the owner's control server instead of Google directly.
# The owner can turn the app on/off, block users and set limits from the
# admin page. Users never type a Gemini key; it stays on the server.
from affi_base import *  # noqa
from affi_widgets import *  # noqa

# Your Cloudflare Worker address, e.g. "https://affi.yourname.workers.dev"
# Leave it "" to use the old way (each phone uses its own Gemini key).
SERVER_URL = "https://affi.hness028.workers.dev"

APP_VERSION = "1.6"


class AppServer:

    # ---------- who is this phone ----------
    def server_on(self):
        return bool(SERVER_URL)

    def device_id(self):
        did = self.settings.get("device_id")
        if not did:
            import uuid
            did = uuid.uuid4().hex
            self.settings["device_id"] = did
            self.save_settings()
        return did

    def device_info(self):
        phone, android = "", ""
        if ANDROID:
            try:
                Build = autoclass("android.os.Build")
                Version = autoclass("android.os.Build$VERSION")
                phone = "%s %s" % (Build.MANUFACTURER, Build.MODEL)
                android = str(Version.RELEASE)
            except Exception:
                pass
        return {"device": self.device_id(), "name": self.settings.get("name", ""),
                "phone": phone, "android": android, "version": APP_VERSION}

    def _ssl(self):
        try:
            import certifi
            return ssl.create_default_context(cafile=certifi.where())
        except Exception:
            return ssl.create_default_context()

    def _server_post(self, path, payload, timeout=25):
        body = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(SERVER_URL.rstrip("/") + path, data=body, method="POST",
                                     headers={"Content-Type": "application/json", "User-Agent": "Mozilla/5.0 AFFI-App"})
        try:
            return urllib.request.urlopen(req, timeout=timeout, context=self._ssl())
        except urllib.error.HTTPError as e:
            msg = e.read().decode("utf-8", "ignore")
            try:
                j = json.loads(msg)
            except Exception:
                j = {}
            code = j.get("error", "")
            if code in ("APP_OFF", "BLOCKED", "PENDING", "LIMIT"):
                if code != "LIMIT":
                    Clock.schedule_once(lambda dt: self.show_lock(j.get("message", "")))
                raise Exception("AFFI:" + j.get("message", code))
            raise Exception("HTTP %d: %s" % (e.code, (j.get("message") or msg)[:200]))

    # ---------- no key needed on the phone ----------
    def get_key(self):
        if self.server_on():
            return "server"
        return super().get_key()

    def own_key(self):
        """The key the user saved in Settings (backup), or ''."""
        try:
            k = super().get_key()
            return "" if k == "server" else (k or "")
        except Exception:
            return ""

    def pick_models(self, key, ctx):
        if self.server_on() and (not key or key == "server"):
            return ["AFFI server"]
        return super().pick_models(key, ctx)

    # ---------- AI through the server ----------
    def _request(self, system, contents, fast):
        r = {"contents": contents, "maxOutputTokens": 400 if fast else 8192}
        if system:
            r["system_instruction"] = {"parts": [{"text": system}]}
        return r

    def _call_gemini(self, key, system, contents, max_wait=40, fast=True):
        if not self.server_on():
            return super()._call_gemini(key, system, contents, max_wait=max_wait, fast=fast)
        try:
            return self._call_server(key, system, contents, max_wait, fast)
        except Exception as e:
            # server down / no internet to it: use the user's own key if saved.
            # Blocked / app off / limit (AFFI:...) are never bypassed.
            own = self.own_key()
            if str(e).startswith("AFFI:") or not own:
                raise
            return super()._call_gemini(own, system, contents, max_wait=max_wait, fast=fast)

    def _call_server(self, key, system, contents, max_wait=40, fast=True):
        self._spoke_stream = False
        if fast and ANDROID and self.settings.get("speak", True):
            try:
                return self._stream_gemini(key, system, contents)
            except Exception as e:
                if str(e).startswith("AFFI:"):
                    raise
                self._spoke_stream = False          # fall back to the normal way
        payload = dict(self.device_info(), fast=fast, stream=False,
                       request=self._request(system, contents, fast))
        with self._server_post("/chat", payload, timeout=min(max_wait, 90)) as r:
            data = json.loads(r.read().decode("utf-8"))
        parts = data["candidates"][0]["content"]["parts"]
        text = "".join(p.get("text", "") for p in parts if not p.get("thought")).strip()
        if not text:
            raise Exception("empty answer")
        return text

    def _stream_gemini(self, key, system, contents):
        if not self.server_on():
            return super()._stream_gemini(key, system, contents)
        payload = dict(self.device_info(), fast=True, stream=True,
                       request=self._request(system, contents, True))
        full, spoken_upto, stop_speaking = "", 0, False
        Clock.schedule_once(lambda dt: setattr(self.heard_lbl, "text", "> soch raha hoon..."))
        with self._server_post("/chat", payload, timeout=25) as r:
            for raw in r:
                line = raw.decode("utf-8", "ignore").strip()
                if not line.startswith("data:"):
                    continue
                try:
                    chunk = json.loads(line[5:].strip())
                    parts = chunk["candidates"][0]["content"]["parts"]
                except Exception:
                    continue
                full += "".join(p.get("text", "") for p in parts if not p.get("thought"))
                if stop_speaking:
                    continue
                visible = full.split("[[")[0]
                if "[[" in full:
                    stop_speaking = True
                cut = max(visible.rfind(c, spoken_upto) for c in ".!?\n")
                if stop_speaking:
                    cut = len(visible) - 1
                if cut >= spoken_upto:
                    piece = visible[spoken_upto:cut + 1].strip()
                    spoken_upto = cut + 1
                    if piece:
                        self._spoke_stream = True
                        Clock.schedule_once(lambda dt, t=piece: self._speak_add(t))
        visible = full.split("[[")[0]
        rest = visible[spoken_upto:].strip()
        if rest:
            self._spoke_stream = True
            Clock.schedule_once(lambda dt, t=rest: self._speak_add(t))
        if not full.strip():
            raise Exception("empty stream")
        return full.strip()

    def _ai_done(self, kind, question, answer, err, source="main", actions=()):
        # server messages (app band / block / limit) are shown and spoken as-is
        if err and err.startswith("AFFI:"):
            return super()._ai_done("chat", question, err[5:], None, source, [])
        return super()._ai_done(kind, question, answer, err, source, actions)

    # ---------- startup check + first-time notice ----------
    def on_start(self):
        super().on_start()
        if not self.server_on():
            return
        if not self.settings.get("notice_ok"):
            Clock.schedule_once(lambda dt: self.show_notice(), 1.0)
        else:
            self.check_server()
        Clock.schedule_interval(lambda dt: self.check_server(), 300)   # every 5 minutes

    def check_server(self):
        threading.Thread(target=self._check_server, daemon=True).start()

    def _check_server(self):
        try:
            with self._server_post("/hello", self.device_info(), timeout=15) as r:
                j = json.loads(r.read().decode("utf-8"))
            if j.get("ok"):
                Clock.schedule_once(lambda dt: self.hide_lock())
            else:
                msg = j.get("message", "AFFI abhi band hai.")
                Clock.schedule_once(lambda dt: self.show_lock(msg))
        except Exception:
            pass        # no internet: AI will not work anyway, keep the app open

    def show_notice(self):
        sheet = ModalView(size_hint=(0.94, None), height=dp(380), auto_dismiss=False,
                          background_color=(0, 0, 0, 0.7), background="")
        box = BoxLayout(orientation="vertical", padding=dp(16), spacing=dp(10))
        box.add_widget(make_label("AFFI mein khush aamdeed", 19, TEXT, bold=True, height=30))
        box.add_widget(make_label(
            "Aap ka naam, phone ka model, Android version aur roz ke sawalon ki "
            "ginti AFFI ke admin ko jati hai. Aap ki chat, photos, contacts aur "
            "location nahi jati.", 14, MUTED, height=110))
        name_in = TextInput(hint_text="Aap ka naam", multiline=False, font_size=sp(16),
                            size_hint_y=None, height=dp(48), background_color=CARD,
                            foreground_color=TEXT, hint_text_color=MUTED,
                            cursor_color=(*CYAN, 1), padding=(dp(12), dp(12)))
        box.add_widget(name_in)
        ok = PillButton("Theek hai, shuru karein", size_hint_y=None, height=dp(52))

        def go(*a):
            n = name_in.text.strip()
            if not n:
                name_in.hint_text = "Pehle apna naam likhein"
                return
            self.settings["name"] = n
            self.settings["notice_ok"] = True
            self.save_settings()
            try:
                self.name_lbl.text = n
            except Exception:
                pass
            sheet.dismiss()
            self.check_server()
        ok.bind(on_release=go)
        box.add_widget(ok)
        sheet.add_widget(box)
        sheet.open()

    def show_lock(self, message):
        """Full screen message: app is off, user blocked or waiting for approval."""
        if getattr(self, "lock_view", None):
            self.lock_lbl.text = message
            return
        self.listening_on = False
        try:
            self.stop_listening()
            if self.tts is not None:
                self.tts.stop()
        except Exception:
            pass
        view = ModalView(size_hint=(1, 1), auto_dismiss=False, background_color=BG,
                         background="")
        box = BoxLayout(orientation="vertical", padding=dp(24), spacing=dp(14))
        box.add_widget(Widget())
        box.add_widget(make_label("AFFI", 30, TEXT, bold=True, halign="center", height=50))
        self.lock_lbl = make_label(message, 16, MUTED, halign="center", height=120)
        box.add_widget(self.lock_lbl)
        again = PillButton("Dobara check karo", size_hint_y=None, height=dp(52))
        again.bind(on_release=lambda *a: self.check_server())
        box.add_widget(again)
        box.add_widget(Widget())
        view.add_widget(box)
        view.bind(on_dismiss=lambda *a: setattr(self, "lock_view", None))
        self.lock_view = view
        view.open()

    def hide_lock(self):
        view = getattr(self, "lock_view", None)
        if view:
            self.lock_view = None
            view.dismiss()
            self.listening_on = bool(self.settings.get("auto_mic", True))
            try:
                self.mic_btn.set_active(self.listening_on)
            except Exception:
                pass
            self.restart_listening()
