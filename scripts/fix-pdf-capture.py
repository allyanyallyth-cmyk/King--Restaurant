from pathlib import Path

path = Path("www/index.html")
source = path.read_text(encoding="utf-8")

old_position = """      wrapper.style.position = 'fixed';
      wrapper.style.left = '-9999px';
      wrapper.style.top = '0';
      wrapper.style.width = '760px';"""
new_position = """      // Capture inside the WebView viewport; off-screen elements can render as blank canvases.
      wrapper.style.position = 'fixed';
      wrapper.style.left = '0';
      wrapper.style.top = '0';
      wrapper.style.zIndex = '2147483647';
      wrapper.style.pointerEvents = 'none';
      wrapper.style.width = '760px';"""

if source.count(old_position) != 1:
    raise SystemExit(f"Expected one off-screen PDF capture target, found {source.count(old_position)}")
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

path.write_text(source, encoding="utf-8")
print("PDF capture target corrected and PDF output validation added.")
