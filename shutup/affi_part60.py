# -*- coding: utf-8 -*-
# Part 60: English on screen.
#   Every label, button, title and hint that ShutUp shows is turned into English.
#   Only what is SHOWN changes - spoken commands in Urdu / Roman Urdu keep working,
#   and spoken replies stay in the language you speak.
#   How: Kivy Label (and so every Button), TextInput hints and Popup titles pass
#   their text through EN() below. Exact screen strings are swapped, strings with
#   numbers/names (%s, %d) are matched by pattern, and a few "prefix: value" lines
#   keep their value. Anything not in the list (e.g. AI answers) is left as it is.

import re

EN_MAP = {
    # ---------- home / chat ----------
    "Type: website banao / code likho / koi baat": "Type: make a website / write code / just chat",
    "> upar Key dabaa ke Gemini key daaliye": "> Tap Key at the top and add your Gemini key",
    "> AFFI mute: ab sirf likh ke jawab degi": "> Muted: replies will be text only",
    "> AFFI unmute: ab bol ke jawab degi": "> Unmuted: replies will be spoken",
    "AFFI start nahi ho payi. Is screen ka screenshot bhejein:": "ShutUp could not start. Please send a screenshot of this screen:",
    "> soch raha hoon...": "> Thinking...",
    "> website ban rahi hai, 1 minute...": "> Building the website, 1 minute...",
    "> code likh raha hoon...": "> Writing code...",
    "AFFI likh rahi hai...": "Typing...",
    "Picture lag gayi - sawal likhein ya seedha Send dabayein": "Picture added - type a question or just tap Send",
    "Kya banana hai? jaise: calculator app, login page, snake game, restaurant ki website...": "What should I build? e.g. calculator app, login page, snake game, restaurant website...",
    "Bana raha hoon, thoda sabar...": "Building, please wait...",
    "Behtar bana raha hoon...": "Improving it...",
    "> code copy ho gaya": "> Code copied",
    "> pehle likhiye kya banana hai": "> First type what to build",
    "> preview sirf HTML / website ka hota hai": "> Preview works only for HTML / websites",
    "Abhi koi code save nahi hua.": "No code saved yet.",
    "Chat saaf ho gayi. Nayi baat shuru karein?": "Chat cleared. Start a new chat?",
    "Website tayyar hai. Band karne ke liye back dabaiye.": "Website ready. Press back to close.",
    "Code tayyar hai.": "Code ready.",
    "Picture sirf phone pe chunn sakte hain.": "Pictures can only be picked on the phone.",
    "ye file picture nahi lag rahi": "This file doesn't look like a picture",
    "AFFI - ShutUp ne banayi hai": "AFFI - made by ShutUp",
    "AFFI tayyar hai": "ShutUp is ready",
    "Live - baat karein...": "Live - talk now...",
    "Tool mein error aaya.": "The tool had an error.",
    "Ek tool chuniye": "Pick a tool",
    "Copy ho gaya": "Copied",
    "Ho gaya": "Done",
    "koi nahi": "none",
    "Banao": "Create",
    "Likho": "Write",
    "Kholo": "Open",
    "kholo": "open",
    "Dekho": "View",
    "Shuru karein": "Start",
    "Dobara check": "Check again",
    "Check ho raha hai...": "Checking...",
    "Test ho raha hai...": "Testing...",
    "dhoond rahi hoon...": "Searching...",
    "Line wapas jor rahi hoon...": "Reconnecting...",
    "Pehle kuch likhein": "Type something first",
    # ---------- listening / mic status ----------
    "Boliye, sun rahi hoon...": "LISTENING",
    "Sun rahi hoon...": "LISTENING",
    "Sun rahi hoon (Gemini) - boliye...": "LISTENING (Gemini)",
    "Sun rahi hoon... ('AFFI' bol kar baat karein)": "LISTENING - say 'AFFI' to talk",
    "Jaag rahi hoon - boliye...": "LISTENING",
    "So rahi hoon - 'AFFI' bol kar jagayen": "Sleeping - say 'AFFI' to wake me",
    "> So rahi hoon - 'AFFI' bol kar jagayen": "> Sleeping - say 'AFFI' to wake me",
    "> (suna, jawab nahi diya - 'AFFI' nahi bola): ": "> (heard, not answered - 'AFFI' not said): ",
    "Mic phans gaya tha - dobara shuru kar rahi hoon": "Mic was stuck - restarting it",
    "Mic zabaan load ho rahi hai...": "Loading mic language...",
    "> ye zabaan mic pe nahi chali, English (India) laga di": "> This language didn't work on the mic, switched to English (India)",
    "Speech service nahi mili": "Speech service not found",
    "> Google app install / update karein (mic ke liye)": "> Install / update the Google app (needed for the mic)",
    "> Ji, boliye...": "> Yes, go ahead...",
    "> Notification band hai: Settings > Apps > AFFI > Notifications On": "> Notifications are off: Settings > Apps > ShutUp > Notifications On",
    "internet nahi": "no internet",
    "kuch suna nahi": "didn't hear anything",
    "samajh nahi aaya": "didn't understand",
    "mic permission nahi": "no mic permission",
    "zabaan support nahi": "language not supported",
    "zabaan download nahi": "language not downloaded",
    # ---------- voice / tts ----------
    "Is zabaan ki awaaz phone mein nahi - TTS settings se download karein": "This language's voice isn't on the phone - download it in TTS settings",
    "Awaaz error: ": "Voice error: ",
    "Media awaaz 0 hai - volume barhaein": "Media volume is 0 - turn the volume up",
    "Awaaz test": "Voice test",
    "Awaaz test karo": "Test voice",
    "Awaaz": "Voice",
    "AFFI ki awaaz": "Assistant voice",
    "Phone ki awaaz": "Phone voice",
    "Gemini awaaz ki key": "Gemini voice key",
    "Gemini wali awaaz ke liye 'voice key' chahiye": "The Gemini voice needs a 'voice key'",
    "> awaaz: ": "> voice: ",
    # ---------- keys ----------
    "Key yahan paste karein (AIza...)": "Paste the key here (AIza...)",
    "Apni Gemini key (backup)": "Your own Gemini key (backup)",
    "Key badlo / Test karo": "Change key / Test",
    "Clipboard khaali hai. Pehle key copy karein.": "Clipboard is empty. Copy the key first.",
    "Key bahut chhoti hai, poori paste karein.": "Key is too short, paste the whole key.",
    "> key save ho gayi": "> Key saved",
    "Save nahi hui. Screenshot bhejein.": "Not saved. Please send a screenshot.",
    "Pehle key save karein.": "Save the key first.",
    "Key sirf is phone mein save hoti hai.": "The key is saved only on this phone.",
    "Pehle upar Key button dabaa ke Gemini ki key daaliye.": "First tap the Key button at the top and add a Gemini key.",
    "> key save nahi hui: ": "> Key not saved: ",
    "Key copy karein, phir Paste dabayein, phir Save.": "Copy the key, tap Paste, then Save.",
    "Ye key poori nahi - dobara paste karein": "This key is incomplete - paste it again",
    "> theek hai: ": "> OK: ",
    # ---------- settings ----------
    "Badalne ke baad app band karke dobara kholiye": "After changing, close and reopen the app",
    "Sunne ki zabaan": "Listening language",
    "Mic aapki baat kis zabaan mein samjhe": "Which language the mic should understand",
    "Bolne ki speed": "Speaking speed",
    "Jawab bol ke sunaye?": "Speak replies aloud?",
    "Jawab bol kar sunaye": "Speak replies aloud",
    "App khulte hi mic on ho?": "Turn on mic when the app opens?",
    "App khulte hi mic on": "Mic on when app opens",
    "Yaadein": "Memories",
    "Sab mitao": "Clear all",
    "> saari yaadein mit gayin": "> All memories cleared",
    "Baat-cheet ki history": "Chat history",
    "Chat history mitao": "Clear chat history",
    "> chat history mit gayi": "> Chat history cleared",
    "Self Test (sab check karo)": "Self test (check everything)",
    "Self test (sab check)": "Self test (check everything)",
    "AFFI ko yaad hai": "What I remember",
    "Abhi kuch yaad nahi.": "Nothing saved yet.",
    "Setup / Permissions (ek ek tap)": "Setup / Permissions (one tap each)",
    "Live call (Gemini real-time)": "Live call (Gemini real-time)",
    "Ruk kar intezar (pause)": "Pause wait",
    "Sirf 'AFFI' bolne par jawab": "Answer only after 'AFFI'",
    "Screen band par bhi sunna": "Listen with screen off",
    "Gemini kaan (behtar sunna)": "Gemini ear (better hearing)",
    "Termux: install/output screen par dikhao": "Termux: show install/output on screen",
    "Floating bubble": "Floating bubble",
    "Theme / rang": "Theme / colour",
    "Har baar naya rang": "New colour every time",
    "Mood (andaaz)": "Mood (style)",
    "Aapka naam": "Your name",
    "Saare tools": "All tools",
    "Update check": "Check for updates",
    "Halka": "Low",
    "Tez": "High",
    "Pulcherrima (larki, tez)": "Pulcherrima (female, fast)",
    "Font badal diya. App band karke dobara kholein.": "Font changed. Close and reopen the app.",
    # ---------- tools ----------
    "Photo se text": "Text from photo",
    "Tasveer banao": "Create picture",
    "Password banao": "Create password",
    "Meri SIMs (CNIC)": "My SIMs (CNIC)",
    "Meri SIMs (PTA 668)": "My SIMs (PTA 668)",
    "Merge (jodo)": "Merge",
    "Split (pages nikalo)": "Split pages",
    "Compress (halka)": "Compress",
    "Pages (jaise 1-3,5) - Split / Delete / Rotate ke liye. Khaali = saare pages.": "Pages (e.g. 1-3,5) for Split / Delete / Rotate. Empty = all pages.",
    "Mausam (weather)": "Weather",
    "Namaz times": "Prayer times",
    "Umar (age)": "Age",
    "Yaad (memory)": "Memory",
    "Waqt / Tarikh": "Time / Date",
    "Din baqi": "Days left",
    "Khabrein": "News",
    "Lafzon mein": "In words",
    "Termux kholo": "Open Termux",
    "Last code chalao": "Run last code",
    "Termux mein chala": "Run in Termux",
    "README commands chalao": "Run README commands",
    "command likhein, e.g. pkg install git": "type a command, e.g. pkg install git",
    "Termux tayyar hai": "Termux is ready",
    "allow-external-apps band hai - 'Fix setup' dabayein": "allow-external-apps is off - tap 'Fix setup'",
    "Termux jawab nahi de raha - Termux ek dafa khol kar band karein": "Termux is not responding - open Termux once and close it",
    "(abhi koi command nahi)": "(no command yet)",
    "Call forwarding check - koi aap ki calls aage to nahi bhej raha": "Call forwarding check - is anyone forwarding your calls",
    "Saari call forwarding band karein (security)": "Turn off all call forwarding (security)",
    "Samsung screen / speaker test (sirf Samsung)": "Samsung screen / speaker test (Samsung only)",
    "Apna CNIC likhein (dash ke baghair). PTA ka official SMS 668 par jayega. Ya website: cnic.sims.pk": "Type your CNIC (no dashes). PTA's official SMS goes to 668. Or website: cnic.sims.pk",
    "Tap karein - dialer khulega, call aap khud dabayein.": "Tap - the dialer opens, you press call yourself.",
    "SMS bhejo": "Send SMS",
    "WiFi check sirf phone par chalta hai.": "WiFi check works only on the phone.",
    "WiFi band hai.": "WiFi is off.",
    "WiFi on hai lekin kisi network se juda nahi.": "WiFi is on but not connected to any network.",
    "Ye sirf phone par chalta hai.": "This works only on the phone.",
    "Koi app teeno ijazat ke saath nahi mili. Phone theek lag raha hai.": "No app has all three permissions. The phone looks fine.",
    "Theek hai, list mein daal diya.": "OK, added to the list.",
    "List khaali hai.": "The list is empty.",
    "Khatam: ": "Done: ",
    "Shabash, ye kaam ho gaya.": "Well done, task completed.",
    "Ye kaam list mein nahi mila.": "That task is not in the list.",
    "Kya likhna hai (word / line)": "What to write (word / line)",
    "Aaj ka plan": "Today's plan",
    "Aaj ki dua": "Today's dua",
    "Mood": "Mood",
    "Delete par clock app khul sakti hai - wahan bhi alarm band kar dein.": "Deleting may open the Clock app - turn the alarm off there too.",
    "Koi reminder nahi. Kahein: '5 baje yaad dilana doodh lana'": "No reminders. Say: 'remind me at 5 to buy milk'",
    "Detail nahi mili: ": "Details not found: ",
    "Gallery nahi khuli: ": "Gallery didn't open: ",
    "Picture nahi lagi: ": "Picture not added: ",
    # ---------- accessibility / agent ----------
    "> Accessibility wala hissa is APK mein nahi hai.": "> Accessibility part is not in this APK.",
    "> Pehle AFFI ko Accessibility mein On karein - likhein: accessibility": "> First turn ShutUp on in Accessibility - type: accessibility",
    "> Accessibility mein 'AFFI' chunein aur On karein. Band ho to pehle App info > 3 dots > Allow restricted settings.": "> In Accessibility pick 'ShutUp' and turn it On. If blocked: App info > 3 dots > Allow restricted settings.",
    "> Accessibility mein AFFI on karein": "> Turn ShutUp on in Accessibility",
    "Pehle Accessibility mein AFFI on karein (likhein: accessibility)": "First turn ShutUp on in Accessibility (type: accessibility)",
    "Agent shuru: ": "Agent started: ",
    "Agent rok diya.": "Agent stopped.",
    "Agent pehle se kaam kar raha hai. 'ruko' bolein to ruk jayega.": "Agent is already working. Say 'ruko' to stop it.",
    "Agent khatam.": "Agent finished.",
    "Aise likhein: agent whatsapp pe Ali ko salam bhejo": "Type like: agent whatsapp pe Ali ko salam bhejo",
    "> Saari permissions di ja chuki hain.": "> All permissions are granted.",
    # ---------- owner / users / pin ----------
    "PIN save karo": "Save PIN",
    "Naya PIN banayein (4+ digit)": "Create a new PIN (4+ digits)",
    "Kam se kam 4 digit": "At least 4 digits",
    "Password ghalat hai": "Wrong password",
    "Nahi hua": "Failed",
    "Aap ka access band hai. Owner se baat karein.": "Your access is blocked. Contact the owner.",
    "Is user ka note (jaise: Ali, Lahore)": "Note for this user (e.g. Ali, Lahore)",
    "[color=ffd54a]YEH AAP KA PHONE[/color]   ": "[color=ffd54a]THIS IS YOUR PHONE[/color]   ",
    "[color=888888]Note: (khaali - Note dabayein)[/color]": "[color=888888]Note: (empty - tap Note)[/color]",
    "Abhi koi user nahi.": "No users yet.",
    "API key banane ka page": "Create API key page",
    "Woh OWNER_PASS jo second-ai server par rakha hai": "The OWNER_PASS set on the second-ai server",
    "Claude soch raha hai...": "Claude is thinking...",
    "Claude se poocho...": "Ask Claude...",
    "Aakhri jawab copy ho gaya": "Last answer copied",
    "> Claude aur Gemini dono soch rahe hain...": "> Claude and Gemini are both thinking...",
    "Claude ka code: ": "Claude's code: ",
    "PIN dobara": "PIN again",
    "4 se 8 number ka PIN": "PIN of 4 to 8 digits",
    "Dono PIN ek jaise nahi": "The two PINs don't match",
    "> Phone baj raha hai - 'bas' ya 'mil gaya' bolein": "> Phone is ringing - say 'bas' or 'mil gaya'",
    "Error / ruk gaya  (%ds)": "Error / stopped  (%ds)",
    # ---------- setup wizard ----------
    "Aap ki awaaz sunne ke liye": "To hear your voice",
    "Reminder aur 'ShutUp sun rahi hai' dikhane ke liye": "To show reminders and 'ShutUp is listening'",
    "Doosri apps ke upar dikhna": "Display over other apps",
    "Kahin se bhi ShutUp khulne aur app lock ke liye": "To open ShutUp from anywhere and for App Lock",
    "Screen parhne, click, copy-paste aur apps chalane ke liye": "To read the screen, tap, copy-paste and control apps",
    "Battery: kabhi band na ho": "Battery: never stop",
    "App band hone par bhi ShutUp chalti rahe": "Keep ShutUp running even when closed",
    "Auto start / background": "Auto start / background",
    "Phone company ka apna page (Oppo, Xiaomi, Vivo...)": "Your phone maker's own page (Oppo, Xiaomi, Vivo...)",
    "SMS, contacts, call": "SMS, contacts, calls",
    "Message, call aur SMS wali location ke liye": "For messages, calls and locations from SMS",
    "Mausam, namaz times aur maps ke liye": "For weather, prayer times and maps",
    "Camera aur photos": "Camera and photos",
    "Photo se text aur tasveerein ke liye": "For text from photos and pictures",
    "Roshni (brightness) waghera bol kar badalne ke liye": "To change brightness etc. by voice",
    "App lock ke liye (kaun si app khuli hai)": "For App Lock (which app is open)",
    "Download ki hui apps install karne ke liye": "To install downloaded apps",
    "Termux mein command chalane ke liye (agar Termux hai)": "To run commands in Termux (if installed)",
    "Doosri apps ke upar": "Display over other apps",
}

