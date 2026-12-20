# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: SHARING THE APP WITH OTHER PEOPLE
#   - Updates come from the owner's download server (the code repo stays private):
#       page for people:  https://shutup.hness028.workers.dev
#       newest build no.: /version     newest APK: /apk
#   - Live voice call works for everyone with the OWNER's Gemini key: if a phone has
#     no key of its own, AFFI gets the owner's key from the server (kept only in
#     memory, never shown). A user's own key in Settings still wins.
#   - The owner can stop the key or updates for a phone from Cloudflare (BLOCK / HOLD).
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import threading

DL_SERVER = "https://shutup.hness028.workers.dev"


def _get(url, timeout=12):
    import ssl
    import urllib.request
    try:
        import certifi
        ctx = ssl.create_default_context(cafile=certifi.where())
    except Exception:
        ctx = ssl.create_default_context()
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 AFFI-App"})
    with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
        return r.read().decode("utf-8", "ignore").strip()


class AppPart43:

    def on_start(self):
        r = super().on_start()
        # updates: ask the owner's download server, not the private GitHub repo
        try:
            import affi_part20 as p20
            did = self.device_id() if hasattr(self, "device_id") else ""
            p20.VERSION_URL = DL_SERVER + "/version?uid=" + did
            p20.APK_URL = DL_SERVER + "/apk"
        except Exception:
            pass
        threading.Thread(target=self._p43_fetch_key, daemon=True).start()
        return r

    def _p43_fetch_key(self):
        try:
            did = self.device_id() if hasattr(self, "device_id") else ""
            k = _get(DL_SERVER + "/key?id=" + did)
            if len(k) >= 30 and " " not in k:
                self._p43_key = k
        except Exception:
            self._p43_key = getattr(self, "_p43_key", "")

    def _voice_key(self):
        own = ""
        try:
            own = super()._voice_key()
        except Exception:
            own = ""
        if own:
            return own
        k = getattr(self, "_p43_key", "")
        if not k:                      # not fetched yet: try once now (quick)
            self._p43_fetch_key()
            k = getattr(self, "_p43_key", "")
        return k or ""
