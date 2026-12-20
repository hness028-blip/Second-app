# AFFI part 68 - ShutUp knows SHUTUP's voice chat apps (Second, Mehfil, SHUT UP Control):
#   when he asks about them (problems, coins, server, build, update...), ShutUp fetches the live
#   status from the shutup server (/health) and answers from it in plain words.
from affi_base import *  # noqa
import urllib.request

APPS_INFO = (
    " SHUTUP (the user) owns two voice-chat apps he built: 'Second' (voice rooms + live video) and "
    "'Mehfil' (voice rooms only), plus his private owner app 'SHUT UP Control'. When he asks about "
    "them, use the LIVE STATUS below to tell him what is working and what the problem is, in one or "
    "two short sentences, and what he should do. If the status shows no problem, say everything looks fine. "
)
APP_WORDS = ("mehfil", "महफ़िल", "महफिल", "second", "सेकंड", "control", "कंट्रोल", "coin", "कॉइन",
             "server", "सर्वर", "build", "बिल्ड", "update", "अपडेट", "app ka", "apps", "ऐप", "masla", "मसला",
             "error", "एरर", "problem", "प्रॉब्लम", "vip", "वीआईपी", "room", "रूम")


def _health():
    try:
        req = urllib.request.Request("https://shutup.hness028.workers.dev/health",
                                     headers={"User-Agent": "ShutUp-App"})
        with urllib.request.urlopen(req, timeout=8) as r:
            return r.read().decode("utf-8", "ignore")[:1500]
    except Exception as e:
        return "status server tak nahi pahunch saka: %s" % e


class AppPart68:

    def _call_gemini(self, key, system, contents, *a, **kw):
        try:
            last = ""
            for c in reversed(contents or []):
                if c.get("role") == "user":
                    last = " ".join(p.get("text", "") for p in c.get("parts", []) if isinstance(p, dict))
                    break
            low = last.lower()
            if any(w in low for w in APP_WORDS):
                system = (system or "") + APPS_INFO + " LIVE STATUS (just now):\n" + _health()
        except Exception:
            pass
        return super()._call_gemini(key, system, contents, *a, **kw)

    # ---- watcher: every 10 min ShutUp reads the server's live check by itself; when a NEW problem
    #      (a "MASLA" line) shows up it puts a phone notification and says it out loud. ----
    def on_start(self):
        r = None
        try:
            r = super().on_start()
        except AttributeError:
            pass
        try:
            import threading
            self._p68_seen = set()
            threading.Thread(target=self._p68_watch, daemon=True).start()
        except Exception:
            pass
        return r

    def _p68_watch(self):
        import time
        time.sleep(60)
        while True:
            try:
                txt = _health()
                bad = [l.strip() for l in txt.splitlines() if "MASLA" in l.upper()]
                new = [l for l in bad if l not in self._p68_seen]
                self._p68_seen = set(bad)              # a fixed problem can alert again if it returns
                if new:
                    msg = "Apps ka masla: " + " | ".join(new)[:300]
                    self._p68_notify(msg)
                    try:
                        Clock.schedule_once(lambda dt, m=msg: self.say(m), 0)
                    except Exception:
                        pass
            except Exception as e:
                try:
                    write_crash("p68 watch: " + str(e))
                except Exception:
                    pass
            time.sleep(600)

    def _p68_notify(self, text):
        if not ANDROID:
            return
        try:
            ctx = PythonActivity.mActivity
            sdk = autoclass("android.os.Build$VERSION").SDK_INT
            nm = ctx.getSystemService("notification")
            Builder = autoclass("android.app.Notification$Builder")
            if sdk >= 26:
                ch = autoclass("android.app.NotificationChannel")("affi_apps", "Apps ki khabar", 4)
                nm.createNotificationChannel(ch)
                b = Builder(ctx, "affi_apps")
            else:
                b = Builder(ctx)
            b.setSmallIcon(ctx.getApplicationInfo().icon)
            b.setContentTitle("ShutUp: apps ka masla")
            b.setContentText(text)
            b.setStyle(autoclass("android.app.Notification$BigTextStyle")().bigText(text))
            b.setAutoCancel(True)
            pm = ctx.getPackageManager()
            it = pm.getLaunchIntentForPackage(ctx.getPackageName())
            b.setContentIntent(autoclass("android.app.PendingIntent").getActivity(ctx, 68, it, 0x04000000 | 0x08000000))
            nm.notify(68, b.build())
        except Exception as e:
            write_crash("p68 notify: " + str(e))
