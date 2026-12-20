# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: WEBSITE MAKER - a real website, online with its own link
#   "mujhe website chahiye, online furniture sell karna hai"
#   "furniture shop ki website banao", "website bana do mere kapron ke kaam ki"
#       -> Claude (owner) or Gemini writes a full, mobile-friendly shop/business website
#          (one HTML file, Google-friendly: title, description, headings, schema, sitemap),
#          it is saved on the phone, PUBLISHED online and the link is copied:
#          https://shutup.hness028.workers.dev/s/<name>
#   "website mein <badlao>"  / "website badlo <...>" / "website mein number 0300... daal do"
#       -> changes the last website and publishes the same link again.
#   "website ka link" -> says + copies the link again.  "website dikhao" -> opens it.
#   "website google pe" / "google pe kaise aaye" -> steps for Google search + opens Search Console.
#   "website google code <code>" -> puts Google's verification code in the site (for Search Console).
#   "website ke liye pictures do" / "website mein pictures lagao" / "furniture ki photos bhejni hain"
#       -> gallery opens (choose many). Photos are shrunk, uploaded and used in the next website
#          (or put into the last website). Gemini looks at them to name the products.
# Home screen: the box with what you said / her answer is now see-through (no box), 3 lines,
#   always showing the newest words. Double tap it to read everything.
# Also fixes Gemini Live: "website banao" in a call used to make only code; now it makes the site.
import base64
import json
import os
import re
import threading
import time
import urllib.error
import urllib.request

from affi_base import *  # noqa
from kivy.clock import Clock

try:
    from affi_part43 import DL_SERVER
except Exception:
    DL_SERVER = "https://shutup.hness028.workers.dev"

SITE_SYSTEM = (
    "You are an expert web designer and SEO specialist. Build a complete, beautiful, modern, "
    "mobile-first website as ONE single HTML file with all CSS and JavaScript inside it. "
    "No external images or libraries (use CSS gradients, emojis or inline SVG). "
    "It must be a REAL usable business website, not a demo: sticky header with menu, hero with a "
    "clear headline and call-to-action, sections (products or services with names, short "
    "descriptions and prices if it sells things, why choose us, reviews, FAQ, contact, footer). "
    "If it sells products: a working cart in JavaScript (add/remove, total) and an 'Order on "
    "WhatsApp' button that opens https://wa.me/<number>?text=<order list>; if no number is given use "
    "923000000000 and write '+92 300 0000000' as the visible placeholder. "
    "Prices in the currency of the country the user mentions (default PKR, Rs). "
    "GOOGLE SEO (very important): <html lang>, a unique <title> (55-60 chars) with the main "
    "keyword and place, <meta name='description'> (150-160 chars), <meta name='viewport'>, "
    "Open Graph tags, ONE <h1> with the main keyword, logical <h2>/<h3>, descriptive text "
    "(at least 400 words of real, helpful content), alt text on every svg/img via aria-label, "
    "a JSON-LD schema.org block (Store / LocalBusiness / Organization and FAQPage). "
    "Fast and light. Text in English unless the user asks for Urdu/Hindi. "
    "Reply with ONLY the HTML, starting with <!DOCTYPE html>. No explanation."
)
EDIT_SYSTEM = (
    "You edit an existing single-file website. Apply the user's change request and keep "
    "everything else (design, SEO tags, cart, schema) working. If they give a phone/WhatsApp "
    "number, use it everywhere (visible text and the wa.me link, digits only with country code). "
    "Reply with ONLY the full new HTML, starting with <!DOCTYPE html>. No explanation."
)

SITE_W = r"(website|web site|websit|webpage|web page|landing page|online shop|online store|ویب سائٹ|वेबसाइट)"
MAKE_W = r"(banao|bana do|bana den|bana dein|banado|bnao|bna do|banani|banana|chahiye|chahie|chaiye|" \
         r"create|make|build|tayyar karo|bana ke do|bana kar do|bna ke do|de do)"
EDIT_RE = re.compile(r"^(?:meri |is |us )?(?:website|site|web site)\s+(?:mein|me|main|ko|ka|ki|par|pe)?\s*(.+?)\s*"
                     r"(?:badlo|badal do|change karo|change kar do|daal do|dal do|daalo|add karo|add kar do|"
                     r"likh do|kar do|karo|hatao|hata do|theek karo|update karo)?$")

