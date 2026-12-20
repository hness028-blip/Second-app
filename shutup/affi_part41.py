# AFFI part 41 - new home screen (Shoni style)
#   * one name only: ShutUp (the "Good afternoon, <name>" block is gone)
#   * BIG shiny hacker ring in the middle; inside it: AI ASSISTANT, SHUTUP, time,
#     LISTENING and the status line ("Jaag rahi hoon - boliye...")
#   * Battery + Health + Temp + RAM in ONE small card
#   * buttons in sections: AI | TOOLS | VOICE
#   * smaller bottom mic
#   * Tools screen: every tool grouped in sections
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import re

from kivy.uix.label import Label
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView

TOOL_GROUPS = [
    ("CODE + TERMUX + GITHUB", ("code", "termux", "github", "runner")),
    ("DOCUMENTS + NOTES", ("pdf", "photo", "text", "card", "note", "todo", "to-do", "tasveer")),
    ("PHONE + SIM + NET", ("sim", "phone", "secret", "package", "speed", "wifi", "noise")),
    ("SECURITY", ("qr", "security", "password", "website")),
]


def _group_of(label, cmd):
    s = (label + " " + cmd).lower()
    for name, words in TOOL_GROUPS:
        if any(w in s for w in words):
            return name
    return "ROZ KE KAAM (daily)"


