from pathlib import Path

path = Path("www/index.html")
source = path.read_text(encoding="utf-8")

old_position = """      wrapper.style.position = 'fixed';
      wrapper.style.left = '-9999px';
      wrapper.style.top = '0';
      wrapper.style.width = '760px';"""
new_position = """      // Keep the report in a deterministic document layout for html2canvas.
      wrapper.style.position = 'absolute';
      wrapper.style.left = '0';
      wrapper.style.top = '0';
      wrapper.style.zIndex = '2147483647';
      wrapper.style.pointerEvents = 'none';
      wrapper.style.width = '760px';
      wrapper.style.minWidth = '760px';
      wrapper.style.maxWidth = '760px';
      wrapper.style.margin = '0';
      wrapper.style.padding = '0';
      wrapper.style.boxSizing = 'border-box';
      wrapper.style.overflow = 'visible';"""

if source.count(old_position) != 1:
    raise SystemExit(f"Expected one original PDF capture target, found {source.count(old_position)}")
source = source.replace(old_position, new_position, 1)

old_output = """        const blob = await window.html2pdf().set(opt).from(wrapper).outputPdf('blob');
        return blob;"""
new_output = """        if (!html || html.replace(/<[^>]*>/g, '').trim().length < 20) {
          throw new Error('لا توجد بيانات كافية داخل التقرير لإنشاء PDF');
        }
        if (wrapper.scrollWidth < 100 || wrapper.scrollHeight < 100) {
          throw new Error('مساحة التقرير غير صالحة للتصوير؛ أعد فتح التقرير وحاول مجدداً');
        }

        // Wait for the browser to finish layout, fonts and report images before capture.
        if (document.fonts && document.fonts.ready) await document.fonts.ready;
        const reportImages = Array.from(wrapper.querySelectorAll('img'));
        await Promise.all(reportImages.map(img => {
          if (img.complete) return Promise.resolve();
          return new Promise(resolve => {
            img.onload = resolve;
            img.onerror = resolve;
            setTimeout(resolve, 4000);
          });
        }));
        await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));

        // Capture the report DOM directly. Passing the resulting canvas to html2pdf
        // avoids html2pdf worker canvas-stage issues observed inside Android WebView.
        if (typeof window.html2canvas !== 'function') {
          throw new Error('مكتبة تصوير التقرير غير متاحة داخل التطبيق');
        }
        const canvas = await window.html2canvas(wrapper, {
          ...opt.html2canvas,
          width: Math.max(wrapper.scrollWidth, 760),
          height: Math.max(wrapper.scrollHeight, 100),
          windowWidth: Math.max(760, wrapper.scrollWidth),
          windowHeight: Math.max(wrapper.scrollHeight + 200, 1400),
          scrollX: 0,
          scrollY: 0,
          scale: 2,
          backgroundColor: '#ffffff',
          logging: true
        });
        if (!canvas || canvas.width < 100 || canvas.height < 100) {
          const cw = canvas ? canvas.width : 0;
          const ch = canvas ? canvas.height : 0;
          throw new Error('فشل تصوير التقرير: أبعاد الصورة ' + cw + '×' + ch + '، أبعاد التقرير ' + wrapper.scrollWidth + '×' + wrapper.scrollHeight);
        }
        const ctx = canvas.getContext('2d', { willReadFrequently: true });
        if (!ctx) throw new Error('تعذر فحص صورة التقرير قبل حفظ PDF');
        const pixels = ctx.getImageData(0, 0, canvas.width, canvas.height).data;
        const stride = Math.max(4, Math.floor((canvas.width * canvas.height) / 12000) * 4);
        let visiblePixels = 0;
        for (let i = 0; i < pixels.length; i += stride) {
          if (pixels[i] < 238 || pixels[i + 1] < 238 || pixels[i + 2] < 238) {
            visiblePixels++;
            if (visiblePixels >= 30) break;
          }
        }
        if (visiblePixels < 30) {
          throw new Error('صورة التقرير التقطت لكنها بيضاء؛ تحقق من محتوى قالب التقرير');
        }

        const pdfOpt = {
          ...opt,
          margin: [8, 8, 8, 8],
          pagebreak: { mode: ['css', 'legacy'] },
          jsPDF: {
            ...(opt.jsPDF || {}),
            unit: 'mm',
            format: 'a4',
            orientation: 'portrait'
          }
        };
        // Crop to the report's real visible bounds. RTL templates can be aligned
        // to the right edge of a fixed-width capture surface, leaving a huge blank
        // left gutter that html2pdf incorrectly scales into the final PDF.
        const rgba = ctx.getImageData(0, 0, canvas.width, canvas.height).data;
        let minX = canvas.width, minY = canvas.height, maxX = -1, maxY = -1;
        for (let y = 0; y < canvas.height; y++) {
          for (let x = 0; x < canvas.width; x++) {
            const p = (y * canvas.width + x) * 4;
            if (rgba[p + 3] > 8 && (rgba[p] < 246 || rgba[p + 1] < 246 || rgba[p + 2] < 246)) {
              if (x < minX) minX = x;
              if (x > maxX) maxX = x;
              if (y < minY) minY = y;
              if (y > maxY) maxY = y;
            }
          }
        }
        if (maxX < minX || maxY < minY) throw new Error('تعذر تحديد حدود محتوى التقرير');
        const pad = 24;
        minX = Math.max(0, minX - pad); minY = Math.max(0, minY - pad);
        maxX = Math.min(canvas.width - 1, maxX + pad); maxY = Math.min(canvas.height - 1, maxY + pad);
        const contentW = maxX - minX + 1, contentH = maxY - minY + 1;
        const pageWidth = 1400;
        const normalized = document.createElement('canvas');
        normalized.width = pageWidth;
        normalized.height = Math.max(1, Math.round(contentH * pageWidth / contentW));
        normalized.getContext('2d').fillStyle = '#ffffff';
        normalized.getContext('2d').fillRect(0, 0, normalized.width, normalized.height);
        normalized.getContext('2d').drawImage(canvas, minX, minY, contentW, contentH, 0, 0, normalized.width, normalized.height);

        // Assemble a standards-compliant multi-page A4 PDF from JPEG page slices.
        // This bypasses html2pdf's second canvas conversion and keeps all RTL columns.
        const pageH = Math.floor(pageWidth * 297 / 210);
        const enc = new TextEncoder();
        const ascii = value => enc.encode(value);
        const objects = [];
        const pageImages = [];
        for (let y = 0; y < normalized.height; y += pageH) {
          const h = Math.min(pageH, normalized.height - y);
          const slice = document.createElement('canvas');
          slice.width = pageWidth; slice.height = h;
          slice.getContext('2d').drawImage(normalized, 0, y, pageWidth, h, 0, 0, pageWidth, h);
          const encoded = slice.toDataURL('image/jpeg', 0.94).split(',')[1];
          const binary = atob(encoded);
          const jpg = new Uint8Array(binary.length);
          for (let i = 0; i < binary.length; i++) jpg[i] = binary.charCodeAt(i);
          pageImages.push({ jpg, width: pageWidth, height: h });
        }
        if (!pageImages.length) throw new Error('لم يتم إنشاء صفحات التقرير');
        const pageRefs = pageImages.map((_, i) => (3 + i * 3) + ' 0 R').join(' ');
        objects.push(ascii('<< /Type /Catalog /Pages 2 0 R >>'));
        objects.push(ascii('<< /Type /Pages /Count ' + pageImages.length + ' /Kids [' + pageRefs + '] >>'));
        pageImages.forEach((page, i) => {
          const pageId = 3 + i * 3, imageId = pageId + 1, contentId = pageId + 2;
          const mediaW = 595.28, mediaH = 841.89;
          const drawH = mediaW * page.height / page.width;
          objects.push(ascii('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595.28 841.89] /Resources << /XObject << /Im0 ' + imageId + ' 0 R >> >> /Contents ' + contentId + ' 0 R >>'));
          objects.push({ image: page.jpg, width: page.width, height: page.height });
          objects.push({ stream: ascii('q ' + mediaW + ' 0 0 ' + drawH + ' 0 ' + (mediaH - drawH) + ' cm /Im0 Do Q') });
        });
        const chunks = [];
        const offsets = [0];
        let byteLength = 0;
        const append = bytes => { chunks.push(bytes); byteLength += bytes.length; };
        append(ascii('%PDF-1.4\\n%RTLREPORT\\n'));
        objects.forEach((object, index) => {
          offsets.push(byteLength);
          append(ascii((index + 1) + ' 0 obj\\n'));
          if (object.image) {
            append(ascii('<< /Type /XObject /Subtype /Image /Width ' + object.width + ' /Height ' + object.height + ' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ' + object.image.length + ' >>\\nstream\\n'));
            append(object.image);
            append(ascii('\\nendstream'));
          } else if (object.stream) {
            append(ascii('<< /Length ' + object.stream.length + ' >>\\nstream\\n'));
            append(object.stream);
            append(ascii('\\nendstream'));
          } else append(object);
          append(ascii('\\nendobj\\n'));
        });
        const xrefOffset = byteLength;
        append(ascii('xref\\n0 ' + (objects.length + 1) + '\\n0000000000 65535 f \\n'));
        offsets.slice(1).forEach(offset => append(ascii(String(offset).padStart(10, '0') + ' 00000 n \\n')));
        append(ascii('trailer\\n<< /Size ' + (objects.length + 1) + ' /Root 1 0 R >>\\nstartxref\\n' + xrefOffset + '\\n%%EOF'));
        const blob = new Blob(chunks, { type: 'application/pdf' });
        if (blob.size < 3000 || await blob.slice(0, 5).text() !== '%PDF-') {
          throw new Error('تعذر التحقق من ملف PDF متعدد الصفحات');
        }
        if (!blob || blob.size < 3000) {
          throw new Error('PDF output is empty or too small to contain the report');
        }
        const signature = await blob.slice(0, 5).text();
        if (signature !== '%PDF-') {
          throw new Error('Generated file is not a valid PDF');
        }
        return blob;"""

