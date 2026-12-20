# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: PICTURES WITH GEMINI  (make + edit)
#   EDIT: "is photo ko enhance kar do", "photo edit karo background blue kar do",
#         "meri photo ko cartoon bana do" -> pick a photo -> Gemini changes it.
#   "mere liye ek sher ki picture bana do", "tasveer banao chand raat",
#   "picture create karo sunset beach"  -> Gemini makes the picture
#   (free Pollinations only if Gemini can't). Saved in Pictures/AFFI and shown.
#   Daily limit per user (owner: none): from the plan (image_limit), default 5.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import base64
import json
import ssl
import threading
import time
import urllib.request

API = "https://generativelanguage.googleapis.com/v1beta/"
TRIGGERS = ("picture bana", "picture create", "pic bana", "tasveer bana", "tasweer bana", "image bana",
            "image create", "photo bana", "photo create", "picture bnao", "pic create", "create a picture",
            "make a picture", "draw a", "तस्वीर बना", "पिक्चर बना", "फोटो बना", "इमेज बना", "پکچر بنا",
            "تصویر بنا", "فوٹو بنا")
EDIT_WORDS = ("enhance", "edit kar", "edit karo", "photo edit", "picture edit", "pic edit", "tasveer edit",
              "isko behtar", "is photo", "is picture", "is pic", "is tasveer", "meri photo", "meri picture",
              "meri tasveer", "background badal", "background change", "background hata", "cartoon bana",
              "anime bana", "photo theek", "photo clear", "hd kar", "hd bana", "इनहेंस", "एडिट", "मेरी फोटो",
              "इस फोटो", "اس فوٹو", "میری تصویر", "ایڈٹ")
EDIT_REQ = 4931
FILL = ("mere liye", "meray liye", "mujhe", "ek", "aik", "ki", "ka", "ke", "kar do", "kardo", "karo", "do",
        "please", "plz", "for me", "मेरे लिए", "एक", "की", "कर दो", "दो", "दें", "का", "के", "میرے لیے", "ایک", "کی", "کر دو")


def _ctx():
    try:
        import certifi
        return ssl.create_default_context(cafile=certifi.where())
    except Exception:
        return ssl.create_default_context()


def _idea(raw):
    t = " " + raw.strip() + " "
    low = t.lower()
    for w in TRIGGERS:
        i = low.find(w)
        if i >= 0:
            # drop the trigger word and the rest of that word (bana do / banao / banaen)
            j = i + len(w)
            while j < len(t) and not t[j].isspace():
                j += 1
            t = t[:i] + " " + t[j:]
            low = t.lower()
            break
    for f in FILL:
        t = (" " + t + " ").replace(" " + f + " ", " ").replace(" " + f.title() + " ", " ")
    return " ".join(t.split()).strip(" .,!?،:")


