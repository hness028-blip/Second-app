# AFFI part 69 - ENGINEER CHAT (owner): a typed AI chat inside ShutUp, like talking to Claude.
#   Ask anything about his apps ("coins kaise send hote hain", "VIP kaise milta hai") - it reads the real
#   code of Second / SHUT UP Control / ShutUp / the server and explains. Ask for a change and it edits the
#   code, builds, checks the build and fixes errors by itself (AffiAgent.java).
#   Open it: say/type "engineer", "app chat", "engineer chat", "इंजीनियर" - or the Engineer button.
import threading

from affi_base import *  # noqa
from kivy.clock import Clock
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView
from kivy.uix.boxlayout import BoxLayout
from kivy.uix.textinput import TextInput
from kivy.uix.button import Button
from kivy.uix.label import Label

OPEN_WORDS = ("engineer", "engineer chat", "app chat", "apps chat", "engineer kholo", "app chat kholo",
              "इंजीनियर", "इंजीनियर खोलो", "ऐप चैट", "انجینئر", "ایپ چیٹ", "anjineer", "enginear")


class AppPart69:

    def run_command(self, text, original=None):
        t = " ".join((original or text or "").lower().strip(" .!?").split())
        if t in OPEN_WORDS and self._p69_owner():
            Clock.schedule_once(lambda dt: self.engineer_chat(), 0)
            return None
        return super().run_command(text, original)

    def on_start(self):
        r = None
        try:
            r = super().on_start()
        except AttributeError:
            pass
        Clock.schedule_interval(lambda dt: self._p69_button(), 3)
        return r

    def _p69_owner(self):
        try:
            return bool(self.is_owner()) and bool(self.settings.get("owner_pass"))
        except Exception:
            return False

    def _p69_button(self):
        # only the owner sees it, only in owner mode (comes and goes with owner mode)
        b = getattr(self, "_p69_btn", None)
        if not self._p69_owner():
            if b is not None and b.parent is not None:
                b.parent.remove_widget(b)
            return
        if b is not None and b.parent is not None:
            return
        try:
            b = Button(text="Engineer", size_hint=(None, None), size=(dp(110), dp(42)),
                       pos_hint={"right": 0.99, "top": 0.86}, background_normal="",
                       background_color=(0.36, 0.2, 0.75, 0.92), bold=True)
            b.bind(on_release=lambda *_: self.engineer_chat())
            self._p69_btn = b
            self.root.add_widget(b)
        except Exception as e:
            write_crash("p69 button: %s" % e)

    def engineer_chat(self):
        if not self._p69_owner():
            return
        try:
            mv = ModalView(size_hint=(0.98, 0.94), auto_dismiss=True)
            box = BoxLayout(orientation="vertical", padding=dp(8), spacing=dp(6))
            top = BoxLayout(size_hint_y=None, height=dp(40))
            top.add_widget(Label(text="[b]Engineer[/b]  (apps ka sab kuch poocho / kaam do)", markup=True))
            nb = Button(text="Nayi baat", size_hint_x=None, width=dp(96))
            cb = Button(text="X", size_hint_x=None, width=dp(44))
            top.add_widget(nb)
            top.add_widget(cb)
            box.add_widget(top)
            sv = ScrollView()
            log = Label(text="Poocho: 'coins kaise send hote hain?', 'VIP 7 ka kya faida hai?', "
                             "'room mein naya button daal do' ...\n",
                        markup=False, size_hint_y=None, halign="left", valign="top")
            log.bind(width=lambda w, v: setattr(w, "text_size", (v, None)),
                     texture_size=lambda w, v: setattr(w, "height", v[1] + dp(20)))
            sv.add_widget(log)
            box.add_widget(sv)
            st = Label(text="", size_hint_y=None, height=dp(22), font_size="12sp", color=(0.8, 0.8, 1, 1))
            box.add_widget(st)
            row = BoxLayout(size_hint_y=None, height=dp(52), spacing=dp(6))
            ti = TextInput(hint_text="Yahan likho...", multiline=False)
            sb = Button(text="Bhejo", size_hint_x=None, width=dp(90), background_normal="",
                        background_color=(0.36, 0.2, 0.75, 1))
            row.add_widget(ti)
            row.add_widget(sb)
            box.add_widget(row)
            mv.add_widget(box)
            state = {"busy": False}
            # the Java class must be looked up on the main thread: a background thread only sees
            # Android's own classes ("Didn't find class org.affi.access.AffiAgent")
            AG = autoclass("org.affi.access.AffiAgent")

            def add(line):
                log.text += "\n" + line + "\n"
                Clock.schedule_once(lambda dt: setattr(sv, "scroll_y", 0), 0.1)

            def tick(dt):
                if not state["busy"]:
                    return False
                try:
                    st.text = str(AG.getStatus())[:90]
                except Exception:
                    pass

            def send(msg):
                msg = (msg or "").strip()
                if not msg or state["busy"]:
                    return
                ti.text = ""
                add("Aap: " + msg)
                state["busy"] = True
                st.text = "soch raha hai..."
                Clock.schedule_interval(tick, 1)
                key = ""
                try:
                    key = self._voice_key()      # the same working key the live voice uses
                except Exception:
                    pass

                def work():
                    try:
                        r = str(AG.chat(msg, key))
                    except Exception as e:
                        r = "Error: %s" % e

                    def done(dt):
                        state["busy"] = False
                        st.text = ""
                        add("Engineer: " + r)
                    Clock.schedule_once(done, 0)
                threading.Thread(target=work, daemon=True).start()

            sb.bind(on_release=lambda *_: send(ti.text))
            ti.bind(on_text_validate=lambda *_: send(ti.text))
            nb.bind(on_release=lambda *_: send("new"))
            cb.bind(on_release=lambda *_: mv.dismiss())
            mv.open()
        except Exception as e:
            write_crash("p69 chat: %s" % e)