# strings with values inside (%s / %d / %ds ...). Same order of values in English.
EN_PATTERNS = {
    "AFFI ko %d baatein yaad hain": "I remember %d things",
    "Yaadein (%d)": "Memories (%d)",
    "> zabaan: %s (awaaz: %s)": "> language: %s (voice: %s)",
    "> %s band kar di": "> %s turned off",
    "Awaaz error (TTS %s)": "Voice error (TTS %s)",
    "Font size %d%%. Poora asar app dobara kholne par.": "Font size %d%%. Full effect after reopening the app.",
    "WiFi signal %s hai. Security %s.": "WiFi signal is %s. Security %s.",
    "'%s' app nahi mili.": "'%s' app not found.",
    "> '%s' app nahi mili.": "> '%s' app not found.",
    "%s ke paas: %s": "%s has: %s",
    "%s ke paas %s ki ijazat hai.": "%s has %s permission.",
    "%s ke paas koi khaas ijazat nahi.": "%s has no special permissions.",
    "%d apps ke paas camera, mic aur location teeno hain. List screen par hai.": "%d apps have camera, mic and location. The list is on screen.",
    "Add ho gaya: %s (%d kaam)": "Added: %s (%d tasks)",
    "Aapke %d kaam hain. ": "You have %d tasks. ",
    "Gemini awaaz nahi mili (%s)": "Gemini voice not available (%s)",
    "> mic ko %s nahi mili - Google app update karein, ya 'english' bolein": "> mic doesn't have %s - update the Google app, or say 'english'",
    "> Key save ho gayi (%s...%s). Ab Gemini wali awaaz.": "> Key saved (%s...%s). Gemini voice is on.",
    "> %s khol rahi hoon": "> Opening %s",
    "> mic error %d - mic dobara bana diya": "> mic error %d - mic restarted",
    "> %s mic nahi chala, ab %s mic": "> %s mic didn't work, now %s mic",
    "README nahi mila: %s": "README not found: %s",
    "%d dafa likha gaya  (%d harf)": "Written %d times  (%d characters)",
    "Chal raha hai...  %ds": "Running...  %ds",
    "Error / ruk gaya  (%ds)": "Error / stopped  (%ds)",
    "> %s la rahi hoon...": "> Getting %s...",
    "Khabar %d": "News %d",
    "%s ki %skhabrein": "%s %snews",
    "%d / %d ho gaye. Android ijazat sirf aap de sakte hain - har ek ek tap.": "%d / %d done. Only you can give Android permissions - one tap each.",
    "> theme '%s' agli baar app kholne pe lagegi": "> theme '%s' applies next time the app opens",
    "> soch raha hoon... (%s)": "> Thinking... (%s)",
    "Haan %s, bolo kya baat karni hai?": "Yes %s, what do you want to talk about?",
}

