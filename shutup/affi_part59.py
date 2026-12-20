# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: SETUP WIZARD - one screen with every permission ShutUp needs, each with a big
#   "Allow" button and a short line; green tick when done, already-given ones are skipped.
#   Shows by itself on first start. Also: "setup karo", "setup kholo", "permissions setup".
#   Includes the phone maker's own "auto start / background" page (Oppo, Realme, OnePlus,
#   Xiaomi, Vivo, Samsung, Huawei, ...) so ShutUp keeps working when it is closed.
#   Android never lets an app give itself these - one tap per permission is the minimum.
from affi_base import *  # noqa
from affi_widgets import *  # noqa
from kivy.clock import Clock
from kivy.uix.modalview import ModalView
from kivy.uix.scrollview import ScrollView

OEM_PAGES = {
    "oppo": [("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
             ("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
             ("com.oplus.safecenter", "com.oplus.safecenter.startupapp.StartupAppListActivity"),
             ("com.oppo.safe", "com.oppo.safe.permission.startup.StartupAppListActivity"),
             ("com.coloros.oppoguardelf", "com.coloros.powermanager.fuelgaue.PowerUsageModelActivity")],
    "xiaomi": [("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
               ("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity")],
    "vivo": [("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
             ("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager"),
             ("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity")],
    "huawei": [("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
               ("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity")],
    "samsung": [("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
                ("com.samsung.android.sm", "com.samsung.android.sm.ui.battery.BatteryActivity")],
    "asus": [("com.asus.mobilemanager", "com.asus.mobilemanager.autostart.AutoStartActivity")],
    "letv": [("com.letv.android.letvsafe", "com.letv.android.letvsafe.AutobootManageActivity")],
}
OEM_ALIAS = {"realme": "oppo", "oneplus": "oppo", "redmi": "xiaomi", "poco": "xiaomi", "iqoo": "vivo",
             "honor": "huawei"}
OEM_HINT = {
    "oppo": "ShutUp ke saamne Auto launch / Allow background activity on karein.",
    "xiaomi": "Autostart mein ShutUp on karein, battery mein No restrictions.",
    "vivo": "Background start / High background power use mein ShutUp on karein.",
    "huawei": "ShutUp ko Manage manually karke teeno switch on karein.",
    "samsung": "Battery > Background usage limits > Never sleeping apps mein ShutUp daalein.",
}


class AppPart59:

    # ------------------------------------------------------------ android helpers
    def _p59_act(self):
        return autoclass("org.kivy.android.PythonActivity").mActivity

    def _p59_start(self, action, pkg_uri=False, comp=None):
        try:
            Intent = autoclass("android.content.Intent")
            act = self._p59_act()
            if comp:
                it = Intent()
                it.setComponent(autoclass("android.content.ComponentName")(comp[0], comp[1]))
            elif pkg_uri:
                it = Intent(action, autoclass("android.net.Uri").parse("package:" + act.getPackageName()))
            else:
                it = Intent(action)
            it.addFlags(0x10000000)
            act.startActivity(it)
            return True
        except Exception:
            return False

    def _p59_usage(self):
        # Oppo / ColorOS bounces the plain Usage access list back to "Special app access".
        # Open ShutUp's own switch first (Android 10+), then the plain list, then ColorOS pages.
        if self._p59_start("android.settings.USAGE_ACCESS_SETTINGS", pkg_uri=True):
            return True
        if self._p59_start("android.settings.USAGE_ACCESS_SETTINGS"):
            return True
        for comp in (("com.android.settings", "com.android.settings.Settings$UsageAccessSettingsActivity"),
                     ("com.coloros.securitypermission", "com.coloros.securitypermission.usagestats.UsageStatsActivity"),
                     ("com.oplus.securitypermission", "com.oplus.securitypermission.usagestats.UsageStatsActivity")):
            if self._p59_start(None, comp=comp):
                return True
        return self._p59_start("android.settings.APPLICATION_DETAILS_SETTINGS", pkg_uri=True)

    def _p59_perm(self, name):
        try:
            return self._p59_act().checkSelfPermission("android.permission." + name) == 0
        except Exception:
            return True

    def _p59_ask(self, names):
        try:
            from android.permissions import request_permissions
            request_permissions(["android.permission." + n for n in names])
        except Exception:
            pass

    def _p59_maker(self):
        try:
            m = str(autoclass("android.os.Build").MANUFACTURER or "").lower()
        except Exception:
            m = ""
        for k in list(OEM_PAGES) + list(OEM_ALIAS):
            if k in m:
                return OEM_ALIAS.get(k, k)
        return ""

    def _p59_oem(self):
        mk = self._p59_maker()
        for comp in OEM_PAGES.get(mk, []):
            if self._p59_start(None, comp=comp):
                self.settings["p59_oem"] = True
                self.save_settings()
                self.say(OEM_HINT.get(mk, "Is page par ShutUp ko background mein chalne ki ijazat dein."))
                return
        self._p59_start("android.settings.APPLICATION_DETAILS_SETTINGS", pkg_uri=True)
        self.settings["p59_oem"] = True
        self.save_settings()
        self.say("App info khul gaya. Battery mein 'Unrestricted' ya 'Allow background activity' chun lein.")

    # ------------------------------------------------------------ checks
    def _p59_steps(self):
        act = None
        try:
            act = self._p59_act()
        except Exception:
            pass

        def safe(fn):
            try:
                return bool(fn())
            except Exception:
                return False

        S = lambda n: autoclass(n)  # noqa
        pkg = act.getPackageName() if act else ""
        steps = [
            ("Mic", "Aap ki awaaz sunne ke liye", lambda: self._p59_perm("RECORD_AUDIO"),
             lambda: self._p59_ask(["RECORD_AUDIO"])),
            ("Notifications", "Reminder aur 'ShutUp sun rahi hai' dikhane ke liye",
             lambda: self._p59_perm("POST_NOTIFICATIONS") if self._p59_sdk() >= 33 else True,
             lambda: self._p59_ask(["POST_NOTIFICATIONS"])),
            ("Doosri apps ke upar dikhna", "Kahin se bhi ShutUp khulne aur app lock ke liye",
             lambda: safe(lambda: S("android.provider.Settings").canDrawOverlays(act)),
             lambda: self._p59_start("android.settings.action.MANAGE_OVERLAY_PERMISSION", pkg_uri=True)),
            ("Accessibility", "Screen parhne, click, copy-paste aur apps chalane ke liye",
             lambda: safe(lambda: S("org.affi.access.AffiAccess").isOn()),
             lambda: (self._p59_start("android.settings.ACCESSIBILITY_SETTINGS"),
                      self.say("List mein ShutUp ya AFFI dhoond kar on karein, phir wapas aayen."))),
            ("Battery: kabhi band na ho", "App band hone par bhi ShutUp chalti rahe",
             lambda: safe(lambda: act.getSystemService("power").isIgnoringBatteryOptimizations(pkg)),
             lambda: self._p59_start("android.settings.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS", pkg_uri=True)),
            ("Auto start / background", "Phone company ka apna page (Oppo, Xiaomi, Vivo...)",
             lambda: bool(self.settings.get("p59_oem")), self._p59_oem),
            ("SMS, contacts, call", "Message, call aur SMS wali location ke liye",
             lambda: self._p59_perm("READ_SMS") and self._p59_perm("READ_CONTACTS") and self._p59_perm("CALL_PHONE"),
             lambda: self._p59_ask(["READ_SMS", "SEND_SMS", "RECEIVE_SMS", "READ_CONTACTS", "WRITE_CONTACTS",
                                    "CALL_PHONE", "READ_PHONE_STATE", "READ_CALL_LOG", "ANSWER_PHONE_CALLS"])),
            ("Location", "Mausam, namaz times aur maps ke liye",
             lambda: self._p59_perm("ACCESS_FINE_LOCATION"),
             lambda: self._p59_ask(["ACCESS_FINE_LOCATION", "ACCESS_COARSE_LOCATION"])),
            ("Camera aur photos", "Photo se text aur tasveerein ke liye",
             lambda: self._p59_perm("CAMERA"),
             lambda: self._p59_ask(["CAMERA", "READ_MEDIA_IMAGES", "READ_EXTERNAL_STORAGE"])),
            ("Settings badalna", "Roshni (brightness) waghera bol kar badalne ke liye",
             lambda: safe(lambda: S("android.provider.Settings$System").canWrite(act)),
             lambda: self._p59_start("android.settings.action.MANAGE_WRITE_SETTINGS", pkg_uri=True)),
            ("Do Not Disturb", "DND on/off bol kar",
             lambda: safe(lambda: act.getSystemService("notification").isNotificationPolicyAccessGranted()),
             lambda: self._p59_start("android.settings.NOTIFICATION_POLICY_ACCESS_SETTINGS")),
            ("Usage access (optional)", "App Lock already works through Accessibility - this is only extra",
             lambda: safe(lambda: act.getSystemService("appops").checkOpNoThrow(
                 "android:get_usage_stats", act.getApplicationInfo().uid, pkg) == 0)
             or safe(lambda: S("org.affi.access.AffiAccess").isOn()),
             self._p59_usage),
            ("APK install", "Download ki hui apps install karne ke liye",
             lambda: safe(lambda: act.getPackageManager().canRequestPackageInstalls()),
             lambda: self._p59_start("android.settings.MANAGE_UNKNOWN_APP_SOURCES", pkg_uri=True)),
            ("Termux", "Termux mein command chalane ke liye (agar Termux hai)",
             lambda: (not self._p59_has("com.termux")) or safe(
                 lambda: act.checkSelfPermission("com.termux.permission.RUN_COMMAND") == 0),
             lambda: self._p59_ask_raw(["com.termux.permission.RUN_COMMAND"])),
        ]
        return steps

    def _p59_sdk(self):
        try:
            return int(autoclass("android.os.Build$VERSION").SDK_INT)
        except Exception:
            return 33

    def _p59_has(self, pkg):
        try:
            self._p59_act().getPackageManager().getPackageInfo(pkg, 0)
            return True
        except Exception:
            return False

    def _p59_ask_raw(self, names):
        try:
            from android.permissions import request_permissions
            request_permissions(names)
        except Exception:
            pass

    # ------------------------------------------------------------ screen
    def open_setup(self, *a):
        if getattr(self, "_p59_view", None):
            self._p59_refresh()
            return
        view = ModalView(size_hint=(0.96, 0.92), background_color=(0, 0, 0, 0.8), background="",
                         auto_dismiss=False)
        root = BoxLayout(orientation="vertical", padding=dp(14), spacing=dp(8))
        root.add_widget(make_label("ShutUp Setup", 20, TEXT, bold=True, halign="center", height=34))
        self._p59_head = make_label("", 13, MUTED, halign="center", height=40)
        root.add_widget(self._p59_head)
        sv = ScrollView()
        self._p59_list = BoxLayout(orientation="vertical", spacing=dp(8), size_hint_y=None)
        self._p59_list.bind(minimum_height=self._p59_list.setter("height"))
        sv.add_widget(self._p59_list)
        root.add_widget(sv)
        bar = BoxLayout(size_hint_y=None, height=dp(50), spacing=dp(10))
        nxt = PillButton("Agla Allow")
        nxt.bind(on_release=lambda *x: self._p59_next())
        done = PillButton("Ho gaya")
        done.bind(on_release=lambda *x: self._p59_close())
        bar.add_widget(nxt)
        bar.add_widget(done)
        root.add_widget(bar)
        view.add_widget(root)
        self._p59_view = view
        view.open()
        self._p59_refresh()
        self.say("Setup: har line ke saamne Allow dabayen. Har ek bas ek tap hai. Jo ho jaye us par hara tick aa jayega.")

    def _p59_refresh(self, *a):
        lst = getattr(self, "_p59_list", None)
        if lst is None:
            return
        lst.clear_widgets()
        steps = self._p59_steps()
        ok_n = 0
        for i, (name, why, check, do) in enumerate(steps):
            try:
                ok = bool(check())
            except Exception:
                ok = False
            ok_n += 1 if ok else 0
            row = BoxLayout(size_hint_y=None, height=dp(64), spacing=dp(8))
            col = BoxLayout(orientation="vertical")
            col.add_widget(make_label(("[color=33dd66]OK[/color]  " if ok else "") + name, 15, TEXT,
                                      bold=True, markup=True))
            col.add_widget(make_label(why, 12, MUTED))
            row.add_widget(col)
            btn = PillButton("Done" if ok else "Allow", size_hint_x=None, width=dp(96))
            if not ok:
                btn.bind(on_release=lambda *x, d=do: self._p59_do(d))
            row.add_widget(btn)
            lst.add_widget(row)
        try:
            self._p59_head.text = "%d / %d ho gaye. Android ijazat sirf aap de sakte hain - har ek ek tap." % (
                ok_n, len(steps))
        except Exception:
            pass
        if ok_n == len(steps):
            self.settings["setup_done"] = True
            self.save_settings()

    def _p59_do(self, fn):
        try:
            fn()
        except Exception as e:
            self.say("Ye page nahi khula: " + str(e)[:40])
        Clock.schedule_once(self._p59_refresh, 2.5)

    def _p59_next(self):
        for name, why, check, do in self._p59_steps():
            try:
                ok = bool(check())
            except Exception:
                ok = False
            if not ok:
                self.say(name + ": " + why + ". Allow kar dein.")
                return self._p59_do(do)
        self.say("Sab kuch ho gaya! Ab ShutUp band hone par bhi kaam karegi.")
        self._p59_close()

    def _p59_close(self):
        v = getattr(self, "_p59_view", None)
        self._p59_view = None
        self._p59_list = None
        self.settings["setup_seen"] = True
        self.save_settings()
        try:
            autoclass("org.affi.access.AffiBoot").setBg(self._p59_act(), True)
        except Exception:
            pass
        if v:
            v.dismiss()

    # ------------------------------------------------------------ hooks
    def on_start(self):
        first = not self.settings.get("setup_seen")
        if first:
            self.settings["p37_perms_asked"] = True     # the wizard does it instead
        try:
            r = super().on_start()
        except Exception:
            r = None
        try:
            autoclass("org.affi.access.AffiBoot").setBg(self._p59_act(), True)
        except Exception:
            pass
        if first:
            Clock.schedule_once(lambda dt: self.open_setup(), 3)
        return r

    def on_resume(self):
        try:
            r = super().on_resume()
        except Exception:
            r = None
        if getattr(self, "_p59_view", None):
            Clock.schedule_once(self._p59_refresh, 0.8)
        return r

    def run_command(self, text, original=None):
        t = " ".join((text or "").lower().strip(" .!?،").split())
        if t in ("setup karo", "setup kholo", "setup", "permissions setup", "setup kar do", "permission setup",
                 "sab permissions do", "saari permissions do", "ijazat do", "settings setup"):
            Clock.schedule_once(lambda dt: self.open_setup())
            return None
        return super().run_command(text, original)
