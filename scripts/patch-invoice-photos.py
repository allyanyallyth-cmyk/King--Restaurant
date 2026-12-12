from pathlib import Path

path = Path("www/index.html")
source = path.read_text(encoding="utf-8")

old_header = """                <th style="border:1px solid #cbd5e1; padding:8px; text-align:right;">السبب</th>
                <th style="border:1px solid #cbd5e1; padding:8px; text-align:right;">المبلغ</th>"""
new_header = """                <th style="border:1px solid #cbd5e1; padding:8px; text-align:right;">السبب</th>
                <th style="border:1px solid #cbd5e1; padding:8px; text-align:center; width:92px;">صورة الفاتورة</th>
                <th style="border:1px solid #cbd5e1; padding:8px; text-align:right; white-space:nowrap;">المبلغ</th>"""
if source.count(old_header) != 1:
    raise SystemExit(f"Invoice PDF header target expected once, found {source.count(old_header)}")
source = source.replace(old_header, new_header, 1)

old_empty = """<tr><td colspan="6" style="border:1px solid #cbd5e1; padding:12px; text-align:center;">لا توجد فواتير مسجلة</td></tr>"""
new_empty = """<tr><td colspan="7" style="border:1px solid #cbd5e1; padding:12px; text-align:center;">لا توجد فواتير مسجلة</td></tr>"""
if source.count(old_empty) != 1:
    raise SystemExit(f"Invoice PDF empty row target expected once, found {source.count(old_empty)}")
source = source.replace(old_empty, new_empty, 1)

old_row = """                  <td style="border:1px solid #cbd5e1; padding:8px;">${escapeHtml(inv.reason)}</td>
                  <td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${Number(inv.amount).toLocaleString('en-US')} ريال</td>"""
new_row = """                  <td style="border:1px solid #cbd5e1; padding:8px; line-height:1.6;">${escapeHtml(inv.reason)}</td>
                  <td style="border:1px solid #cbd5e1; padding:6px; text-align:center; vertical-align:middle;">
                    ${(inv.photo || inv.image || inv.attachment || inv.imageData || inv.receiptImage)}
                      ? `<img src="${inv.photo || inv.image || inv.attachment || inv.imageData || inv.receiptImage}" alt="صورة إثبات الفاتورة ${escapeHtml(inv.invoiceNum)}" style="display:block; width:76px; height:88px; max-width:76px; object-fit:contain; margin:0 auto; padding:3px; border:1px solid #cbd5e1; border-radius:7px; background:#fff;" />`
                      : '<span style="font-size:10px; color:#94a3b8;">لا يوجد مرفق</span>'}
                  </td>
                  <td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold; white-space:nowrap;">${Number(inv.amount).toLocaleString('en-US')} ريال</td>"""
if source.count(old_row) != 1:
    raise SystemExit(f"Invoice PDF row target expected once, found {source.count(old_row)}")
source = source.replace(old_row, new_row, 1)

old_total = """          <p style="font-size:13px; font-weight:bold; margin-top:8px;">إجمالي المرتجع: ${retTotal.toLocaleString('en-US')} ريال | إجمالي ضيافة الموظفين: ${guestTotal.toLocaleString('en-US')} ريال</p>"""
new_total = old_total + """
          <p style="font-size:10px; color:#64748b; margin-top:4px;">صور الفواتير المرفقة معروضة داخل الجدول كصور إثبات مصغرة، ويمكن تكبيرها من شاشة الفواتير داخل التطبيق.</p>
          <section style="margin-top:18px; page-break-inside:auto;">
            <h3 style="margin:0 0 10px; color:#166534; border-bottom:2px solid #d1d5db; padding-bottom:6px;">المرفقات المصورة لفواتير المرتجع</h3>
            <div style="display:flex; flex-wrap:wrap; gap:12px; align-items:flex-start;">
              ${(state.specialInvoices || []).filter(inv => inv && inv.type === 'return' && (inv.photo || inv.image || inv.attachment || inv.imageData || inv.receiptImage)).map(inv => {
                const image = inv.photo || inv.image || inv.attachment || inv.imageData || inv.receiptImage;
                return `<article style="width:calc(50% - 6px); min-width:220px; box-sizing:border-box; border:1px solid #cbd5e1; border-radius:10px; padding:10px; margin:0 0 10px; background:#fff; page-break-inside:avoid;">
                  <div style="font-weight:bold; font-size:12px; margin-bottom:5px;">فاتورة مرتجع ${escapeHtml(inv.invoiceNum || inv.number || '—')}</div>
                  <div style="font-size:11px; color:#475569; line-height:1.7;">${escapeHtml(inv.employee || inv.worker || inv.staffName || '—')} · ${escapeHtml(inv.reason || inv.description || '—')} · ${Number(inv.amount || 0).toLocaleString('en-US')} ريال</div>
                  <img src="${image}" alt="صورة فاتورة المرتجع" style="display:block; width:100%; max-height:300px; object-fit:contain; margin:8px auto 0; border:1px solid #e2e8f0; border-radius:7px; background:#f8fafc;" />
                </article>`;
              }).join('') || '<p style="font-size:11px;color:#94a3b8;">لا توجد صور مرفقة لفواتير المرتجع.</p>'}
            </div>
          </section>"""
if source.count(old_total) != 1:
    raise SystemExit(f"Invoice PDF total target expected once, found {source.count(old_total)}")
source = source.replace(old_total, new_total, 1)

path.write_text(source, encoding="utf-8")
print("Invoice PDF photo attachments patch applied successfully.")