# lines that start with Roman Urdu and end with a value
EN_PREFIX = [
    ("Agent shuru: ", "Agent started: "),
    ("Claude ka code: ", "Claude's code: "),
    ("Awaaz error: ", "Voice error: "),
    ("Detail nahi mili: ", "Details not found: "),
    ("> theek hai: ", "> OK: "),
    ("> key save nahi hui: ", "> Key not saved: "),
    ("Khatam: ", "Done: "),
    ("Gallery nahi khuli: ", "Gallery didn't open: "),
    ("Picture nahi lagi: ", "Picture not added: "),
    ("> awaaz: ", "> voice: "),
    ("> (suna, jawab nahi diya - 'AFFI' nahi bola): ", "> (heard, not answered - 'AFFI' not said): "),
    ("Camera + mic + location teeno wali apps (", "Apps with camera + mic + location ("),
    ("AFFI ki koi file missing ya adhoori hai.", "A ShutUp file is missing or incomplete."),
]


def _to_regex(fmt):
    out, i = "", 0
    for m in re.finditer(r"%(?:%|[ds])", fmt):
        out += re.escape(fmt[i:m.start()])
        tok = m.group(0)
        out += "%" if tok == "%%" else ("(-?\\d+)" if tok == "%d" else "(.*?)")
        i = m.end()
    out += re.escape(fmt[i:])
    return re.compile("^" + out + "$", re.S)


