# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: UPDATES
#   - Every time AFFI opens she checks GitHub for a newer build.
#   - If there is one she tells you: "Naya update aaya hai".
#   - Say or type "update" / "update karo" / "app update" -> the new AFFI
#     downloads; tap it when it finishes and press Install (installs on top,
#     your settings and keys stay).
#   - "update check" -> checks again now and tells you your build number.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import threading

REPO = "hness028-blip/affi"
VERSION_URL = "https://github.com/%s/releases/latest/download/version.txt" % REPO
APK_URL = "https://github.com/%s/releases/latest/download/AFFI.apk" % REPO

try:
    from affi_build import BUILD as MY_BUILD
except Exception:
    MY_BUILD = 0

_UPDATE_WORDS = ("update", "update karo", "update kar do", "app update", "affi update",
                 "update do", "naya update", "اپڈیٹ", "اپڈیٹ کرو", "اپ ڈیٹ", "اپ ڈیٹ کرو",
                 "अपडेट", "अपडेट करो")
_CHECK_WORDS = ("update check", "check update", "update hai", "koi update hai",
                "version", "build number")


def _fetch_latest():
    import ssl
    import urllib.request
    try:
        import certifi
        ctx = ssl.create_default_context(cafile=certifi.where())
    except Exception:
        ctx = ssl.create_default_context()
    req = urllib.request.Request(VERSION_URL, headers={"User-Agent": "AFFI-App"})
    with urllib.request.urlopen(req, timeout=15, context=ctx) as r:
        return int(r.read().decode("utf-8", "ignore").strip() or 0)


class AppPart20:

    def on_start(self):
        r = super().on_start()
        Clock.schedule_once(lambda dt: self._p20_check(quiet=True), 6)
        return r

    def _p20_check(self, quiet=False):
        def work():
            try:
                latest = _fetch_latest()
            except Exception as e:
                latest = None
                err = str(e)[:60]
            else:
                err = ""
            Clock.schedule_once(lambda dt: self._p20_result(latest, err, quiet))
        threading.Thread(target=work, daemon=True).start()

    def _p20_result(self, latest, err, quiet):
        self._p20_latest = latest or 0
        if latest is None:
            if not quiet:
                self.say("Update check nahi ho saka, internet dekhein. (%s)" % err)
            return
        if latest > MY_BUILD:
            self.say("Naya update aaya hai, build %d. 'Update' bolein to main download kar dun."
                     % latest)
        elif not quiet:
            self.say("AFFI bilkul naya hai, build %d. Koi update nahi." % MY_BUILD)

    def _p20_download(self):
        try:
            self.open_url(APK_URL)
            self.say("Naya AFFI download ho raha hai. Download khatam ho to us par tap karein "
                     "aur Install dabayein.")
        except Exception as e:
            self.say("Update download nahi khula: %s" % str(e)[:60])

    def run_command(self, text, original=None):
        t = (text or "").lower().strip(" .!?،")
        if t in _CHECK_WORDS:
            self._p20_check(quiet=False)
            return
        if t in _UPDATE_WORDS:
            self._p20_download()
            return
        return super().run_command(text, original)