ASK_SITE = {
    "name": "make_website",
    "description": (
        "YOU CAN publish websites: this tool builds a REAL website for him and put it ONLINE with its own link (copied to his "
        "clipboard). Use whenever he wants a website, online shop, business page or landing page "
        "(e.g. 'online furniture bechna hai, website bana do'). details = everything he said: "
        "business, products, city, shop name, phone/WhatsApp, colors, language. Takes about a minute; "
        "tell him it's being made and that the link will show on screen."),
    "parameters": {"type": "OBJECT", "properties": {
        "details": {"type": "STRING", "description": "what the website is for, with all details"}},
        "required": ["details"]},
}
EDIT_SITE = {
    "name": "edit_website",
    "description": ("Change the website he made last (same link). change = what to change, e.g. "
                    "'WhatsApp number 03001234567', 'colors blue', 'add sofa set 45000'."),
    "parameters": {"type": "OBJECT", "properties": {
        "change": {"type": "STRING"}}, "required": ["change"]},
}
PICS_TOOL = {
    "name": "website_pictures",
    "description": ("Open his gallery so he can choose photos (e.g. his furniture) to put on his website. "
                    "Use when he says he wants to send/give pictures for the website."),
    "parameters": {"type": "OBJECT", "properties": {"note": {"type": "STRING"}}},
}
PIC_REQ = 6161
try:
    import affi_part31 as _p31
    _fd = _p31.TOOLS[0]["functionDeclarations"]
    for _f in _fd:                       # write_code must not be used for websites any more
        if _f.get("name") == "write_code":
            _f["description"] = (_f.get("description", "").replace(" or a website", "")
                                 + " NOT for websites, shops or landing pages: use make_website for those.")
    if not any(f.get("name") == "make_website" for f in _fd):
        _fd.append(ASK_SITE)
        _fd.append(EDIT_SITE)
        _fd.append(PICS_TOOL)
except Exception:
    pass


def _slug(text):
    s = re.sub(r"[^a-z0-9]+", "-", (text or "").lower()).strip("-")
    words = [w for w in s.split("-") if w and w not in ("the", "and", "a", "of", "ki", "ka", "ke", "website",
                                                       "online", "my", "meri", "mera", "for")]
    s = "-".join(words)[:32].strip("-")
    return s if len(s) >= 3 else "site-" + time.strftime("%m%d%H%M")


def _post(url, payload, timeout=40):
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(url, data=body, method="POST",
                                 headers={"Content-Type": "application/json",
                                          "User-Agent": "Mozilla/5.0 ShutUp-App"})
    try:
        import ssl
        try:
            import certifi
            ctx = ssl.create_default_context(cafile=certifi.where())
        except Exception:
            ctx = ssl.create_default_context()
        with urllib.request.urlopen(req, timeout=timeout, context=ctx) as r:
            txt = r.read().decode("utf-8", "ignore")
    except urllib.error.HTTPError as e:
        txt = e.read().decode("utf-8", "ignore")
    try:
        return json.loads(txt)
    except Exception:
        return {"ok": False, "error": txt[:120] or "server"}


