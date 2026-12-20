# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: more everyday tools
#   "card banao <text>"       -> pretty text card picture (for status / posts)
#   "speed test"              -> internet download speed
#   "phone info"              -> model, Android, storage, RAM
#   "convert 5 km to mile"    -> km/mile, kg/pound, c/f, feet/cm, inch/cm, liter/gallon, gram/tola
#   "umar 15-08-1998"         -> exact age
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import random
import threading
import time

CONVERT = {
    ("km", "mile"): 0.621371, ("mile", "km"): 1.609344,
    ("kg", "pound"): 2.204623, ("pound", "kg"): 0.453592,
    ("feet", "cm"): 30.48, ("cm", "feet"): 1 / 30.48,
    ("inch", "cm"): 2.54, ("cm", "inch"): 1 / 2.54,
    ("meter", "feet"): 3.28084, ("feet", "meter"): 0.3048,
    ("liter", "gallon"): 0.264172, ("gallon", "liter"): 3.785412,
    ("gram", "tola"): 1 / 11.6638, ("tola", "gram"): 11.6638,
}
UNIT_ALIASES = {"kms": "km", "kilometer": "km", "miles": "mile", "kgs": "kg", "kilo": "kg",
                "pounds": "pound", "lb": "pound", "lbs": "pound", "foot": "feet", "ft": "feet",
                "inches": "inch", "meters": "meter", "m": "meter", "liters": "liter",
                "litre": "liter", "l": "liter", "gallons": "gallon", "grams": "gram",
                "g": "gram", "tolay": "tola", "c": "c", "celsius": "c", "f": "f",
                "fahrenheit": "f"}


