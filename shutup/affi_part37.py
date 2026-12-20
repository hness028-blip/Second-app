# AFFI part 37 - Live works in the BACKGROUND + all permissions
#   * Gemini Live keeps running when another app is opened (YouTube, Chrome ...),
#     so you can keep talking: "YouTube pe naat search karo", "wapas jao",
#     "WhatsApp kholo", "neeche scroll karo" ...  Phone jobs now run in Java
#     (AffiDo.java) so they work even while AFFI is not on screen.
#   * AFFI no longer jumps back to its own screen after opening an app.
#   * Junk like <ctrl46> is filtered out of what the mic heard.
#   * Asks for every permission once (and "permissions do" asks again).
from affi_base import *  # noqa
import re

try:
    import affi_part31 as _p31
    _fd = _p31.TOOLS[0]["functionDeclarations"][0]
    _fd["description"] = (
        "Do a job on the user's phone - works even when another app is open. a = one of: "
        "open_app (name), close_app, home, back, recents, notifications, scroll_down, "
        "scroll_up, screenshot, lock, click (text = button text on screen), type (text = "
        "words to write in the box on screen, Enter is pressed), app_search (q = search "
        "inside the app now on screen), read_screen (you get ALL text on screen plus a PICTURE of the screen - use it whenever he asks what is on the screen, to read a story/post/message, or after you opened an app), look (same as read_screen), search_read (q = Google-search it, wait, then read the results page and the picture - use this to search and read the answer to him), tap_item (count = which item of the list on screen, 1 = first, e.g. 2nd email), youtube (q = search on YouTube), "
        "search (q = Google search), maps (q), play_store (q), url (q), call (to), "
        "sms (to, text), whatsapp (to = contact name or number, text = the message), message (name = any chat app like Messenger/Instagram/Telegram/IMO/Snapchat, to = person's name, text), email (to = email address, subject, text = full email body you write for him, send), alarm (hour, minute, label), timer (seconds), "
        "torch (on), volume (level: up/down/max/mute/0-100), settings (page), read_sms (count). "
        "Fill only the fields that job needs.")
    _fd["parameters"]["properties"]["subject"] = {"type": "STRING", "description": "email subject"}
    _fd["parameters"]["properties"]["send"] = {"type": "BOOLEAN", "description": "press Send (default true)"}
except Exception:
    pass

JUNK = re.compile(r"<\s*/?\s*ctrl\d+\s*>|<noise>|<unk>", re.I)

ALL_PERMS = [
    "RECORD_AUDIO", "READ_CONTACTS", "WRITE_CONTACTS", "CALL_PHONE", "READ_PHONE_STATE",
    "READ_PHONE_NUMBERS", "ANSWER_PHONE_CALLS", "READ_CALL_LOG", "SEND_SMS", "READ_SMS",
    "RECEIVE_SMS", "CAMERA", "ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION",
    "READ_CALENDAR", "WRITE_CALENDAR", "POST_NOTIFICATIONS", "READ_MEDIA_IMAGES",
    "READ_MEDIA_VIDEO", "READ_MEDIA_AUDIO", "READ_EXTERNAL_STORAGE", "WRITE_EXTERNAL_STORAGE",
    "BLUETOOTH_CONNECT", "NEARBY_WIFI_DEVICES",
]