class AppPart49:

    def _p49_model(self, key):
        m = self.settings.get("img_model")
        if m and time.time() - self.settings.get("img_model_t", 0) < 3 * 86400:
            return m
        req = urllib.request.Request(API + "models?pageSize=200", headers={"x-goog-api-key": key,
                                                                          "User-Agent": "AFFI/1.0"})
        with urllib.request.urlopen(req, timeout=20, context=_ctx()) as r:
            data = json.loads(r.read().decode("utf-8"))
        best = ""
        for md in data.get("models", []):
            name = md.get("name", "")
            meth = md.get("supportedGenerationMethods", [])
            if "image" in name and "imagen" not in name and "generateContent" in meth:
                score = ("flash" in name) * 2 + ("preview" not in name)
                if not best or score > best[0]:
                    best = (score, name)
        if not best:
            raise Exception("koi image model nahi mila")
        m = best[1].replace("models/", "")
        self.settings["img_model"] = m
        self.settings["img_model_t"] = time.time()
        self.save_settings()
        return m

    def _p49_gemini(self, idea, photo=None):
        key = self._voice_key() if hasattr(self, "_voice_key") else ""
        if not key:
            raise Exception("key nahi")
        model = self._p49_model(key)
        if photo:
            with open(photo, "rb") as f:
                b64 = base64.b64encode(f.read()).decode()
            parts = [{"inlineData": {"mimeType": "image/jpeg", "data": b64}},
                     {"text": "Edit this photo as asked, keep the person/subject the same, high quality: " + idea}]
        else:
            parts = [{"text": "Create a high quality, detailed picture: " + idea}]
        body = json.dumps({
            "contents": [{"parts": parts}],
            "generationConfig": {"responseModalities": ["TEXT", "IMAGE"]},
        }).encode("utf-8")
        req = urllib.request.Request(API + "models/%s:generateContent" % model, data=body, method="POST",
                                     headers={"Content-Type": "application/json", "x-goog-api-key": key,
                                              "User-Agent": "AFFI/1.0"})
        with urllib.request.urlopen(req, timeout=120, context=_ctx()) as r:
            data = json.loads(r.read().decode("utf-8"))
        for c in data.get("candidates", []):
            for p in c.get("content", {}).get("parts", []):
                inl = p.get("inlineData") or p.get("inline_data")
                if inl and inl.get("data"):
                    return base64.b64decode(inl["data"])
        raise Exception("Gemini ne tasveer nahi di")

    def _p49_limit(self):
        if hasattr(self, "is_owner") and self.is_owner():
            return 0
        p = self.settings.get("plan_cache") or {}
        lim = p.get("image_limit")
        if lim is None:
            lim = {"Basic": 5, "Pro": 5, "Full": 10}.get(p.get("plan", "Full"), 5)
        return int(lim or 0)

    def image_create(self, idea):
        lim = self._p49_limit()
        if hasattr(self, "_p46_over") and self._p46_over("image", lim):
            msg = "Aaj ki %d tasveerein poori ho gayi. Kal phir banayenge." % lim
            self._t12(msg, msg)
            return
        if hasattr(self, "_p46_count") and lim:
            self._p46_count("image")
            try:
                self.save_settings()
            except Exception:
                pass
        self._t12("Tasveer ban rahi hai, thoda intezaar...", "Tasveer bana rahi hoon.")
        threading.Thread(target=self._p49_worker, args=(idea,), daemon=True).start()

    def _p49_worker(self, idea):
        try:
            try:
                data = self._p49_gemini(idea)
            except Exception:
                return self._image_worker(idea)      # free fallback (old way)
            uri = self._save_bytes_picture(data, "ShutUp_art")
            self._t12("Tasveer ban gayi - Pictures/AFFI mein.", "Tasveer ban gayi.")
            self._view_image(uri)
        except Exception as e:
            self._t12("Tasveer nahi bani: " + str(e)[:60], "Tasveer nahi ban saki.")
        finally:
            try:
                self._detach12()
            except Exception:
                pass

    # ------------------------------------------------------------ edit a photo
    def image_edit(self, ask):
        lim = self._p49_limit()
        if hasattr(self, "_p46_over") and self._p46_over("image", lim):
            msg = "Aaj ki %d tasveerein poori ho gayi. Kal phir." % lim
            self._t12(msg, msg)
            return
        self._p49_ask = ask
        try:
            from android import activity
            if not getattr(self, "_p49_bound", False):
                activity.bind(on_activity_result=self._p49_result)
                self._p49_bound = True
            Intent = autoclass("android.content.Intent")
            PA = autoclass("org.kivy.android.PythonActivity")
            it = Intent(Intent.ACTION_GET_CONTENT)
            it.setType("image/*")
            it.addCategory(Intent.CATEGORY_OPENABLE)
            PA.mActivity.startActivityForResult(it, EDIT_REQ)
            self._t12("Jis photo ko badalna hai woh chuniye...", "Photo chuniye.")
        except Exception as e:
            self._t12("Gallery nahi khuli: " + str(e)[:60])

    def _p49_result(self, request_code, result_code, data):
        if request_code != EDIT_REQ or result_code != -1 or data is None:
            return
        try:
            path = self._save_picture(data.getData())
        except Exception as e:
            self._t12("Photo nahi lagi: " + str(e)[:60])
            return
        if hasattr(self, "_p46_count") and self._p49_limit():
            self._p46_count("image")
        self._t12("Photo badal rahi hoon, thoda intezaar...", "Photo badal rahi hoon.")
        threading.Thread(target=self._p49_edit_worker, args=(path, self._p49_ask), daemon=True).start()

    def _p49_edit_worker(self, path, ask):
        try:
            data = self._p49_gemini(ask or "enhance this photo: sharper, better light and colours", photo=path)
            uri = self._save_bytes_picture(data, "ShutUp_edit")
            self._t12("Photo tayyar - Pictures/AFFI mein.", "Photo tayyar hai.")
            self._view_image(uri)
        except Exception as e:
            self._t12("Photo nahi badli: " + str(e)[:60], "Photo nahi badal saki.")
        finally:
            try:
                self._detach12()
            except Exception:
                pass

    def run_command(self, text, original=None):
        raw = original or text or ""
        low = raw.lower()
        if any(w in low for w in EDIT_WORDS):
            return self.image_edit(raw)
        if any(w in low for w in TRIGGERS):
            idea = _idea(raw)
            if not idea:
                self._ask_text("Kis cheez ki tasveer?", "jaise: pahaar par chand raat",
                               lambda s: self.image_create(s))
            else:
                self.image_create(idea)
            return None
        return super().run_command(text, original)