class AppPart14:

    def run_command(self, text, original=None):
        raw = (original or text or "").strip()
        t = (text or "").lower().strip()
        try:
            if self._p14_handle(t, raw):
                return
        except Exception as e:
            self._t14("Tool error: " + str(e)[:70], "Tool mein masla aaya.")
            return
        return super().run_command(text, original)

    def _t14(self, text, speak=None):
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

    def _detach14(self):
        try:
            from jnius import detach
            detach()
        except Exception:
            pass

    def _p14_handle(self, t, raw):
        for w in ("card banao", "text card", "card bana do", "status card"):
            if t.startswith(w):
                words = raw[len(w):].strip(" :")
                if not words:
                    self._t14("Aise likhein: card banao apni baat")
                else:
                    self.text_card(words)
                return True
        if t in ("speed test", "internet speed", "net speed", "speed check"):
            self._t14("Speed test ho raha hai, 10 second...")
            threading.Thread(target=self.speed_test, daemon=True).start()
            return True
        if t in ("phone info", "device info", "mobile info", "phone details"):
            self.phone_info()
            return True
        if t.startswith("convert "):
            self.convert(t[8:])
            return True
        for w in ("umar ", "age ", "meri umar "):
            if t.startswith(w):
                self.age_calc(t[len(w):])
                return True
        return False

    def text_card(self, words):
        if not ANDROID:
            self._t14("Ye sirf phone par chalta hai.")
            return
        Bitmap = autoclass("android.graphics.Bitmap")
        Config = autoclass("android.graphics.Bitmap$Config")
        Canvas = autoclass("android.graphics.Canvas")
        Paint = autoclass("android.graphics.Paint")
        LinearGradient = autoclass("android.graphics.LinearGradient")
        TileMode = autoclass("android.graphics.Shader$TileMode")
        Typeface = autoclass("android.graphics.Typeface")
        CompressFormat = autoclass("android.graphics.Bitmap$CompressFormat")
        Color_ = autoclass("android.graphics.Color")
        W = H = 1080
        bmp = Bitmap.createBitmap(W, H, Config.ARGB_8888)
        c = Canvas(bmp)
        styles = [("#0F2027", "#2C5364"), ("#41295A", "#2F0743"), ("#0B486B", "#F56217"),
                  ("#000000", "#0F9B0F"), ("#8E2DE2", "#4A00E0"), ("#CB356B", "#BD3F32")]
        a, b = random.choice(styles)
        bg = Paint()
        bg.setShader(LinearGradient(0.0, 0.0, float(W), float(H), Color_.parseColor(a),
                                    Color_.parseColor(b), TileMode.CLAMP))
        c.drawRect(0.0, 0.0, float(W), float(H), bg)
        p = Paint(1)                                  # anti-alias
        p.setColor(-1)
        p.setTypeface(Typeface.create(Typeface.DEFAULT, 1))
        size = 84 if len(words) < 60 else (64 if len(words) < 140 else 48)
        p.setTextSize(float(size))
        p.setTextAlign(autoclass("android.graphics.Paint$Align").CENTER)
        lines, cur = [], ""
        for w in words.split():
            test = (cur + " " + w).strip()
            if p.measureText(test) > W - 160 and cur:
                lines.append(cur)
                cur = w
            else:
                cur = test
        if cur:
            lines.append(cur)
        lines = lines[:12]
        step = size * 1.35
        y = H / 2.0 - (len(lines) - 1) * step / 2.0 + size / 3.0
        for ln in lines:
            c.drawText(ln, W / 2.0, y, p)
            y += step
        small = Paint(1)
        small.setColor(Color_.parseColor("#CCFFFFFF"))
        small.setTextSize(30.0)
        small.setTextAlign(autoclass("android.graphics.Paint$Align").CENTER)
        c.drawText("AFFI  -  built by SHUTUP", W / 2.0, H - 60.0, small)
        ContentValues = autoclass("android.content.ContentValues")
        MediaColumns = autoclass("android.provider.MediaStore$MediaColumns")
        Media = autoclass("android.provider.MediaStore$Images$Media")
        res = PythonActivity.mActivity.getContentResolver()
        cv = ContentValues()
        cv.put(MediaColumns.DISPLAY_NAME, "AFFI_card_%s.jpg" % time.strftime("%Y%m%d_%H%M%S"))
        cv.put(MediaColumns.MIME_TYPE, "image/jpeg")
        cv.put(MediaColumns.RELATIVE_PATH, "Pictures/AFFI")
        uri = res.insert(Media.EXTERNAL_CONTENT_URI, cv)
        out = res.openOutputStream(uri)
        bmp.compress(CompressFormat.JPEG, 92, out)
        out.close()
        bmp.recycle()
        self._t14("Card ban gaya - Pictures/AFFI mein.", "Card ban gaya.")
        self._view_image14(uri)

    # ---------------- speed test ----------------
    def speed_test(self):
        try:
            try:
                import certifi
                ctx = ssl.create_default_context(cafile=certifi.where())
            except Exception:
                ctx = ssl.create_default_context()
            t0 = time.time()
            req = urllib.request.Request("https://speed.cloudflare.com/__down?bytes=0",
                                         headers={"User-Agent": "AFFI"})
            urllib.request.urlopen(req, timeout=10, context=ctx).read()
            ping = (time.time() - t0) * 1000
            req = urllib.request.Request("https://speed.cloudflare.com/__down?bytes=25000000",
                                         headers={"User-Agent": "AFFI"})
            got = 0
            t0 = time.time()
            with urllib.request.urlopen(req, timeout=20, context=ctx) as r:
                while time.time() - t0 < 10:
                    chunk = r.read(65536)
                    if not chunk:
                        break
                    got += len(chunk)
            secs = max(0.1, time.time() - t0)
            mbps = got * 8 / secs / 1e6
            verdict = "bohat tez" if mbps > 30 else ("acha" if mbps > 8 else
                                                     ("theek" if mbps > 2 else "slow"))
            self._t14("Speed: %.1f Mbps (%s)\nPing: %d ms" % (mbps, verdict, ping),
                      "Internet speed %.0f MB per second, %s." % (mbps, verdict))
        except Exception as e:
            self._t14("Speed test nahi hua: " + str(e)[:60], "Internet ka masla hai.")
        finally:
            self._detach14()

    # ---------------- phone info ----------------
    def phone_info(self):
        if not ANDROID:
            self._t14("Ye sirf phone par chalta hai.")
            return
        Build = autoclass("android.os.Build")
        Version = autoclass("android.os.Build$VERSION")
        StatFs = autoclass("android.os.StatFs")
        Env = autoclass("android.os.Environment")
        lines = ["Phone: %s %s" % (Build.MANUFACTURER, Build.MODEL),
                 "Android: %s (SDK %d)" % (Version.RELEASE, Version.SDK_INT)]
        try:
            st = StatFs(Env.getDataDirectory().getPath())
            free = st.getAvailableBytes() / 1e9
            total = st.getTotalBytes() / 1e9
            lines.append("Storage: %.1f GB khaali / %.0f GB" % (free, total))
        except Exception:
            pass
        try:
            am = PythonActivity.mActivity.getSystemService("activity")
            mi = autoclass("android.app.ActivityManager$MemoryInfo")()
            am.getMemoryInfo(mi)
            lines.append("RAM: %.1f GB khaali / %.1f GB" % (mi.availMem / 1e9, mi.totalMem / 1e9))
        except Exception:
            pass
        try:
            lines.append("Battery: %s%%" % self.battery_pct)
        except Exception:
            pass
        msg = "\n".join(lines)
        self._t14(msg, lines[0] + ". " + (lines[2] if len(lines) > 2 else ""))

    # ---------------- converter ----------------
    def convert(self, q):
        m = re.match(r"\s*([\d.]+)\s*([a-z]+)\s*(?:to|se|mein|me|in)\s*([a-z]+)", q)
        if not m:
            self._t14("Aise likhein: convert 5 km to mile")
            return
        val = float(m.group(1))
        a = UNIT_ALIASES.get(m.group(2), m.group(2))
        b = UNIT_ALIASES.get(m.group(3), m.group(3))
        if (a, b) == ("c", "f"):
            out = val * 9 / 5 + 32
        elif (a, b) == ("f", "c"):
            out = (val - 32) * 5 / 9
        elif (a, b) in CONVERT:
            out = val * CONVERT[(a, b)]
        else:
            self._t14("Ye unit abhi nahi aata: %s se %s" % (a, b))
            return
        s = "%s %s = %s %s" % (fmt_num(val), a, fmt_num(round(out, 3)), b)
        self._t14(s, s)

    # ---------------- age ----------------
    def age_calc(self, q):
        nums = [int(x) for x in re.findall(r"\d+", q)]
        if len(nums) < 3:
            self._t14("Aise likhein: umar 15-08-1998")
            return
        d, mth, y = nums[0], nums[1], nums[2]
        if y < 100:
            y += 1900 if y > 30 else 2000
        born = datetime.date(y, mth, d)
        today = datetime.date.today()
        years = today.year - born.year - ((today.month, today.day) < (born.month, born.day))
        last = born.replace(year=born.year + years)
        days = (today - last).days
        try:
            nxt = born.replace(year=today.year)
        except ValueError:
            nxt = datetime.date(today.year, 3, 1)
        if nxt < today:
            nxt = nxt.replace(year=today.year + 1)
        left = (nxt - today).days
        self._t14("Umar: %d saal %d din\nAgli salgirah: %d din baad" % (years, days, left),
                  "Aap ki umar %d saal hai. Salgirah %d din baad." % (years, left))

    def _view_image14(self, uri):
        def go(dt):
            try:
                it = Intent(Intent.ACTION_VIEW)
                it.setDataAndType(uri, "image/*")
                it.addFlags(1 | 0x10000000)
                PythonActivity.mActivity.startActivity(it)
            except Exception:
                pass
        Clock.schedule_once(go, 1.0)
      