_PATS = []
for _k, _v in EN_PATTERNS.items():
    try:
        _PATS.append((_to_regex(_k), _v))
    except Exception:
        pass


def _fill(fmt, vals):
    parts = re.split(r"(%%|%d|%s)", fmt)
    out, n = [], 0
    for p in parts:
        if p in ("%d", "%s"):
            out.append(vals[n] if n < len(vals) else "")
            n += 1
        elif p == "%%":
            out.append("%")
        else:
            out.append(p)
    return "".join(out)


_LOWER = {k.lower().strip(): v for k, v in EN_MAP.items()}


def EN(text):
    """Return the English screen text for a Roman Urdu UI string (else unchanged)."""
    try:
        if not isinstance(text, str) or not text or len(text) > 400:
            return text
        if text in EN_MAP:
            return EN_MAP[text]
        s = text.strip()
        if s in EN_MAP:
            return text.replace(s, EN_MAP[s])
        low = s.lower()
        if low in _LOWER and len(s) > 3:
            return text.replace(s, _LOWER[low])
        for rx, v in _PATS:
            m = rx.match(text)
            if m:
                return _fill(v, list(m.groups()))
        for a, b in EN_PREFIX:
            if text.startswith(a):
                return b + text[len(a):]
    except Exception:
        pass
    return text


