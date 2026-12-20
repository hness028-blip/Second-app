# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app.
from affi_base import *  # noqa
from affi_widgets import *  # noqa


def _jstr(x):
    """Java text -> Python str (pyjnius often already gives a str)."""
    if x is None:
        return ""
    if isinstance(x, str):
        return x
    try:
        return str(x.toString())
    except Exception:
        return str(x)


class AppPart4:
    def words_to_math(self, text):
        t = " " + text.lower() + " "
        for a, b in ((" into ", "*"), (" x ", "*"), (" times ", "*"), (" guna ", "*"),
                     (" multiply ", "*"), (" plus ", "+"), (" jama ", "+"),
                     (" minus ", "-"), (" divide by ", "/"), (" divided by ", "/"),
                     (" divide ", "/"), (" by ", "/"), (" taqseem ", "/"),
                     (" power ", "**"), (" percent of ", "/100*")):
            t = t.replace(a, b)
        t = t.replace("kitna hai", "").replace("kitne", "").replace("kya hai", "")
        t = t.replace("what is", "").replace("calculate", "").replace("=", "")
        t = t.replace("×", "*").replace("÷", "/").strip()
        if re.fullmatch(r"[\d\s\.\+\-\*/\(\)%]+", t or "x") and re.search(r"\d", t) \
                and re.search(r"[\+\-\*/%]", t):
            return " ".join(t.split())
        return None


    # =============== PHONE ACTIONS ===============
    def take_actions(self, answer):
        acts = []
        for raw in re.findall(r"\[\[\s*DO\s*:\s*(\{.*?\})\s*\]\]", answer, re.S):
            try:
                acts.append(json.loads(raw))
            except Exception:
                pass
        clean = re.sub(r"\[\[\s*DO\s*:.*?\]\]", "", answer, flags=re.S).strip()
        return clean, acts


    def do_action(self, a):
        kind = str(a.get("a", "")).lower()
        if kind == "open_app":
            if not self.open_any_app(str(a.get("name", ""))):
                self.say("Ye app phone mein nahi mili.")
        elif kind == "call":
            self.make_call(str(a.get("to", "")))
        elif kind == "sms":
            self.send_sms(str(a.get("to", "")), str(a.get("text", "")))
        elif kind == "whatsapp":
            self.send_whatsapp(str(a.get("to", "")), str(a.get("text", "")))
        elif kind == "alarm":
            self.set_alarm(int(a.get("hour", 7)), int(a.get("minute", 0)),
                           str(a.get("label", "AFFI alarm")))
        elif kind == "timer":
            self.set_timer(int(a.get("seconds", 60)), str(a.get("label", "AFFI reminder")))
        elif kind == "torch":
            self.torch(bool(a.get("on", True)))
        elif kind == "volume":
            self.set_volume(str(a.get("level", "up")))
        elif kind == "settings":
            self.open_settings_page(str(a.get("page", "main")))
        elif kind == "read_sms":
            self.read_sms(int(a.get("count", 3)))
        elif kind == "search":
            self.open_url("https://www.google.com/search?q=" +
                          urllib.parse.quote(str(a.get("q", ""))))
        elif kind == "youtube":
            self.open_url("https://www.youtube.com/results?search_query=" +
                          urllib.parse.quote(str(a.get("q", ""))))
        elif kind == "maps":
            self.open_url("https://www.google.com/maps/search/" +
                          urllib.parse.quote(str(a.get("q", ""))))
        elif kind == "home":
            self.go_home()
        elif kind == "calc":
            val = safe_calc(str(a.get("expr", "0")))
            self.heard_lbl.text = "> = " + fmt_num(val)


    # ---- android helpers ----
    def start_intent(self, intent):
        if not ANDROID:
            return False
        PythonActivity.mActivity.startActivity(intent)
        return True


    def intent_from_uri(self, uri):
        return Intent.parseUri(uri, 0)


    def open_url(self, url):
        if not ANDROID:
            return
        Uri = autoclass("android.net.Uri")
        self.start_intent(Intent(Intent.ACTION_VIEW, Uri.parse(url)))


    def load_apps(self):
        apps = {}
        if not ANDROID:
            return apps
        try:
            pm = PythonActivity.mActivity.getPackageManager()
            main = Intent(Intent.ACTION_MAIN)
            main.addCategory(Intent.CATEGORY_LAUNCHER)
            lst = pm.queryIntentActivities(main, 0)
            for i in range(lst.size()):
                ri = lst.get(i)
                label = _jstr(ri.loadLabel(pm))
                apps[label.lower()] = ri.activityInfo.packageName
        except Exception as e:
            self.heard_lbl.text = "> app list error: " + str(e)[:50]
        return apps


    def open_any_app(self, name):
        name = name.lower().strip()
        if not name:
            return False
        if self.app_list is None:
            self.app_list = self.load_apps()
        best = None
        for label, pkg in self.app_list.items():
            if label == name:
                best = (label, pkg)
                break
            if name in label or label in name:
                if best is None or len(label) < len(best[0]):
                    best = (label, pkg)
        if not best:
            for k, pkg in APPS.items():
                if k in name:
                    best = (k, pkg)
        if not best:
            return False
        self.open_app(best[0], best[1])
        return True


    def find_contact(self, who):
        """Returns (name, number) for a contact name, or the number itself."""
        digits = re.sub(r"[^\d+]", "", who)
        if len(digits) >= 7:
            return who, digits
        if not ANDROID:
            return None, None
        try:
            Phone = autoclass("android.provider.ContactsContract$CommonDataKinds$Phone")
            resolver = PythonActivity.mActivity.getContentResolver()
            cur = resolver.query(Phone.CONTENT_URI, [Phone.DISPLAY_NAME, Phone.NUMBER],
                                 Phone.DISPLAY_NAME + " LIKE ?", ["%" + who.strip() + "%"],
                                 None)
            found = None
            if cur is not None:
                while cur.moveToNext():
                    n = cur.getString(0)
                    num = cur.getString(1)
                    if found is None or (n and n.lower() == who.lower()):
                        found = (n, num)
                cur.close()
            return found if found else (None, None)
        except Exception as e:
            self.heard_lbl.text = "> contacts error: " + str(e)[:50]
            return None, None


    def make_call(self, who):
        name, num = self.find_contact(who)
        if not num:
            self.say("%s ka number contacts mein nahi mila." % who)
            return
        Uri = autoclass("android.net.Uri")
        try:
            self.start_intent(Intent(Intent.ACTION_CALL, Uri.parse("tel:" + num)))
        except Exception:
            self.start_intent(Intent(Intent.ACTION_DIAL, Uri.parse("tel:" + num)))


    def confirm(self, title, text, on_yes, yes_label="Haan, bhejo"):
        sheet = ModalView(size_hint=(0.92, None), height=dp(260),
                          background_color=(0, 0, 0, 0.6), background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(18), dp(14)), spacing=dp(10))
        box.add_widget(make_label(title, 19, TEXT, bold=True, height=30))
        box.add_widget(make_label(text, 15, TEXT))
        row = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        no = PillButton("Cancel")
        yes = PillButton(yes_label)
        no.bind(on_release=lambda *a: sheet.dismiss())
        yes.bind(on_release=lambda *a: (sheet.dismiss(), on_yes()))
        row.add_widget(no)
        row.add_widget(yes)
        box.add_widget(row)
        sheet.add_widget(box)
        sheet.open()


    def send_sms(self, who, text):
        name, num = self.find_contact(who)
        if not num:
            self.say("%s ka number nahi mila." % who)
            return
        if not text:
            self.say("Kya likhna hai %s ko?" % who)
            return

        def go():
            try:
                SmsManager = autoclass("android.telephony.SmsManager")
                SmsManager.getDefault().sendTextMessage(num, None, text, None, None)
                self.say("Message bhej diya.")
            except Exception:
                Uri = autoclass("android.net.Uri")
                it = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:" + num))
                it.putExtra("sms_body", text)
                self.start_intent(it)
        self.confirm("SMS bhejun?", "%s (%s):\n%s" % (name or who, num, text), go)


    def send_whatsapp(self, who, text):
        name, num = self.find_contact(who)
        if not num:
            self.say("%s ka number contacts mein nahi mila." % who)
            return
        d = re.sub(r"\D", "", num)
        if d.startswith("00"):
            d = d[2:]
        elif d.startswith("0"):
            d = "92" + d[1:]                     # Pakistan country code
        self.open_url("https://wa.me/%s?text=%s" % (d, urllib.parse.quote(text or "")))


    def set_alarm(self, hour, minute, label):
        uri = ("intent:#Intent;action=android.intent.action.SET_ALARM;"
               "i.android.intent.extra.alarm.HOUR=%d;i.android.intent.extra.alarm.MINUTES=%d;"
               "S.android.intent.extra.alarm.MESSAGE=%s;"
               "B.android.intent.extra.alarm.SKIP_UI=true;end"
               % (hour, minute, urllib.parse.quote(label, safe="")))
        self.start_intent(self.intent_from_uri(uri))


    def set_timer(self, seconds, label):
        uri = ("intent:#Intent;action=android.intent.action.SET_TIMER;"
               "i.android.intent.extra.alarm.LENGTH=%d;"
               "S.android.intent.extra.alarm.MESSAGE=%s;"
               "B.android.intent.extra.alarm.SKIP_UI=true;end"
               % (max(1, seconds), urllib.parse.quote(label, safe="")))
        self.start_intent(self.intent_from_uri(uri))


    def torch(self, on):
        if not ANDROID:
            return
        cm = PythonActivity.mActivity.getSystemService("camera")
        ids = cm.getCameraIdList()
        cm.setTorchMode(ids[0], bool(on))


    def set_volume(self, level):
        if not ANDROID:
            return
        am = PythonActivity.mActivity.getSystemService("audio")
        music = 3
        level = level.lower()
        if level == "up":
            am.adjustStreamVolume(music, 1, 1)
        elif level == "down":
            am.adjustStreamVolume(music, -1, 1)
        elif level == "mute":
            am.adjustStreamVolume(music, -100, 1)
        else:
            mx = am.getStreamMaxVolume(music)
            pct = 100 if level == "max" else max(0, min(100, int(re.sub(r"\D", "", level) or 50)))
            am.setStreamVolume(music, int(mx * pct / 100), 1)


    def open_settings_page(self, page):
        action = SETTINGS_PAGES.get(page.lower(), "android.settings.SETTINGS")
        try:
            self.start_intent(Intent(action))
        except Exception:
            self.start_intent(Intent("android.settings.SETTINGS"))


    def read_sms(self, count=3):
        if not ANDROID:
            return
        try:
            Uri = autoclass("android.net.Uri")
            resolver = PythonActivity.mActivity.getContentResolver()
            cur = resolver.query(Uri.parse("content://sms/inbox"), ["address", "body"],
                                 None, None, "date DESC")
            msgs = []
            if cur is not None:
                while cur.moveToNext() and len(msgs) < max(1, min(count, 10)):
                    msgs.append((cur.getString(0), cur.getString(1)))
                cur.close()
            self.last_sms = msgs
            if not msgs:
                self.say("Koi naya message nahi hai.")
                return
            text = " ".join("%s ne likha: %s." % (a, b[:120]) for a, b in msgs)
            self.say(text)
            if self.chat_open:
                self.add_bubble("ai", "\n\n".join("%s:\n%s" % m for m in msgs))
        except Exception as e:
            self.say("Messages padhne ki permission nahi mili.")
            self.heard_lbl.text = "> sms error: " + str(e)[:50]


    def go_home(self):
        if not ANDROID:
            return
        it = Intent(Intent.ACTION_MAIN)
        it.addCategory(Intent.CATEGORY_HOME)
        it.setFlags(0x10000000)          # FLAG_ACTIVITY_NEW_TASK
        self.start_intent(it)


    # ---------- helpers for code / websites ----------
    def extract_code(self, answer):
        m = re.search(r"```[a-zA-Z0-9+#-]*\n(.*?)```", answer, re.S)
        return m.group(1).strip() if m else answer


    def extract_html(self, answer):
        m = re.search(r"```(?:html)?\n(.*?)```", answer, re.S)
        html = m.group(1) if m else answer
        i = html.lower().find("<!doctype")
        return html[i:] if i >= 0 else html


    def save_site(self, html):
        name = "affi_site_" + datetime.datetime.now().strftime("%Y%m%d_%H%M%S") + ".html"
        if not ANDROID:
            return None
        try:
            ContentValues = autoclass("android.content.ContentValues")
            MediaColumns = autoclass("android.provider.MediaStore$MediaColumns")
            Downloads = autoclass("android.provider.MediaStore$Downloads")
            resolver = PythonActivity.mActivity.getContentResolver()
            cv = ContentValues()
            cv.put(MediaColumns.DISPLAY_NAME, name)
            cv.put(MediaColumns.MIME_TYPE, "text/html")
            cv.put(MediaColumns.RELATIVE_PATH, "Download/AFFI")
            uri = resolver.insert(Downloads.EXTERNAL_CONTENT_URI, cv)
            out = resolver.openOutputStream(uri)
            out.write(html.encode("utf-8"))
            out.close()
            return "Download/AFFI/" + name
        except Exception:
            try:
                with open(os.path.join(self.user_data_dir, name), "w", encoding="utf-8") as f:
                    f.write(html)
            except Exception:
                pass
            return None


    @run_on_ui_thread
    def show_html(self, html):
        if not ANDROID:
            return
        activity = PythonActivity.mActivity
        if self.webview is None:
            self.webview = WebView(activity)
            self.webview.getSettings().setJavaScriptEnabled(True)
            activity.addContentView(self.webview, LayoutParams(-1, -1))
        self.webview.setVisibility(0)
        self.webview_open = True
        self.webview.loadDataWithBaseURL(None, html, "text/html", "utf-8", None)


    @run_on_ui_thread
    def hide_html(self):
        if self.webview is not None:
            self.webview.setVisibility(8)
            self.webview.loadUrl("about:blank")
        self.webview_open = False


