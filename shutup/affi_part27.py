# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: THE RIGHT MIC LANGUAGE
#   AFFI was hearing his Urdu with the ENGLISH mic ("babe open car door",
#   "video out of you"), because one "language not available" error switched
#   the Urdu mic off for good.
#   Now with "Roman Urdu" chosen:
#     - every app start tries the Urdu mic (ur-PK) again;
#     - only after 3 "language not available" errors in a row it moves on to the
#       Hindi mic (hi-IN, which also understands Urdu speech), then English;
#     - the answer box shows which mic heard you: "Suna (ur-PK): ...".
#   Say "urdu mic", "hindi mic" or "english mic" to pick one yourself.
from affi_base import *  # noqa
from affi_widgets import *  # noqa

CHAIN = ["ur-PK", "hi-IN", "en-IN"]


class AppPart27:

    def on_start(self):
        self.settings["urdu_mic_bad"] = False
        self._p27_idx = CHAIN.index(self.settings.get("mic_pick", "ur-PK")) \
            if self.settings.get("mic_pick") in CHAIN else 0
        self._p27_fails = 0
        try:
            return super().on_start()
        except Exception:
            pass

    def mic_lang(self):
        lang = self.settings.get("lang", "en-IN")
        if lang == "hinglish":
            return "hi-IN"
        if lang in ("en-IN", "auto"):               # Roman Urdu / Auto
            return CHAIN[min(getattr(self, "_p27_idx", 0), len(CHAIN) - 1)]
        return lang

    def on_mic_error(self, code):
        if code in (12, 13) and self.settings.get("lang", "en-IN") in ("en-IN", "auto"):
            self._p27_fails = getattr(self, "_p27_fails", 0) + 1
            try:
                self._p22_mark_off()
            except Exception:
                pass
            self._p22_rebuild()
            if self._p27_fails >= 3 and self._p27_idx < len(CHAIN) - 1:
                self._p27_idx += 1
                self._p27_fails = 0
                try:
                    self.heard_lbl.text = "> %s mic nahi chala, ab %s mic" % (
                        CHAIN[self._p27_idx - 1], CHAIN[self._p27_idx])
                except Exception:
                    pass
            Clock.schedule_once(lambda dt: self.restart_listening(), 1.0)
            return None
        return super().on_mic_error(code)

    def _p19_results(self, text):
        if text:
            self._p27_fails = 0
        return super()._p19_results(text)

    def run_command(self, text, original=None):
        t = (text or "").lower().strip(" .!?")
        picks = {"urdu mic": "ur-PK", "urdu mike": "ur-PK", "اردو مائیک": "ur-PK",
                 "hindi mic": "hi-IN", "hindi mike": "hi-IN", "ہندی مائیک": "hi-IN",
                 "english mic": "en-IN", "english mike": "en-IN", "انگلش مائیک": "en-IN"}
        if t in picks:
            self._p27_idx = CHAIN.index(picks[t])
            self._p27_fails = 0
            self.settings["mic_pick"] = picks[t]
            self.save_settings()
            self._p22_rebuild()
            self.say("Theek hai, ab %s mic se sunungi." % picks[t])
            return None
        return super().run_command(text, original)


# ---------- many languages at the same time ----------
# The Google mic can listen for several languages in one go: the main one from
# mic_lang() plus these. Whatever language he speaks, the closest one is used.
ALL_LANGS = ["ur-PK", "hi-IN", "en-IN", "en-US", "pa-IN", "ps-AF", "fa-IR", "ar-SA",
             "bn-IN", "sd-IN", "tr-TR", "es-ES", "fr-FR", "de-DE", "ru-RU", "zh-CN"]

# Roman Urdu users: if he speaks another language, AFFI answers in that language.
try:
    import affi_part2 as _p2l
    _p2l.LANG_REPLY["en-IN"] = (
        "Reply in Roman Urdu by default. But if he speaks or writes in another language "
        "(English, Pashto, Punjabi, Farsi, Arabic, Hindi or any other), reply in that same "
        "language. His words may come written in Urdu, Hindi or English letters - understand "
        "them either way.")
except Exception:
    pass
_RECOGNIZE = "android.speech.action.RECOGNIZE_SPEECH"


class _MultiLangIntent(object):
    def __init__(self, real):
        self._real = real

    def __getattr__(self, name):
        return getattr(self._real, name)

    def __call__(self, *args):
        it = self._real(*args)
        try:
            if args and str(args[0]) == _RECOGNIZE:
                it.putExtra("android.speech.extra.EXTRA_ADDITIONAL_LANGUAGES", list(ALL_LANGS))
                try:
                    AL = autoclass("java.util.ArrayList")
                    lst = AL()
                    for l in ALL_LANGS[:4]:
                        lst.add(l)
                    it.putExtra("android.speech.extra.ENABLE_LANGUAGE_DETECTION", True)
                    it.putStringArrayListExtra(
                        "android.speech.extra.LANGUAGE_DETECTION_ALLOWED_LANGUAGES", lst)
                    it.putExtra("android.speech.extra.ENABLE_LANGUAGE_SWITCH", "balanced")
                    it.putStringArrayListExtra(
                        "android.speech.extra.LANGUAGE_SWITCH_ALLOWED_LANGUAGES", lst)
                except Exception:
                    pass
        except Exception:
            pass
        return it


if ANDROID:
    try:
        import affi_part5 as _p5
        if not isinstance(_p5.Intent, _MultiLangIntent):
            _p5.Intent = _MultiLangIntent(_p5.Intent)
    except Exception:
        pass
