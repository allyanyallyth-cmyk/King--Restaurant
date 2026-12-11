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
      wrapper.style.width = '760px';"""

if source.count(old_position) != 1:
    raise SystemExit(f"Expected one original PDF capture target, found {source.count(old_position)}")
source = source.replace(old_position, new_position, 1)

old_output = """        const blob = await window.html2pdf().set(opt).from(wrapper).outputPdf('blob');
        return blob;"""
new_output = """        const blob = await window.html2pdf().set(opt).from(wrapper).outputPdf('blob');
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
            windowWidth: 900,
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
