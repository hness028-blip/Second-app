# AFFI - AI Assistant
import importlib
try:
    from affi_base import *  # noqa
    from affi_widgets import *  # noqa
    from affi_part1 import AppPart1
    from affi_part2 import AppPart2
    from affi_part3 import AppPart3
    from affi_part4 import AppPart4
    from affi_part5 import AppPart5
    from affi_part6 import AppPart6
    from affi_part7 import AppPart7
    from affi_server import AppServer
except Exception:
    import traceback as _tb
    _ERR = _tb.format_exc()
    from kivy.app import App
    from kivy.uix.textinput import TextInput

    class AffiApp(App):
        def build(self):
            return TextInput(text="AFFI ki koi file missing ya adhoori hai.\n"
                                  "Is screen ka screenshot bhejein.\n\n" + _ERR,
                             readonly=True, font_size=28,
                             background_color=(0, 0, 0, 1),
                             foreground_color=(1, 1, 1, 1))

    AffiApp().run()
    raise SystemExit


# extra parts 8 to 15: if the file is there it is added, if not it is skipped
_EXTRA = []
for _n in range(80, 7, -1):
    _name = "affi_part%d" % _n
    try:
        _m = importlib.import_module(_name)
        _EXTRA.append(getattr(_m, "AppPart%d" % _n))
    except ModuleNotFoundError as _e:
        if getattr(_e, "name", "") != _name:
            write_crash("%s: %s" % (_name, _e))
    except Exception:
        import traceback as _tb2
        write_crash(_name + "\n" + _tb2.format_exc())


class AffiApp(AppServer, *_EXTRA, AppPart7, AppPart6, AppPart1, AppPart2,
              AppPart3, AppPart4, AppPart5, App):
    pass


import traceback
from kivy.base import ExceptionManager, ExceptionHandler


class ShowErrors(ExceptionHandler):
    def handle_exception(self, inst):
        msg = "".join(traceback.format_exception(type(inst), inst, inst.__traceback__))
        write_crash(msg)
        try:
            app = App.get_running_app()
            app.heard_lbl.text = "> error: " + " ".join(str(inst).split())[:70]
        except Exception:
            pass
        return ExceptionManager.PASS


ExceptionManager.add_handler(ShowErrors())

if __name__ == "__main__":
    try:
        AffiApp().run()
    except Exception:
        write_crash(traceback.format_exc())
        raise