# ---------------- hook Kivy widgets ----------------
def _install():
    try:
        from kivy.uix.label import Label
    except Exception:
        return
    if getattr(Label, "_p60_done", False):
        return
    Label._p60_done = True
    _orig = Label.__init__

    def _fix(inst, value):
        try:
            if getattr(inst, "_p60_busy", False):
                return
            new = EN(value)
            if new != value:
                inst._p60_busy = True
                try:
                    inst.text = new
                finally:
                    inst._p60_busy = False
        except Exception:
            pass

    def _init(self, *a, **kw):
        _orig(self, *a, **kw)
        try:
            _fix(self, self.text)
            self.fbind("text", _fix)
        except Exception:
            pass

    Label.__init__ = _init

    try:
        from kivy.uix.textinput import TextInput
        _ti = TextInput.__init__

        def _tfix(inst, value):
            try:
                new = EN(value)
                if new != value:
                    inst.hint_text = new
            except Exception:
                pass

        def _tinit(self, *a, **kw):
            _ti(self, *a, **kw)
            try:
                _tfix(self, self.hint_text)
                self.fbind("hint_text", _tfix)
            except Exception:
                pass

        TextInput.__init__ = _tinit
    except Exception:
        pass

    try:
        from kivy.uix.popup import Popup
        _pi = Popup.__init__

        def _pfix(inst, value):
            try:
                new = EN(value)
                if new != value:
                    inst.title = new
            except Exception:
                pass

        def _pinit(self, *a, **kw):
            _pi(self, *a, **kw)
            try:
                _pfix(self, self.title)
                self.fbind("title", _pfix)
            except Exception:
                pass

        Popup.__init__ = _pinit
    except Exception:
        pass


_install()


class AppPart60:
    """English screen text (see top of file). Voice commands are not touched."""

    def en(self, text):
        return EN(text)