if source.count(old_output) != 1:
    raise SystemExit(f"Expected one PDF output block, found {source.count(old_output)}")
source = source.replace(old_output, new_output, 1)

old_canvas = "html2canvas: { scale: 2, useCORS: true, backgroundColor: '#ffffff' },"
new_canvas = """html2canvas: {
            scale: 2,
            useCORS: true,
            backgroundColor: '#ffffff',
            windowWidth: 760,
            windowHeight: Math.max(wrapper.scrollHeight + 100, 1200),
            scrollX: 0,
            scrollY: 0
          },"""
if source.count(old_canvas) != 1:
    raise SystemExit(f"Expected one html2canvas options block, found {source.count(old_canvas)}")
source = source.replace(old_canvas, new_canvas, 1)

old_revoke = """        a.click();
        document.body.removeChild(a);
        URL.revokeObjectURL(url);
        setShareStatus('✓ تم تنزيل ملف الـ PDF بنجاح! يمكنك إرفاقه في واتساب أو البريد.');"""
new_revoke = """        a.click();
        document.body.removeChild(a);
        // Android WebView may still be reading the blob URL after the click returns.
        // Revoke only after the download manager has had time to consume the file.
        setTimeout(() => URL.revokeObjectURL(url), 60000);
        setShareStatus('✓ تم تنزيل ملف الـ PDF بنجاح! يمكنك إرفاقه في واتساب أو البريد.');"""
