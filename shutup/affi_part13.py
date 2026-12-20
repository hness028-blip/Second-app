# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: SECURITY tools
#   "website check google.com"  -> is this link safe?
#   "password check <password>" -> strength + has it leaked? (Have I Been Pwned)
#   "password banao"            -> new strong password (copied)
#   "qr scan"                   -> opens Google Lens / camera
# Also (fixes):
#   apps list: 3 ways to read the phone's apps (new Android versions too)
#   "awaaz test"  -> checks the Gemini voice and shows the exact problem
#   "apps test"   -> shows how many apps AFFI can see, and any error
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
import hashlib
import random
import socket
import string
import threading
import time


class AppPart13:

    # ================= apps list (works on new Android too) =================
    def load_apps(self):
        apps, errors = {}, []
        if not ANDROID:
            return apps
        pm = PythonActivity.mActivity.getPackageManager()
        sdk = autoclass("android.os.Build$VERSION").SDK_INT

        def add(label, pkg):
            if label and pkg:
                apps[str(label).lower()] = str(pkg)

        # way 1: launcher apps
        try:
            main = autoclass("android.content.Intent")("android.intent.action.MAIN")
            main.addCategory("android.intent.category.LAUNCHER")
            if sdk >= 33:
                flags = autoclass("android.content.pm.PackageManager$ResolveInfoFlags").of(0)
                lst = pm.queryIntentActivities(main, flags)
            else:
                lst = pm.queryIntentActivities(main, 0)
            for i in range(lst.size()):
                try:
                    ri = lst.get(i)
                    add(_jstr(ri.loadLabel(pm)), ri.activityInfo.packageName)
                except Exception as e:
                    if len(errors) < 3:
                        errors.append("w1 item: " + str(e)[:80])
        except Exception as e:
            errors.append("w1: " + str(e)[:100])
        # way 2: installed packages that can be opened
        if len(apps) < 5:
            try:
                if sdk >= 33:
                    flags = autoclass("android.content.pm.PackageManager$PackageInfoFlags").of(0)
                    lst = pm.getInstalledPackages(flags)
                else:
                    lst = pm.getInstalledPackages(0)
                for i in range(lst.size()):
                    try:
                        pi = lst.get(i)
                        pkg = pi.packageName
                        if pm.getLaunchIntentForPackage(pkg) is None:
                            continue
                        add(_jstr(pm.getApplicationLabel(pi.applicationInfo)), pkg)
                    except Exception as e:
                        if len(errors) < 5:
                            errors.append("w2 item: " + str(e)[:80])
            except Exception as e:
                errors.append("w2: " + str(e)[:100])
        # way 3: the old way (other parts)
        if len(apps) < 5:
            try:
                old = super().load_apps() or {}
                apps.update(old)
            except Exception as e:
                errors.append("w3: " + str(e)[:100])
        self._apps_errors = errors
        if not apps and errors:
            write_crash("apps list:\n" + "\n".join(errors))
        return apps

    def _apps_test(self):
        self.app_list = self.load_apps()
        errs = getattr(self, "_apps_errors", [])
        names = ", ".join(sorted(self.app_list)[:15])
        self.show_text("Apps test", "%d apps mili\n\n%s\n\nErrors:\n%s"
                       % (len(self.app_list), names, "\n".join(errs) or "koi nahi"), copy=True)

    # ================= Gemini voice test =================
    def _voice_test(self):
        key = ""
        try:
            key = self._voice_key()
        except Exception:
            pass
        lines = ["Voice key: %s" % (("%s...%s (%d)" % (key[:4], key[-4:], len(key))) if key
                                    else "NAHI MILI - 'voice key' likh kar dobara daalein"),
                 "Gemini awaaz setting: %s" % self.settings.get("gemini_voice", True)]
        rest = getattr(self, "_gv_rest_until", 0) - time.time()
        if rest > 0:
            lines.append("Aaram par: %d minute (pichli baar Gemini ne mana kiya)" % (rest / 60))
        off = getattr(self, "_gv_off_until", 0) - time.time()
        if off > 0:
            lines.append("Band: %d minute" % (off / 60))
        if not key:
            self.show_text("Awaaz test", "\n".join(lines), copy=True)
            return
        lines.append("Gemini se awaaz mang raha hoon...")

        def work():
            try:
                path = self._gv_fetch(key, "Assalam o Alaikum, main AFFI hoon.")
                lines.append("KAMYAB: awaaz aa gayi (%d KB)" % (os.path.getsize(path) // 1024))
                self._gv_rest_until = 0
                self._gv_off_until = 0
                try:
                    self._gv_play(path)
                except Exception as e:
                    lines.append("Chalane mein error: " + str(e)[:100])
            except Exception as e:
                msg = " ".join(str(e).split())[:200]
                try:
                    body = e.read().decode("utf-8", "ignore")[:300]
                    msg += "\n" + body
                except Exception:
                    pass
                lines.append("GEMINI ERROR: " + msg)
                if "429" in msg:
                    lines.append("Matlab: aaj ki free had khatam. Kal phir chalegi.")
                elif "403" in msg or "401" in msg or "API key" in msg:
                    lines.append("Matlab: key ghalat hai ya band hai. Nayi key daalein.")
            finally:
                self._detach13()
            Clock.schedule_once(lambda dt: self.show_text("Awaaz test", "\n".join(lines),
                                                          copy=True))
        threading.Thread(target=work, daemon=True).start()

    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = (text or "").lower().strip()
        if t in ("awaaz test", "voice test", "awaz test", "آواز ٹیسٹ"):
            self._voice_test()
            return
        if t in ("apps test", "app test", "ایپس ٹیسٹ"):
            self._apps_test()
            return
        try:
            if self._p13_handle(t, raw):
                return
        except Exception as e:
            self._t13("Tool error: " + str(e)[:70], "Tool mein masla aaya.")
            return
        return super().run_command(text, original)

    def _t13(self, text, speak=None):
        def ui(dt):
            try:
                self.heard_lbl.text = "> " + text
            except Exception:
                pass
            try:
                self.say(speak or text)
            except Exception:
                pass
        Clock.schedule_once(ui)

    def _detach13(self):
        try:
            from jnius import detach
            detach()
        except Exception:
            pass

    def _p13_handle(self, t, raw):

        for w in ("website check ", "site check ", "link check ", "url check "):
            if t.startswith(w):
                url = raw.split(None, 2)[2] if len(raw.split()) > 2 else ""
                threading.Thread(target=self.website_check, args=(url,), daemon=True).start()
                self._t13("Website check ho rahi hai...")
                return True
        if t.startswith("password check "):
            pw = raw.split(None, 2)[2] if len(raw.split()) > 2 else ""
            threading.Thread(target=self.password_check, args=(pw,), daemon=True).start()
            self._t13("Password check ho raha hai...")
            return True
        if t in ("password banao", "password bana do", "new password", "password generate",
                 "strong password"):
            self.password_make()
            return True
        if t in ("qr scan", "qr code scan", "scan qr", "qr", "barcode scan"):
            self.qr_scan()
            return True
        return False
        return False

    # ================= security =================
    def website_check(self, url):
        try:
            url = (url or "").strip()
            if not url:
                self._t13("Aise likhein: website check example.com")
                return
            if "://" not in url:
                url = "https://" + url
            p = urllib.parse.urlparse(url)
            host = (p.hostname or "").lower()
            notes, risk = [], 0
            if re.match(r"^\d+\.\d+\.\d+\.\d+$", host):
                notes.append("Naam ki jagah IP address - shak wali baat")
                risk += 2
            if "xn--" in host or any(ord(c) > 127 for c in host):
                notes.append("Ajeeb huroof (nakli naam ho sakta hai)")
                risk += 2
            if host.count("-") >= 3 or host.count(".") >= 4:
                notes.append("Bohat lamba / ajeeb domain")
                risk += 1
            if host.split(".")[-1] in ("zip", "mov", "xyz", "top", "tk", "ml", "ga", "cf",
                                       "gq", "click", "work", "loan"):
                notes.append("Ye ending (.%s) aksar spam mein hoti hai" % host.split(".")[-1])
                risk += 1
            for brand in ("jazzcash", "easypaisa", "facebook", "google", "whatsapp",
                          "paypal", "hbl", "meezan", "instagram", "apple"):
                if brand in host and not (host == brand + ".com" or host.endswith("." + brand + ".com")
                                          or host.endswith(brand + ".com.pk")):
                    notes.append("'%s' ka naam hai magar asli site nahi lagti" % brand)
                    risk += 3
                    break
            try:
                socket.gethostbyname(host)
            except Exception:
                notes.append("Ye website mili hi nahi (DNS)")
                risk += 2
            try:
                import certifi
                ctx = ssl.create_default_context(cafile=certifi.where())
            except Exception:
                ctx = ssl.create_default_context()
            try:
                req = urllib.request.Request("https://" + host + (p.path or "/"),
                                             headers={"User-Agent": "Mozilla/5.0 AFFI"})
                with urllib.request.urlopen(req, timeout=12, context=ctx) as r:
                    final = urllib.parse.urlparse(r.geturl()).hostname or host
                notes.append("HTTPS / SSL theek hai")
                if final != host and not final.endswith(host) and not host.endswith(final):
                    notes.append("Ye doosri site pe le jaati hai: " + final)
                    risk += 1
            except ssl.SSLError:
                notes.append("SSL certificate GHALAT hai")
                risk += 3
            except Exception as e:
                notes.append("Khul nahi saki: " + str(e)[:50])
                risk += 1
            verdict = "Mehfooz lagti hai" if risk == 0 else (
                "Thoda dhyan se" if risk <= 2 else "KHATARNAK lag rahi hai - mat kholein")
            self._t13("%s\n%s\n- %s" % (host, verdict, "\n- ".join(notes)),
                      "Website %s. %s." % (verdict, notes[0] if notes else ""))
        finally:
            self._detach13()

    def password_check(self, pw):
        try:
            if not pw:
                self._t13("Aise likhein: password check apna_password")
                return
            score = sum([len(pw) >= 8, len(pw) >= 12, any(c.islower() for c in pw),
                         any(c.isupper() for c in pw), any(c.isdigit() for c in pw),
                         any(not c.isalnum() for c in pw)])
            strength = ["bohat kamzor", "bohat kamzor", "kamzor", "theek", "acha",
                        "mazboot", "bohat mazboot"][score]
            # Have I Been Pwned: only the first 5 letters of the hash leave the phone
            sha = hashlib.sha1(pw.encode("utf-8")).hexdigest().upper()
            leaks = 0
            try:
                try:
                    import certifi
                    ctx = ssl.create_default_context(cafile=certifi.where())
                except Exception:
                    ctx = ssl.create_default_context()
                req = urllib.request.Request("https://api.pwnedpasswords.com/range/" + sha[:5],
                                             headers={"User-Agent": "AFFI-App"})
                with urllib.request.urlopen(req, timeout=15, context=ctx) as r:
                    for line in r.read().decode("utf-8").splitlines():
                        h, _, n = line.partition(":")
                        if h.strip() == sha[5:]:
                            leaks = int(n.strip() or 0)
                            break
                leak_msg = ("LEAK HUA HAI - %d baar hackers ki lists mein mila. Foran badlein!"
                            % leaks) if leaks else "Kisi leak list mein nahi mila."
            except Exception:
                leak_msg = "Leak check nahi ho saka (internet?)."
            self._t13("Password: %s\n%s" % (strength, leak_msg),
                      "Password %s hai. %s" % (strength, leak_msg.split(" - ")[0]))
        finally:
            self._detach13()

    def password_make(self):
        chars = string.ascii_letters + string.digits + "!@#$%&*?"
        rnd = random.SystemRandom()
        while True:
            pw = "".join(rnd.choice(chars) for _ in range(16))
            if any(c.isdigit() for c in pw) and any(c in "!@#$%&*?" for c in pw):
                break
        Clipboard.copy(pw)
        self._t13("Naya password (copy ho gaya):\n" + pw,
                  "Naya mazboot password copy ho gaya.")

    def qr_scan(self):
        if not ANDROID:
            return
        for pkg in ("com.google.ar.lens", "com.google.android.googlequicksearchbox"):
            try:
                pm = PythonActivity.mActivity.getPackageManager()
                if pkg == "com.google.ar.lens":
                    it = pm.getLaunchIntentForPackage(pkg)
                else:
                    it = Intent("android.intent.action.MAIN")
                    it.setClassName(pkg, "com.google.android.apps.search.lens.LensActivity")
                if it is not None:
                    it.addFlags(0x10000000)
                    PythonActivity.mActivity.startActivity(it)
                    self._t13("Google Lens khul gaya - QR par camera rakhein.")
                    return
            except Exception:
                pass
        self.start_intent(Intent("android.media.action.STILL_IMAGE_CAMERA"))
        self._t13("Camera khul gaya - QR par rakhein, link upar aa jayega.")
        