class AppPart41:

    def on_start(self):
        try:
            super().on_start()
        except Exception:
            pass
        Clock.schedule_once(lambda dt: self._p41_home(), 1.6)

    # ------------------------------------------------------------ helpers
    def _p41_btn(self, text, fn, h=34):
        b = PillButton(text, size_hint_y=None, height=dp(h))
        try:
            for c in b.walk():
                if isinstance(c, Label):
                    c.font_size = sp(12)
        except Exception:
            pass
        b.bind(on_release=lambda *a: fn())
        return b

    def _p41_section(self, title, items):
        col = BoxLayout(orientation="vertical", spacing=dp(4))
        col.add_widget(make_label(title, 11, CYAN, bold=True, halign="center", font=MONO,
                                  height=16))
        g = GridLayout(cols=2, spacing=dp(4))
        for text, fn in items:
            g.add_widget(self._p41_btn(text, fn))
        col.add_widget(g)
        return col

    # ------------------------------------------------------------ home
    def _p41_home(self):
        try:
            self._p41_do_home()
        except Exception as e:
            import traceback
            write_crash("p41 home: %s\n%s" % (e, traceback.format_exc()))

    def _p41_do_home(self):
        if getattr(self, "_p41_done", False):
            return
        root = self.input.parent.parent
        typebar = self.input.parent
        top = self.set_btn.parent
        core = self.ring.parent
        ans_box = None
        w = self.heard_lbl
        while w is not None and w.parent is not root:
            w = w.parent
        ans_box = w
        bottom = getattr(self, "big_mic", None)
        bottom = bottom.parent if bottom is not None else None

        # ---- inside the ring: bigger text + status line
        center = None
        for c in core.children:
            if c is not self.ring and isinstance(c, BoxLayout):
                center = c
        if center is not None:
            center.size_hint = (0.74, 0.62)
            for lb in center.children:
                if isinstance(lb, Label):
                    plain = re.sub(r"\[[^\]]*\]", "", lb.text).strip()
                    if plain == "AI ASSISTANT":
                        lb.font_size = sp(13)
                    elif plain in ("SHUTUP", "AFFI"):
                        lb.font_size = sp(46)
            self.clock_core.font_size = sp(22)
            self.status_lbl.font_size = sp(14)
            st = self.mic_state_lbl
            if st.parent is not None:
                st.parent.remove_widget(st)
            st.halign = "center"
            st.font_size = sp(13)
            center.add_widget(st)

        # ---- one small stats card
        stats = Card(radius=16, orientation="horizontal", size_hint_y=None, height=dp(58),
                     padding=(dp(8), dp(4)), spacing=dp(4))
        self._p41_stats = []
        for title in ("Battery", "Health", "Temp", "RAM"):
            box = BoxLayout(orientation="vertical")
            box.add_widget(make_label(title, 10, MUTED, halign="center", font=MONO))
            v = make_label("--", 15, TEXT, bold=True, halign="center")
            box.add_widget(v)
            stats.add_widget(box)
            self._p41_stats.append(v)

        # ---- sections
        secs = BoxLayout(size_hint_y=None, height=dp(104), spacing=dp(8))
        secs.add_widget(self._p41_section("AI", [
            ("Chat", self.open_chat), ("Coding", self.open_coding),
            ("Agent", lambda: self._agent_button() if hasattr(self, "_agent_button")
             else self.run_command("agent")),
            ("Yaadein", lambda: self.run_command("kya yaad hai"))]))
        secs.add_widget(self._p41_section("TOOLS", [
            ("Calculator", self.open_calc),
            ("PDF", lambda: self.open_pdf_tools() if hasattr(self, "open_pdf_tools")
             else self.run_command("pdf tools")),
            ("Notes", lambda: self.run_command("notes dikhao")),
            ("All tools", self.tools_menu)]))
        secs.add_widget(self._p41_section("VOICE + CODE", [
            ("Awaaz", self.open_settings), ("Mood", self.open_mood_sheet),
            ("Termux", lambda: self.run_command("termux tool")),
            ("Code run", lambda: self.run_command("code runner"))]))

        # ---- rebuild the page
        root.clear_widgets()
        root.spacing = dp(6)
        root.padding = (dp(12), dp(8), dp(12), dp(4))
        # only ONE mic: the top-bar mic goes, the bottom one does the call
        try:
            tm = getattr(self, "mic_btn", None)
            holder = tm.parent if tm is not None else None
            if holder is not None and holder.parent is top:
                top.remove_widget(holder)
            elif tm is not None and tm.parent is top:
                top.remove_widget(tm)
        except Exception:
            pass
        root.add_widget(top)
        root.add_widget(stats)
        core.size_hint_y = 1
        root.add_widget(core)
        if ans_box is not None:
            ans_box.height = dp(78)
            root.add_widget(ans_box)
        typebar.height = dp(44)
        root.add_widget(typebar)
        root.add_widget(secs)
        if bottom is not None:
            bottom.height = dp(66)
            try:
                self.big_mic.size = (dp(58), dp(58))
            except Exception:
                pass
            root.add_widget(bottom)
        self._p41_done = True
        Clock.schedule_interval(self._p41_tick, 2)
        self._p41_tick(0)

    def _p41_tick(self, dt):
        try:
            cards = (getattr(self, "batt_card", None), getattr(self, "health_card", None),
                     getattr(self, "temp_card", None), getattr(self, "ram_card", None))
            for lbl, c in zip(self._p41_stats, cards):
                if c is not None:
                    v = re.sub(r"\[[^\]]*\]", "", c.value.text)
                    lbl.text = v
        except Exception:
            pass

    # ------------------------------------------------------------ tools screen
    def tools_menu(self):
        try:
            import affi_part12 as p12
            items = list(p12.TOOL_LIST)
        except Exception:
            items = []
        groups = {}
        order = [g for g, _ in TOOL_GROUPS] + ["ROZ KE KAAM (daily)"]
        for label, cmd in items:
            groups.setdefault(_group_of(label, cmd), []).append((label, cmd))
        sheet = ModalView(size_hint=(1, 1), background_color=BG, background="",
                          auto_dismiss=False)
        box = BoxLayout(orientation="vertical", padding=(dp(12), dp(10)), spacing=dp(8))
        head = BoxLayout(size_hint_y=None, height=dp(48), spacing=dp(8))
        back = PillButton("Back", size_hint_x=None, width=dp(84))
        back.bind(on_release=lambda *a: sheet.dismiss())
        head.add_widget(back)
        head.add_widget(make_label("ShutUp Tools  (%d)" % len(items), 19, TEXT, bold=True,
                                   halign="center"))
        box.add_widget(head)
        sv = ScrollView()
        body = GridLayout(cols=1, spacing=dp(6), size_hint_y=None, padding=(0, 0, 0, dp(20)))
        body.bind(minimum_height=body.setter("height"))
        for g in order:
            if g not in groups:
                continue
            body.add_widget(make_label(g, 13, CYAN, bold=True, font=MONO, height=30))
            grid = GridLayout(cols=3, spacing=dp(6), size_hint_y=None)
            grid.bind(minimum_height=grid.setter("height"))
            for label, cmd in groups[g]:
                b = PillButton(label, size_hint_y=None, height=dp(48))

                def go(_b, cmd=cmd):
                    sheet.dismiss()
                    Clock.schedule_once(lambda dt: self.run_command(cmd), 0.2)
                b.bind(on_release=go)
                grid.add_widget(b)
            body.add_widget(grid)
        sv.add_widget(body)
        box.add_widget(sv)
        sheet.add_widget(box)
        sheet.open()