if source.count(old_revoke) != 1:
    raise SystemExit(f"Expected one PDF download URL lifecycle block, found {source.count(old_revoke)}")
source = source.replace(old_revoke, new_revoke, 1)

old_share_revoke = """        a.click();
        document.body.removeChild(a);
        URL.revokeObjectURL(url);
        setShareStatus('✓ تم تنزيل ملف الـ PDF! (مشاركة الملفات المباشرة تتطلب فتح التطبيق في متصفح الجوال، يمكنك الآن إرفاق الملف المحمّل في واتساب).', true);"""
new_share_revoke = """        a.click();
        document.body.removeChild(a);
        setTimeout(() => URL.revokeObjectURL(url), 60000);
        setShareStatus('✓ تم تنزيل ملف الـ PDF! (مشاركة الملفات المباشرة تتطلب فتح التطبيق في متصفح الجوال، يمكنك الآن إرفاق الملف المحمّل في واتساب).', true);"""
if source.count(old_share_revoke) != 1:
    raise SystemExit(f"Expected one PDF share fallback URL lifecycle block, found {source.count(old_share_revoke)}")
source = source.replace(old_share_revoke, new_share_revoke, 1)

path.write_text(source, encoding="utf-8")
print("PDF capture viewport and Android download URL lifecycle fixed.")