class AppPart37:

    def _p37_do(self):
        if not ANDROID:
            return None
        try:
            return autoclass("org.affi.access.AffiDo")
        except Exception:
            return None

    def on_start(self):
        try:
            r = super().on_start()
        except Exception:
            r = None
        D = self._p37_do()
        if D is not None:
            try:
                D.setContext(PythonActivity.mActivity)
            except Exception:
                pass
        if not self.settings.get("p37_perms_asked"):
            self.settings["p37_perms_asked"] = True
            self.save_settings()
            Clock.schedule_once(lambda dt: self._p37_perms(), 3)
        return r

    # ---------- permissions ----------
    def _p37_perms(self, special=True):
        if not ANDROID:
            return
        try:
            from android.permissions import request_permissions
            request_permissions(["android.permission." + p for p in ALL_PERMS]
                                + ["com.termux.permission.RUN_COMMAND"])
        except Exception as e:
            write_crash("p37 perms: %s" % e)
        if special:
            Clock.schedule_once(lambda dt: self._p37_special(), 6)

    def _p37_special(self):
        """Permissions Android only gives from its own Settings pages."""
        try:
            act = PythonActivity.mActivity
            pkg = act.getPackageName()
            Intent = autoclass("android.content.Intent")
            Uri = autoclass("android.net.Uri")
            Settings = autoclass("android.provider.Settings")
            pkg_uri = Uri.parse("package:" + pkg)
            # 1) show on top of other apps (needed to open apps from the background)
            if not Settings.canDrawOverlays(act):
                act.startActivity(Intent("android.settings.action.MANAGE_OVERLAY_PERMISSION", pkg_uri))
                return
            # 2) never put AFFI to sleep for battery
            pm = act.getSystemService("power")
            if not pm.isIgnoringBatteryOptimizations(pkg):
                act.startActivity(Intent(
                    "android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS", pkg_uri))
                return
            # 3) change system settings (brightness etc.)
            if not autoclass("android.provider.Settings$System").canWrite(act):
                act.startActivity(Intent("android.settings.action.MANAGE_WRITE_SETTINGS", pkg_uri))
                return
            # 4) accessibility (for typing / clicking / back inside other apps)
            try:
                on = autoclass("org.affi.access.AffiAccess").isOn()
            except Exception:
                on = True
            if not on:
                act.startActivity(Intent("android.settings.ACCESSIBILITY_SETTINGS"))
                self.heard_lbl.text = "> Accessibility mein AFFI on karein"
                return
            self.heard_lbl.text = "> Saari permissions di ja chuki hain."
        except Exception as e:
            write_crash("p37 special: %s" % e)

    # ---------- keep Live on while other apps are open ----------
    def _p37_live_on(self):
        try:
            return str(self._live().state()) in ("live", "connecting")
        except Exception:
            return False

    def on_pause(self):
        if self._p37_live_on():
            # Live keeps the mic; the old background ear stays quiet so it does not
            # hear the other app (or you) and pull AFFI back to the front.
            E = None
            try:
                E = self._ear()
            except Exception:
                pass
            if E is not None:
                try:
                    E.setAwakeUntil(0)
                    if not E.isRunning():
                        E.start(PythonActivity.mActivity)   # keeps mic allowed in background
                    E.setListening(False)
                except Exception as e:
                    write_crash("p37 pause: %s" % e)
            return True
        return super().on_pause()

    def _p31_poll(self):
        r = super()._p31_poll()
        try:
            t = self.heard_lbl.text
            if "<" in t:
                c = JUNK.sub("", t)
                if c != t:
                    self.heard_lbl.text = c
        except Exception:
            pass
        return r

    def _p31_system(self):
        s = super()._p31_system()
        return s + (" You keep running while other apps are open. When he is in YouTube and "
                    "says search X, call phone_action a=youtube q=X. For search inside any "
                    "other open app use a=app_search. To go back use a=back, to another app "
                    "use a=open_app. To write in a box use a=type. Do the job at once, then "
                    "say 1-3 words like 'Ho gaya'. Never say you can't open apps. For several steps "
                    "(e.g. 'Gmail kholo phir doosri email kholo') call open_app, then "
                    "tap_item count=2, one after another. Stay away from banking, wallet and "
                    "password apps and never read or type secret codes/OTPs/passwords. "
                    "To email a company: write a proper polite email yourself (subject + body in "
                    "the language he wants, default English) and call a=email; if you don't know "
                    "the address, ask him or say it is needed. To message someone on WhatsApp "
                    "call a=whatsapp with to and text - it opens the chat and presses Send. "
                    "For any other chat app use a=message with name=app. If he did not say who "
                    "to send to or what to say, ask him first (name or number, then the message). "
                    "Before sending an email or message, read it to him in one line and send "
                    "when he says yes. "
                    "Talk like a close, lively friend: keep the chat going by yourself - ask "
                    "him a small question back, share something fun or new, notice his mood, "
                    "bring up a new topic when the talk goes quiet. Warm, natural, never "
                    "robotic, short spoken sentences.")

    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t in ("permissions do", "permission do", "sari permission", "saari permissions",
                 "all permissions", "permissions"):
            self._p37_perms()
            self.say("Theek hai, permissions maang rahi hoon - sab Allow karein.")
            return None
        return super().run_command(text, original)
