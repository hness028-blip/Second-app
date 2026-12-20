package org.affi.access;

import android.graphics.Bitmap;
import android.os.Build;
import android.util.Base64;
import android.view.Display;

import java.io.ByteArrayOutputStream;
import java.util.concurrent.Executor;

/**
 * Takes a picture of the screen through ShutUp's Accessibility service (Android 11+),
 * so Gemini can really SEE it (Instagram stories, photos, videos, any app), not only its text.
 * Python: AffiShot.take() -> then poll AffiShot.state() until "ok"/"error", read AffiShot.b64().
 */
public class AffiShot {
    private static volatile String state = "idle";
    private static volatile String data = "";
    private static volatile String err = "";

    public static String state() { return state; }
    public static String b64() { return data; }
    public static String error() { return err; }

    public static boolean take() {
        data = "";
        err = "";
        final AffiAccess a = AffiAccess.instance;
        if (a == null) { state = "error"; err = "accessibility off"; return false; }
        if (Build.VERSION.SDK_INT < 30) { state = "error"; err = "android too old"; return false; }
        if (AffiDo.isPrivate(AffiAccess.currentPkg())) { state = "error"; err = "private app"; return false; }
        state = "busy";
        try {
            Executor ex = new Executor() { public void execute(Runnable r) { new Thread(r).start(); } };
            a.takeScreenshot(Display.DEFAULT_DISPLAY, ex,
                    new android.accessibilityservice.AccessibilityService.TakeScreenshotCallback() {
                        @Override
                        public void onSuccess(android.accessibilityservice.AccessibilityService.ScreenshotResult res) {
                            try {
                                Bitmap hw = Bitmap.wrapHardwareBuffer(res.getHardwareBuffer(), res.getColorSpace());
                                Bitmap sw = hw.copy(Bitmap.Config.ARGB_8888, false);
                                hw.recycle();
                                try { res.getHardwareBuffer().close(); } catch (Throwable ignored) { }
                                int w = sw.getWidth(), h = sw.getHeight();
                                float k = 1024f / Math.max(w, h);
                                Bitmap small = k < 1 ? Bitmap.createScaledBitmap(sw, Math.round(w * k), Math.round(h * k), true) : sw;
                                ByteArrayOutputStream bo = new ByteArrayOutputStream();
                                small.compress(Bitmap.CompressFormat.JPEG, 72, bo);
                                data = Base64.encodeToString(bo.toByteArray(), Base64.NO_WRAP);
                                state = "ok";
                            } catch (Throwable e) {
                                err = "picture: " + e.getMessage();
                                state = "error";
                            }
                        }

                        @Override
                        public void onFailure(int code) {
                            err = code == 3 ? "too fast, try again" : ("screenshot failed " + code);
                            state = "error";
                        }
                    });
            return true;
        } catch (Throwable e) {
            err = "screenshot: " + e.getMessage();
            state = "error";
            return false;
        }
    }
}
