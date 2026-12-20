# AFFI - part of the AFFI assistant app. Do not run this file directly;
# main.py starts the app (it loads this file by itself).
# This part: PDF TOOLS (no extra packages, uses Android's own PDF engine)
#   "pdf tools"            -> opens the PDF tools screen
#   "images to pdf"        -> pick photos, makes one PDF
#   "pdf to images"        -> pick a PDF, every page saved as a picture
#   "pdf merge" / "pdf jodo" -> pick 2 or more PDFs, joins them
# On the PDF tools screen also: Split (pages nikalo), Delete pages,
# Rotate, Compress (halka karo).
# Results go to: Download/AFFI  (pictures go to: Pictures/AFFI)
# Note: merge/split/rotate/compress redraw each page as a picture,
# so text in the new PDF can't be selected/copied (it still looks the same).
from affi_base import *  # noqa
from affi_widgets import *  # noqa
import threading
import time

PDF_REQ = 5101
PDF_SCALE = 2.0          # page quality for merge/split/rotate (2 = sharp)
PDF_SMALL = 1.0          # page quality for compress (lower = smaller file)


def parse_pages(spec, total):
    """'1-3,5' -> [0,1,2,4]. Empty -> all pages."""
    spec = (spec or "").replace(" ", "")
    if not spec:
        return list(range(total))
    out = []
    for part in spec.split(","):
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            a = int(a) if a else 1
            b = int(b) if b else total
            for n in range(a, b + 1):
                if 1 <= n <= total and (n - 1) not in out:
                    out.append(n - 1)
        else:
            n = int(part)
            if 1 <= n <= total and (n - 1) not in out:
                out.append(n - 1)
    return out