class AppPart61:

    # ------------------------------------------------------------ AI
    def _p61_ai(self, system, question, img_parts=None):
        """Owner with Claude password: Claude first (better sites), Gemini if it fails."""
        err = ""
        owner = False
        try:
            owner = bool(self.is_owner()) and bool(self.settings.get("claude_pass"))
        except Exception:
            pass
        if owner:
            try:
                from affi_part52 import _post as cpost
                code, d = cpost("/ai", {"pass": self.settings.get("claude_pass", ""), "messages": [
                    {"role": "user", "content": system + "\n\nREQUEST: " + question}]}, timeout=180)
                if d.get("text") and "<html" in d["text"].lower():
                    return d["text"]
                err = str(d.get("error") or code)
            except Exception as e:
                err = str(e)[:80]
        key = ""
        try:
            key = self._voice_key() or ""
        except Exception:
            pass
        contents = [{"role": "user", "parts": [{"text": question}] + list(img_parts or [])}]
        try:
            return self._call_gemini(key, system, contents, max_wait=150, fast=False)
        except Exception as e:
            raise Exception((err + " / " if err else "") + str(e)[:100])

    def _p61_clean(self, answer):
        try:
            html = self.extract_html(answer)
        except Exception:
            html = answer
        i = html.lower().find("<!doctype")
        html = html[i:] if i >= 0 else html
        j = html.lower().rfind("</html>")
        return html[:j + 7] if j >= 0 else html

    # ------------------------------------------------------------ publish
    def _p61_publish(self, html, slug, title):
        d = _post(DL_SERVER + "/site/save", {"id": self.device_id(), "slug": slug, "title": title[:80],
                                             "html": html})
        if not d.get("ok"):
            raise Exception(d.get("error") or "server")
        return d.get("url") or (DL_SERVER + "/s/" + d.get("slug", slug))

    def _p61_keep(self, html, slug, url, title):
        self.last_site = html
        self.settings["site_last"] = {"slug": slug, "url": url, "title": title, "t": int(time.time())}
        sites = [s for s in (self.settings.get("sites") or []) if s.get("slug") != slug]
        sites.insert(0, {"slug": slug, "url": url, "title": title})
        self.settings["sites"] = sites[:20]
        try:
            self.save_settings()
        except Exception:
            pass
        try:
            d = self._p61_dir()
            with open(d + "/" + slug + ".html", "w", encoding="utf-8") as f:
                f.write(html)
        except Exception:
            pass

    def _p61_dir(self):
        import os
        base = getattr(self, "user_data_dir", ".")
        d = os.path.join(base, "websites")
        os.makedirs(d, exist_ok=True)
        return d

    def _p61_load_last(self):
        html = getattr(self, "last_site", "") or ""
        last = self.settings.get("site_last") or {}
        if not html and last.get("slug"):
            try:
                with open(self._p61_dir() + "/" + last["slug"] + ".html", encoding="utf-8") as f:
                    html = f.read()
            except Exception:
                html = ""
        return html, last

    def _p61_copy(self, url):
        def ui(dt):
            try:
                from kivy.core.clipboard import Clipboard
                Clipboard.copy(url)
            except Exception:
                pass
        Clock.schedule_once(ui)

    def _p61_preview(self, html):
        def ui(dt):
            try:
                self.show_html(html)
            except Exception:
                pass
        Clock.schedule_once(ui, 0.3)


    # ------------------------------------------------------------ pictures for the website
    def website_pictures(self):
        if not ANDROID:
            return self.say("Pictures sirf phone par chun sakte hain.")
        try:
            from android import activity
            if not getattr(self, "_p61_bound", False):
                activity.bind(on_activity_result=self._p61_pic_result)
                self._p61_bound = True
            it = Intent(Intent.ACTION_OPEN_DOCUMENT)
            it.addCategory(Intent.CATEGORY_OPENABLE)
            it.setType("image/*")
            it.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, True)
            PythonActivity.mActivity.startActivityForResult(it, PIC_REQ)
            self._p32_out("Gallery khul rahi hai - website ki saari pictures chun lein (ek se zyada bhi).",
                          speak="Gallery khol di, pictures chun lein.")
        except Exception as e:
            self._p32_out("Gallery nahi khuli: " + str(e)[:60])

    def _p61_pic_result(self, request_code, result_code, data):
        if request_code != PIC_REQ:
            return
        if result_code != -1 or data is None:
            return self._p32_out("Koi picture nahi chuni.")
        uris = []
        try:
            clip = data.getClipData()
            if clip is not None:
                for i in range(clip.getItemCount()):
                    uris.append(clip.getItemAt(i).getUri())
            elif data.getData() is not None:
                uris.append(data.getData())
        except Exception:
            if data.getData() is not None:
                uris.append(data.getData())
        if not uris:
            return self._p32_out("Koi picture nahi mili.")
        uris = uris[:16]
        self._p32_out("%d pictures upload ho rahi hain..." % len(uris), speak="Pictures upload kar rahi hoon.")
        threading.Thread(target=self._p61_upload, args=(uris,), daemon=True).start()

    def _p61_shrink(self, uri, size, quality, path):
        BitmapFactory = autoclass("android.graphics.BitmapFactory")
        Options = autoclass("android.graphics.BitmapFactory$Options")
        Bitmap = autoclass("android.graphics.Bitmap")
        CompressFormat = autoclass("android.graphics.Bitmap$CompressFormat")
        FileOutputStream = autoclass("java.io.FileOutputStream")
        resolver = PythonActivity.mActivity.getContentResolver()
        opts = Options()
        opts.inJustDecodeBounds = True
        st = resolver.openInputStream(uri)
        BitmapFactory.decodeStream(st, None, opts)
        st.close()
        sample = 1
        while max(opts.outWidth, opts.outHeight) // (sample * 2) >= size:
            sample *= 2
        o2 = Options()
        o2.inSampleSize = sample
        st = resolver.openInputStream(uri)
        bmp = BitmapFactory.decodeStream(st, None, o2)
        st.close()
        if bmp is None:
            raise Exception("picture nahi khuli")
        w, h = bmp.getWidth(), bmp.getHeight()
        sc = min(1.0, float(size) / max(w, h))
        if sc < 1.0:
            bmp = Bitmap.createScaledBitmap(bmp, max(1, int(w * sc)), max(1, int(h * sc)), True)
        out = FileOutputStream(path)
        bmp.compress(CompressFormat.JPEG, quality, out)
        out.close()
        with open(path, "rb") as f:
            return f.read()

    def _p61_upload(self, uris):
        folder = os.path.join(self._p61_dir(), "pics")
        os.makedirs(folder, exist_ok=True)
        got, bad = [], 0
        for n, uri in enumerate(uris):
            try:
                stamp = "%d_%d" % (int(time.time()), n)
                big = self._p61_shrink(uri, 1100, 78, os.path.join(folder, stamp + ".jpg"))
                small = self._p61_shrink(uri, 420, 60, os.path.join(folder, stamp + "_s.jpg"))
                d = _post(DL_SERVER + "/site/img", {"id": self.device_id(),
                                                    "data": base64.b64encode(big).decode("ascii")}, timeout=60)
                if not d.get("ok"):
                    raise Exception(d.get("error") or "upload")
                got.append({"url": d["url"], "thumb": base64.b64encode(small).decode("ascii")})
            except Exception as e:
                bad += 1
                last_err = str(e)[:60]
        self._p61_imgs = (getattr(self, "_p61_imgs", []) + got)[-16:]
        if not got:
            return self._p32_out("Pictures upload nahi huin: %s" % last_err)
        has_site = bool(self.settings.get("site_last"))
        msg = "%d pictures tayyar%s. " % (len(got), (" (%d nahi chalin)" % bad) if bad else "")
        if has_site:
            msg += ("Bolein 'pictures website mein laga do' (pichli website mein) ya nayi ke liye "
                    "'furniture ki website banao'. Har cheez ka naam aur price bhi bata sakte hain.")
        else:
            msg += "Ab bolein jaise: 'furniture ki website banao, sofa 45000, bed 60000'."
        self._p32_out(msg)

    def _p61_img_prompt(self, use_imgs):
        imgs = getattr(self, "_p61_imgs", []) if use_imgs else []
        if not imgs:
            return "", []
        txt = ("\n\nUSE THESE REAL PHOTOS of his products in the website (in this order), each as "
               "<img src=URL loading=lazy> with a good alt text, inside product cards (object-fit:cover) and "
               "one as the hero background if it fits. Look at the attached photos to name each product "
               "and write its description; use prices he gave, otherwise write 'Call for price'.\nPHOTO URLS:\n"
               + "\n".join("%d. %s" % (i + 1, im["url"]) for i, im in enumerate(imgs)))
        parts = [{"inline_data": {"mime_type": "image/jpeg", "data": im["thumb"]}} for im in imgs[:12]]
        return txt, parts

    # ------------------------------------------------------------ make / edit
    def make_website(self, details):
        details = " ".join((details or "").split())
        if not details:
            return self.say("Kis cheez ki website chahiye? Jaise: online furniture shop, Lahore.")
        try:
            if hasattr(self, "can") and not self.can("tools"):
                return self.say("Yeh feature aap ke plan mein nahi hai. Owner se baat karein.")
        except Exception:
            pass
        if getattr(self, "_p61_busy", False):
            return self.say("Pichli website abhi ban rahi hai, thoda intezar karein.")
        self._p61_busy = True
        self._p32_out("Website bana rahi hoon: %s. Ek do minute lagenge, phir link screen par aa jayega." % details[:80],
                      speak="Theek hai, website bana rahi hoon. Ek do minute lagenge.")

        def go():
            try:
                itxt, iparts = self._p61_img_prompt(True)
                html = self._p61_clean(self._p61_ai(SITE_SYSTEM, details + itxt, iparts))
                if "<html" not in html.lower():
                    raise Exception("AI ne poori website nahi di")
                m = re.search(r"<title>(.*?)</title>", html, re.S | re.I)
                title = " ".join((m.group(1) if m else details).split())[:80]
                slug = _slug(title)
                url = ""
                try:
                    url = self._p61_publish(html, slug, title)
                    slug = url.rstrip("/").split("/")[-1]
                except Exception as e:
                    url = ""
                    pub_err = str(e)[:80]
                self._p61_keep(html, slug, url, title)
                try:
                    self.save_site(html)
                except Exception:
                    pass
                self._p61_preview(html)
                if url:
                    self._p61_copy(url)
                    self._p32_out("Website online ho gayi! Link copy ho gaya: %s  -  Badalna ho to bolein "
                                  "'website mein ... badlo'. Google ke liye bolein 'website google pe'." % url,
                                  speak="Website tayyar aur online hai. Link copy ho gaya aur screen par likha hai. "
                                        "Kuch badalna ho to bata dein.")
                else:
                    self._p32_out("Website ban gayi aur phone mein save hai, lekin online nahi hui (%s). "
                                  "Bolein 'website online karo' dobara koshish ke liye." % pub_err)
            except Exception as e:
                self._p32_out("Website nahi ban saki: %s. Dobara bolein." % str(e)[:100])
            finally:
                self._p61_busy = False
        threading.Thread(target=go, daemon=True).start()

    def edit_website(self, change):
        html, last = self._p61_load_last()
        if not html:
            return self.say("Pehle website banwayen, jaise: 'furniture shop ki website banao'.")
        if getattr(self, "_p61_busy", False):
            return self.say("Website par kaam chal raha hai, thoda intezar karein.")
        self._p61_busy = True
        self._p32_out("Website mein badal rahi hoon: %s" % change[:80], speak="Theek hai, badal rahi hoon.")

        def go():
            try:
                use = bool(re.search(r"(picture|pic|photo|tasveer|image|foto)", change.lower()))
                itxt, iparts = self._p61_img_prompt(use)
                new = self._p61_clean(self._p61_ai(EDIT_SYSTEM, "CHANGE: %s%s\n\nCURRENT WEBSITE:\n%s"
                                                   % (change, itxt, html), iparts))
                if "<html" not in new.lower():
                    raise Exception("AI ne poori website nahi di")
                slug = last.get("slug") or _slug(change)
                title = last.get("title") or slug
                url = self._p61_publish(new, slug, title)
                self._p61_keep(new, slug, url, title)
                self._p61_preview(new)
                self._p61_copy(url)
                self._p32_out("Website update ho gayi, wohi link: %s" % url,
                              speak="Website update ho gayi, link wohi hai.")
            except Exception as e:
                self._p32_out("Badlao nahi ho saka: %s" % str(e)[:100])
            finally:
                self._p61_busy = False
        threading.Thread(target=go, daemon=True).start()

    def _p61_republish(self):
        html, last = self._p61_load_last()
        if not html:
            return self.say("Abhi koi website nahi bani.")

        def go():
            try:
                slug = last.get("slug") or "site-" + time.strftime("%m%d%H%M")
                url = self._p61_publish(html, slug, last.get("title") or slug)
                self._p61_keep(html, url.rstrip("/").split("/")[-1], url, last.get("title") or slug)
                self._p61_copy(url)
                self._p32_out("Website online hai: %s (link copy ho gaya)" % url)
            except Exception as e:
                self._p32_out("Online nahi hui: %s" % str(e)[:100])
        threading.Thread(target=go, daemon=True).start()

    def _p61_google(self):
        last = self.settings.get("site_last") or {}
        url = last.get("url") or (DL_SERVER + "/s/...")
        msg = ("Haan, Google par aa sakti hai, lekin khud ba khud foran nahi. 1) Google Search Console "
               "khol rahi hoon: 'URL prefix' mein yeh link daalein: %s  2) 'HTML tag' wala code copy karke "
               "mujhe bolein 'website google code' aur code paste karein, main website mein daal dungi, phir "
               "Verify dabayein. 3) Sitemaps mein daalein: %s/sitemap.xml  4) 'URL inspection' se 'Request "
               "indexing'. Google mein aane mein kuch din se 2-3 hafte lagte hain. Upar aane ke liye: apna "
               "domain (jaise yourshop.pk), Google Business Profile, aur Facebook/Instagram par link share karein."
               % (url, DL_SERVER))
        self._p32_out(msg, speak="Haan, Google par aa sakti hai, lekin Google ko batana padta hai. Main Search "
                                 "Console khol rahi hoon, steps screen par likh diye hain. Aane mein kuch din se "
                                 "do teen hafte lagte hain.")
        try:
            Clock.schedule_once(lambda dt: self.open_url("https://search.google.com/search-console/welcome"), 1.5)
        except Exception:
            pass

    def _p61_gcode(self, code):
        m = re.search(r'content=["\']?([A-Za-z0-9_\-]{20,})', code) or re.search(r"([A-Za-z0-9_\-]{30,})", code)
        if not m:
            return self.say("Google wala code poora paste karein (meta tag ya sirf code).")
        html, last = self._p61_load_last()
        if not html:
            return self.say("Pehle website banwayen.")
        tag = '<meta name="google-site-verification" content="%s">' % m.group(1)
        html = re.sub(r'<meta name="google-site-verification"[^>]*>\s*', "", html)
        html = re.sub(r"(<head[^>]*>)", r"\1\n" + tag, html, count=1, flags=re.I)
        self.last_site = html
        self._p61_republish()
        self.say("Google ka code website mein daal diya. Ab Search Console mein Verify dabayein.")

    # ------------------------------------------------------------ Live tools
    def _p31_tool(self, raw):
        try:
            c = json.loads(raw)
        except Exception:
            return super()._p31_tool(raw)
        name = c.get("name")
        args = c.get("args") or {}
        if name == "write_code" and re.search(SITE_W + r"|\b(store|shop|dukan|dukaan|page|sell|bechna|landing|portfolio)\b",
                                              str(args.get("task", "")).lower()):
            name, args = "make_website", {"details": args.get("task", "")}
        if name == "website_pictures":
            Clock.schedule_once(lambda dt: self.website_pictures())
            try:
                self._live().sendToolResult(str(c.get("id", "")), name, "gallery khul gayi, woh pictures chun rahe hain")
            except Exception:
                pass
            return None
        if name not in ("make_website", "edit_website"):
            return super()._p31_tool(raw)
        spoken = getattr(self, "say", None)
        self.say = lambda *a, **k: None          # Live is already talking
        try:
            if name == "make_website":
                self.make_website(str(args.get("details", "")))
                res = "website ban rahi hai (1-2 minute); link uske baad screen par aur clipboard mein hoga"
            else:
                self.edit_website(str(args.get("change", "")))
                res = "website badal rahi hai, link wohi rahega"
        finally:
            if spoken is not None:
                self.say = spoken
        try:
            self._live().sendToolResult(str(c.get("id", "")), c.get("name") or name, res)
        except Exception:
            pass
        return None

    # ------------------------------------------------------------ commands
    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?،").split())
        try:
            done = self._p61_cmd(t, original or text or "")
        except Exception as e:
            try:
                self.heard_lbl.text = "> website error: " + str(e)[:80]
            except Exception:
                pass
            done = False
        if done:
            return None
        return super().run_command(text, original)

    def _p61_cmd(self, t, raw):
        if not t:
            return False
        PIC = r"(picture|pictures|pics|photo|photos|tasveer|tasveerein|tasvir|images|fotos)"
        if re.search(PIC, t) and re.search(SITE_W + r"|\bsite\b|furniture|product|saman|samaan|dukan", t):
            if re.search(r"\b(laga do|lagao|daal do|dal do|daalo|add karo|add kar do)\b", t) and \
                    getattr(self, "_p61_imgs", None) and self.settings.get("site_last"):
                self.edit_website("Add the new product photos: " + raw)
            else:
                self.website_pictures()
            return True
        if not re.search(SITE_W + r"|\bsite\b", t):
            return False
        if re.search(r"\b(check|safe)\b", t) and "banao" not in t:
            return False                        # "website check google.com" = security tool
        if "google code" in t or "verification" in t:
            self._p61_gcode(raw)
            return True
        if "google" in t or "search" in t:
            self._p61_google()
            return True
        if re.search(r"\b(link|url)\b", t) and not re.search(MAKE_W, t):
            last = self.settings.get("site_last") or {}
            if not last.get("url"):
                self.say("Abhi koi website online nahi.")
            else:
                self._p61_copy(last["url"])
                self._p32_out("Website ka link: %s (copy ho gaya)" % last["url"],
                              speak="Link screen par hai aur copy ho gaya.")
            return True
        if re.search(r"\b(online karo|publish|live karo|upload karo)\b", t):
            self._p61_republish()
            return True
        if re.search(r"\b(dikhao|kholo|open)\b", t) and not re.search(MAKE_W, t):
            last = self.settings.get("site_last") or {}
            if last.get("url"):
                self.open_url(last["url"])
                self.say("Website khol di.")
                return True
            html, _ = self._p61_load_last()
            if html:
                self._p61_preview(html)
                return True
            return False
        if not re.search(r"\b(badlo|badal|change|update|hatao|daal do|dal do|add)\b", t) or not \
                (self.settings.get("site_last") or getattr(self, "last_site", "")):
            self.make_website(raw)               # any other "website ..." request = make one
            return True
        if (self.settings.get("site_last") or getattr(self, "last_site", "")) and \
                re.search(r"\b(badlo|badal do|change|daal do|dal do|add|hatao|hata do|theek|update|number|rang|color)\b", t):
            m = EDIT_RE.match(t)
            self.edit_website(raw if not m else raw)
            return True
        return False

    # ------------------------------------------------------------ home: see-through text, smaller mic
    def build_main(self):
        root = super().build_main()
        for d in (0.3, 1.5, 4):
            Clock.schedule_once(lambda dt: self._p61_home(), d)
        return root

    def _p61_home(self):
        try:
            lbl = self.heard_lbl
            sv = lbl.parent
            box = sv.parent if sv is not None else None
            if box is None:
                return
            try:
                box.fill_color.rgba = (0, 0, 0, 0)
                box.border_color.rgba = (0, 0, 0, 0)
            except Exception:
                pass
            box.padding = (dp(6), 0)
            box.height = dp(64)                     # about 3 lines
            lbl.outline_width = 1
            lbl.outline_color = (0, 0, 0, 1)
            if not getattr(self, "_p61_lbl_bound", False):
                self._p61_lbl_bound = True
                lbl.bind(texture_size=lambda w, v: setattr(w, "height", max(v[1], dp(60))),
                         text=lambda *a: Clock.schedule_once(lambda dt: setattr(sv, "scroll_y", 0), 0.05))
                sv.bar_width = 0
            mic = getattr(self, "big_mic", None)
            if mic is not None:
                mic.size = (dp(48), dp(48))
                if mic.parent is not None:
                    try:
                        mic.parent.height = dp(58)
                    except Exception:
                        pass
        except Exception as e:
            try:
                write_crash("p61 home: %s" % e)
            except Exception:
                pass

    def _p31_system(self):
        s = super()._p31_system()
        return s + (" WEBSITES: you CAN make real websites that go online with a link. When he wants a website, "
                    "online shop or business page, call make_website with all details (never write_code, never say "
                    "you can't host it). For photos for the site call website_pictures; to change it call edit_website.")

    # anything about a website that still reaches the AI -> make the website instead of "I can't host"
    def ask_ai(self, text, force_kind=None, source="main"):
        low = str(text or "").lower()
        if source == "main" and force_kind in (None, "site") and re.search(SITE_W, low) \
                and not re.search(r"\b(check|safe|kya hai|what is|kaise kaam)\b", low):
            self.make_website(str(text))
            return None
        return super().ask_ai(text, force_kind, source)