class AppPart10:

    # ---------------- voice / typed commands ----------------
    def run_command(self, text, original=None):
        t = (text or "").lower().strip()
        if t in ("pdf", "pdf tools", "pdf tool", "pdf kholo", "pdf wala", "پی ڈی ایف"):
            self.open_pdf_tools()
            return
        if ("image" in t or "photo" in t or "tasveer" in t or "picture" in t) \
                and "pdf" in t and ("to pdf" in t or "ki pdf" in t or "se pdf" in t
                                    or "pdf banao" in t or "pdf bana" in t):
            self.pdf_start("img2pdf")
            return
        if "pdf" in t and ("to image" in t or "to photo" in t or "se tasveer" in t
                           or "ki tasveer" in t or "to picture" in t):
            self.pdf_start("pdf2img")
            return
        if "pdf" in t and any(w in t for w in ("merge", "jodo", "jod do", "milao", "mila do")):
            self.pdf_start("merge")
            return
        if "pdf" in t and any(w in t for w in ("compress", "halka", "chota", "chhota", "small")):
            self.pdf_start("compress")
            return
        return super().run_command(text, original)

    # ---------------- the PDF tools screen ----------------
    def open_pdf_tools(self):
        sheet = ModalView(size_hint=(0.95, 0.9), background_color=(0, 0, 0, 0.7),
                          background="")
        box = Card(orientation="vertical", radius=22, fill=SHEET,
                   padding=(dp(14), dp(12)), spacing=dp(8))
        box.add_widget(make_label("PDF Tools", 22, TEXT, bold=True, height=34))
        box.add_widget(make_label("Pages (jaise 1-3,5) - Split / Delete / Rotate ke liye. "
                                  "Khaali = saare pages.", 13, MUTED, height=36))
        pages = TextInput(hint_text="pages: 1-3,5", multiline=False, font_size=sp(16),
                          size_hint_y=None, height=dp(44),
                          background_color=(0.02, 0.03, 0.06, 1),
                          foreground_color=TEXT, hint_text_color=MUTED)
        box.add_widget(pages)
        rot = TextInput(hint_text="rotate: 90 / 180 / 270", text="90", multiline=False,
                        input_filter="int", font_size=sp(16), size_hint_y=None,
                        height=dp(44), background_color=(0.02, 0.03, 0.06, 1),
                        foreground_color=TEXT, hint_text_color=MUTED)
        box.add_widget(rot)
        self.pdf_status_lbl = make_label("Ek tool chuniye", 14, MUTED, height=40)
        box.add_widget(self.pdf_status_lbl)

        sv = ScrollView()
        grid = GridLayout(cols=2, spacing=dp(8), size_hint_y=None)
        grid.bind(minimum_height=grid.setter("height"))
        tools = [
            ("Images > PDF", "img2pdf"), ("PDF > Images", "pdf2img"),
            ("Merge (jodo)", "merge"), ("Split (pages nikalo)", "split"),
            ("Delete pages", "delete"), ("Rotate", "rotate"),
            ("Compress (halka)", "compress"), ("Page count", "info"),
        ]
        for label, op in tools:
            b = PillButton(label, size_hint_y=None, height=dp(54))
            b.bind(on_release=lambda _b, op=op: self.pdf_start(
                op, pages.text.strip(), rot.text.strip()))
            grid.add_widget(b)
        sv.add_widget(grid)
        box.add_widget(sv)
        close = PillButton("Close", size_hint_y=None, height=dp(50))
        close.bind(on_release=lambda *a: sheet.dismiss())
        box.add_widget(close)
        sheet.add_widget(box)
        sheet.open()

    def _pdf_msg(self, text, speak=None):
        def ui(dt):
            try:
                self.pdf_status_lbl.text = text
            except Exception:
                pass
            try:
                self.heard_lbl.text = "> " + text.split("\n")[0][:80]
            except Exception:
                pass
            if speak:
                try:
                    self.say(speak)
                except Exception:
                    pass
        Clock.schedule_once(ui)

    # ---------------- pick files ----------------
    def pdf_start(self, op, pages="", rotate="90"):
        if not ANDROID:
            self._pdf_msg("PDF tools sirf phone par chalte hain.")
            return
        self._pdf_job = (op, pages, rotate)
        many = op in ("img2pdf", "merge")
        mime = "image/*" if op == "img2pdf" else "application/pdf"
        try:
            from android import activity
            if not getattr(self, "_pdf_bound", False):
                activity.bind(on_activity_result=self._pdf_result)
                self._pdf_bound = True
            it = Intent(Intent.ACTION_OPEN_DOCUMENT)
            it.addCategory(Intent.CATEGORY_OPENABLE)
            it.setType(mime)
            if many:
                it.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, True)
            PythonActivity.mActivity.startActivityForResult(it, PDF_REQ)
            self._pdf_msg("Files chuniye..." if many else "File chuniye...",
                          "Photos chuniye." if op == "img2pdf" else
                          ("Do ya zyada PDF chuniye." if op == "merge" else "PDF chuniye."))
        except Exception as e:
            self._pdf_msg("File picker nahi khula: " + str(e)[:60])

    def _pdf_result(self, request_code, result_code, data):
        if request_code != PDF_REQ:
            return
        if result_code != -1 or data is None:
            self._pdf_msg("Koi file nahi chuni.")
            return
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
            self._pdf_msg("Koi file nahi mili.")
            return
        op, pages, rotate = getattr(self, "_pdf_job", ("info", "", "90"))
        self._pdf_msg("Kaam ho raha hai, thoda ruko...", "Kaam shuru, thoda ruko.")
        threading.Thread(target=self._pdf_worker, args=(op, uris, pages, rotate),
                         daemon=True).start()

    # ---------------- the work (background thread) ----------------
    def _pdf_worker(self, op, uris, pages, rotate):
        try:
            if op == "img2pdf":
                n = self._pdf_from_images(uris)
                self._pdf_done("%d photos ki PDF ban gayi." % n)
            elif op == "pdf2img":
                n = self._pdf_to_images(uris[0])
                self._pdf_msg("%d pages ki tasveerein Pictures/AFFI mein save." % n,
                              "%d tasveerein gallery mein save ho gayin." % n)
            elif op == "merge":
                if len(uris) < 2:
                    self._pdf_msg("Merge ke liye kam se kam 2 PDF chuniye.",
                                  "Do PDF chuniye.")
                    return
                n = self._pdf_rebuild(uris, None, 0, PDF_SCALE, "merged")
                self._pdf_done("%d PDF jud gayin, total %d pages." % (len(uris), n))
            elif op == "split":
                n = self._pdf_rebuild(uris[:1], pages, 0, PDF_SCALE, "pages")
                self._pdf_done("%d pages ki nayi PDF ban gayi." % n)
            elif op == "delete":
                total = self._pdf_count(uris[0])
                remove = parse_pages(pages, total) if pages else []
                if not remove:
                    self._pdf_msg("Pehle 'pages' mein likhein kaun se page hatane hain.",
                                  "Kaun se page hatane hain, pehle likhein.")
                    return
                keep = [i for i in range(total) if i not in remove]
                if not keep:
                    self._pdf_msg("Saare page hat jayenge, ye nahi ho sakta.")
                    return
                spec = ",".join(str(i + 1) for i in keep)
                n = self._pdf_rebuild(uris[:1], spec, 0, PDF_SCALE, "deleted")
                self._pdf_done("%d page hata diye, %d bache." % (len(remove), n))
            elif op == "rotate":
                deg = int(rotate or 90) % 360
                if deg not in (90, 180, 270):
                    deg = 90
                n = self._pdf_rebuild(uris[:1], pages, deg, PDF_SCALE, "rotated",
                                      rotate_only=True)
                self._pdf_done("Pages %d degree ghuma diye (%d pages)." % (deg, n))
            elif op == "compress":
                before = self._uri_size(uris[0])
                n, out_uri = self._pdf_rebuild(uris[:1], None, 0, PDF_SMALL, "small",
                                               want_uri=True)
                after = self._uri_size(out_uri)
                if before and after:
                    self._pdf_done("Halki ho gayi: %s se %s (%d pages)."
                                   % (self._kb(before), self._kb(after), n), out_uri)
                else:
                    self._pdf_done("Halki PDF ban gayi (%d pages)." % n, out_uri)
            else:
                n = self._pdf_count(uris[0])
                self._pdf_msg("Is PDF mein %d pages hain." % n, "Is PDF mein %d pages hain." % n)
        except Exception as e:
            write_crash("pdf " + op + ": " + str(e))
            self._pdf_msg("PDF error: " + " ".join(str(e).split())[:80],
                          "PDF mein masla aaya.")
        finally:
            try:
                from jnius import detach
                detach()
            except Exception:
                pass

    def _pdf_done(self, text, uri=None):
        uri = uri or getattr(self, "_pdf_last_uri", None)
        self._pdf_msg(text + "\nDownload/AFFI mein save.", text)
        if uri is not None:
            def open_it(dt):
                try:
                    it = Intent(Intent.ACTION_VIEW)
                    it.setDataAndType(uri, "application/pdf")
                    it.addFlags(1 | 0x10000000)   # READ permission | NEW_TASK
                    PythonActivity.mActivity.startActivity(it)
                except Exception:
                    pass
            Clock.schedule_once(open_it, 1.5)

    # ---------------- android helpers ----------------
    def _resolver(self):
        return PythonActivity.mActivity.getContentResolver()

    def _uri_size(self, uri):
        try:
            pfd = self._resolver().openFileDescriptor(uri, "r")
            n = pfd.getStatSize()
            pfd.close()
            return n
        except Exception:
            return 0

    @staticmethod
    def _kb(n):
        return "%.1f MB" % (n / 1048576.0) if n > 1048576 else "%d KB" % (n // 1024)

    def _new_download(self, name, mime):
        ContentValues = autoclass("android.content.ContentValues")
        MediaColumns = autoclass("android.provider.MediaStore$MediaColumns")
        Downloads = autoclass("android.provider.MediaStore$Downloads")
        cv = ContentValues()
        cv.put(MediaColumns.DISPLAY_NAME, name)
        cv.put(MediaColumns.MIME_TYPE, mime)
        cv.put(MediaColumns.RELATIVE_PATH, "Download/AFFI")
        return self._resolver().insert(Downloads.EXTERNAL_CONTENT_URI, cv)

    def _new_picture(self, name):
        ContentValues = autoclass("android.content.ContentValues")
        MediaColumns = autoclass("android.provider.MediaStore$MediaColumns")
        Media = autoclass("android.provider.MediaStore$Images$Media")
        cv = ContentValues()
        cv.put(MediaColumns.DISPLAY_NAME, name)
        cv.put(MediaColumns.MIME_TYPE, "image/jpeg")
        cv.put(MediaColumns.RELATIVE_PATH, "Pictures/AFFI")
        return self._resolver().insert(Media.EXTERNAL_CONTENT_URI, cv)

    def _open_renderer(self, uri):
        PdfRenderer = autoclass("android.graphics.pdf.PdfRenderer")
        pfd = self._resolver().openFileDescriptor(uri, "r")
        return PdfRenderer(pfd), pfd

    def _pdf_count(self, uri):
        r, pfd = self._open_renderer(uri)
        n = r.getPageCount()
        r.close()
        pfd.close()
        return n

    def _render_page(self, renderer, i, scale):
        Bitmap = autoclass("android.graphics.Bitmap")
        Config = autoclass("android.graphics.Bitmap$Config")
        page = renderer.openPage(i)
        pw, ph = page.getWidth(), page.getHeight()
        bmp = Bitmap.createBitmap(max(1, int(pw * scale)), max(1, int(ph * scale)),
                                  Config.ARGB_8888)
        bmp.eraseColor(-1)                     # white background
        page.render(bmp, None, None, 1)        # 1 = RENDER_MODE_FOR_DISPLAY
        page.close()
        return bmp, pw, ph

    def _add_page(self, doc, num, bmp, pw, ph, deg=0):
        """Draw a bitmap onto a new PDF page of pw x ph points, turned by deg."""
        PageInfoBuilder = autoclass("android.graphics.pdf.PdfDocument$PageInfo$Builder")
        Matrix = autoclass("android.graphics.Matrix")
        Paint = autoclass("android.graphics.Paint")
        if deg in (90, 270):
            out_w, out_h = ph, pw
        else:
            out_w, out_h = pw, ph
        info = PageInfoBuilder(int(out_w), int(out_h), num).create()
        page = doc.startPage(info)
        canvas = page.getCanvas()
        m = Matrix()
        m.setScale(float(pw) / bmp.getWidth(), float(ph) / bmp.getHeight())
        if deg == 90:
            m.postRotate(90.0)
            m.postTranslate(float(ph), 0.0)
        elif deg == 180:
            m.postRotate(180.0)
            m.postTranslate(float(pw), float(ph))
        elif deg == 270:
            m.postRotate(270.0)
            m.postTranslate(0.0, float(pw))
        p = Paint()
        p.setFilterBitmap(True)
        canvas.drawBitmap(bmp, m, p)
        doc.finishPage(page)

    def _save_doc(self, doc, base):
        name = "%s_%s.pdf" % (base, time.strftime("%Y%m%d_%H%M%S"))
        uri = self._new_download(name, "application/pdf")
        out = self._resolver().openOutputStream(uri)
        doc.writeTo(out)
        out.close()
        doc.close()
        self._pdf_last_uri = uri
        return uri

    # ---------------- the tools ----------------
    def _pdf_rebuild(self, uris, pages, deg, scale, base, rotate_only=False,
                     want_uri=False):
        """Copy pages of one or more PDFs into a new PDF.
        pages: which pages to keep (split) or, with rotate_only, which to turn."""
        PdfDocument = autoclass("android.graphics.pdf.PdfDocument")
        doc = PdfDocument()
        num = 0
        for uri in uris:
            r, pfd = self._open_renderer(uri)
            total = r.getPageCount()
            if rotate_only:
                keep = list(range(total))
                turn = parse_pages(pages, total) if pages else keep
            else:
                keep = parse_pages(pages, total) if pages else list(range(total))
                turn = keep if deg else []
            for i in keep:
                num += 1
                self._pdf_msg("Page %d bana raha hoon..." % num)
                bmp, pw, ph = self._render_page(r, i, scale)
                self._add_page(doc, num, bmp, pw, ph, deg if i in turn else 0)
                bmp.recycle()
            r.close()
            pfd.close()
        if num == 0:
            doc.close()
            raise Exception("koi page nahi chuna gaya")
        uri = self._save_doc(doc, "AFFI_" + base)
        return (num, uri) if want_uri else num

    def _pdf_to_images(self, uri):
        CompressFormat = autoclass("android.graphics.Bitmap$CompressFormat")
        r, pfd = self._open_renderer(uri)
        total = r.getPageCount()
        stamp = time.strftime("%Y%m%d_%H%M%S")
        for i in range(total):
            self._pdf_msg("Page %d / %d..." % (i + 1, total))
            bmp, pw, ph = self._render_page(r, i, PDF_SCALE)
            out_uri = self._new_picture("AFFI_page%d_%s.jpg" % (i + 1, stamp))
            out = self._resolver().openOutputStream(out_uri)
            bmp.compress(CompressFormat.JPEG, 90, out)
            out.close()
            bmp.recycle()
        r.close()
        pfd.close()
        return total

    def _load_image(self, uri, max_side=1600):
        BitmapFactory = autoclass("android.graphics.BitmapFactory")
        Options = autoclass("android.graphics.BitmapFactory$Options")
        res = self._resolver()
        o = Options()
        o.inJustDecodeBounds = True
        st = res.openInputStream(uri)
        BitmapFactory.decodeStream(st, None, o)
        st.close()
        sample = 1
        while max(o.outWidth, o.outHeight) // (sample * 2) >= max_side:
            sample *= 2
        o2 = Options()
        o2.inSampleSize = sample
        st = res.openInputStream(uri)
        bmp = BitmapFactory.decodeStream(st, None, o2)
        st.close()
        if bmp is None:
            raise Exception("ek file picture nahi hai")
        return bmp

    def _pdf_from_images(self, uris):
        PdfDocument = autoclass("android.graphics.pdf.PdfDocument")
        doc = PdfDocument()
        n = 0
        for uri in uris:
            n += 1
            self._pdf_msg("Photo %d / %d..." % (n, len(uris)))
            bmp = self._load_image(uri)
            w, h = bmp.getWidth(), bmp.getHeight()
            pw = 595                               # A4 width in points
            ph = max(1, int(round(pw * float(h) / w)))
            self._add_page(doc, n, bmp, pw, ph, 0)
            bmp.recycle()
        self._save_doc(doc, "AFFI_photos")
        return n
