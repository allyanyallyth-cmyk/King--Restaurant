from pathlib import Path

path = Path('www/index.html')
source = path.read_text(encoding='utf-8')

start_marker = '              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">1. إجمالي المبيعات (قبل المرتجع)</th>'
if source.count(start_marker) != 1:
    raise SystemExit('Expected the existing numbered financial rows exactly once')
start = source.index(start_marker)
row9 = source.index('9. (=) صافي الإيراد النهائي', start)
end = source.index('</tr>', row9) + len('</tr>')

new_rows = '''              <tr><th colspan="2" style="border:1px solid #cbd5e1; padding:9px 10px; text-align:right; background:#e2e8f0; color:#0f172a; font-weight:800;">ملخص المبيعات</th></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f8fafc;">إجمالي المبيعات</th><td style="border:1px solid #cbd5e1; padding:8px;">§{totals.grossSales.toLocaleString('en-US')} ريال</td></tr>
              §{totals.cashReturns !== 0 ? ¤<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fff7f7; color:#b91c1c;">المرتجعات النقدية (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">§{totals.cashReturns.toLocaleString('en-US')} ريال</td></tr>¤ : ''}
              §{totals.voids !== 0 ? ¤<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fffbeb; color:#92400e;">ملغيات مسجلة بالخطأ (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#92400e;">§{totals.voids.toLocaleString('en-US')} ريال</td></tr>¤ : ''}
              <tr style="background:#ecfdf5;"><th style="border:1px solid #cbd5e1; padding:9px; font-weight:800; color:#065f46;">صافي المبيعات</th><td style="border:1px solid #cbd5e1; padding:9px; font-weight:800; color:#065f46;">§{totals.netSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th colspan="2" style="border:1px solid #cbd5e1; padding:9px 10px; text-align:right; background:#e2e8f0; color:#0f172a; font-weight:800;">تفاصيل التحصيل</th></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f8fafc;">مبيعات الكاش</th><td style="border:1px solid #cbd5e1; padding:8px;">§{totals.cashSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f8fafc;">مبيعات الشبكة</th><td style="border:1px solid #cbd5e1; padding:8px;">§{totals.cardSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th colspan="2" style="border:1px solid #cbd5e1; padding:9px 10px; text-align:right; background:#e2e8f0; color:#0f172a; font-weight:800;">حركة وجرد الدرج</th></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f8fafc;">كاش المبيعات</th><td style="border:1px solid #cbd5e1; padding:8px;">§{totals.cashSales.toLocaleString('en-US')} ريال</td></tr>
              §{totals.cashReturns !== 0 ? ¤<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fff7f7; color:#b91c1c;">المرتجعات النقدية (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">§{totals.cashReturns.toLocaleString('en-US')} ريال</td></tr>¤ : ''}
              §{totals.voids !== 0 ? ¤<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fffbeb; color:#92400e;">ملغيات مسجلة بالخطأ (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#92400e;">§{totals.voids.toLocaleString('en-US')} ريال</td></tr>¤ : ''}
              §{totals.expenses !== 0 ? ¤<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fff7f7; color:#b91c1c;">(-) المصاريف النقدية</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">-§{totals.expenses.toLocaleString('en-US')} ريال</td></tr>¤ : ''}
              §{totals.hospitality !== 0 ? ¤<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fff7f7; color:#b91c1c;">ضيافة الموظفين (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">§{totals.hospitality.toLocaleString('en-US')} ريال</td></tr>¤ : ''}
              <tr style="background:#fffbeb;"><th style="border:1px solid #cbd5e1; padding:9px; font-weight:800; color:#92400e;">صافي الكاش المتوقع بالدرج</th><td style="border:1px solid #cbd5e1; padding:9px; font-weight:800; color:#92400e;">§{totals.expectedCash.toLocaleString('en-US')} ريال</td></tr>'''.replace('§', '$').replace('¤', chr(96))
source = source[:start] + new_rows + source[end:]

old_short = "const shortText = document.getElementById('eod-shortages-summary').value || 'لا توجد نواقص.';"
new_short = "const shortText = (document.getElementById('eod-shortages-summary').value || 'لا توجد نواقص.').split(/\\s*\\|\\s*/).join('\\n');"
if source.count(old_short) != 1:
    raise SystemExit('Expected one saved shortage text assignment')
source = source.replace(old_short, new_short, 1)

if source.count(".join(' | ')") != 2:
    raise SystemExit('Expected two automatic pipe-separated stock lists')
source = source.replace(".join(' | ')", ".join('\\n')")

share_start = source.index('      const totals = getAccountingTotals();', source.index('function buildShareText(page)'))
share_label = source.index('ملاحظات المشرف:', share_start)
share_end = source.index(';', share_label) + 1
new_share = """      const totals = getAccountingTotals();
      const lowItems = state.inventory.filter(i => i.endQty < 5);
      const low = lowItems.length
        ? lowItems.map(i => '• ' + i.name + ' (المتبقي: ' + i.endQty + ')').join('\\\\n')
        : 'لا توجد نواقص';
      return header +
        '\\\\n📊 *تقرير نهاية اليوم*\\\\n\\\\n' +
        '*ملخص المبيعات*\\\\n' +
        'إجمالي المبيعات: ' + totals.grossSales.toLocaleString('en-US') + ' ريال\\\\n' +
        (totals.cashReturns !== 0 ? 'المرتجعات النقدية (للتوثيق فقط): ' + totals.cashReturns.toLocaleString('en-US') + ' ريال\\n' : '') +
        (totals.voids !== 0 ? 'ملغيات مسجلة بالخطأ (للتوثيق فقط): ' + totals.voids.toLocaleString('en-US') + ' ريال\\n' : '') +
        '*صافي المبيعات: ' + totals.netSales.toLocaleString('en-US') + ' ريال*\\\\n\\\\n' +
        '*تفاصيل التحصيل*\\\\n' +
        'مبيعات الكاش: ' + totals.cashSales.toLocaleString('en-US') + ' ريال\\\\n' +
        'مبيعات الشبكة: ' + totals.cardSales.toLocaleString('en-US') + ' ريال\\\\n\\\\n' +
        '*حركة وجرد الدرج*\\\\n' +
        'كاش المبيعات: ' + totals.cashSales.toLocaleString('en-US') + ' ريال\\\\n' +
        (totals.cashReturns !== 0 ? 'المرتجعات النقدية (للتوثيق فقط): ' + totals.cashReturns.toLocaleString('en-US') + ' ريال\\n' : '') +
        (totals.voids !== 0 ? 'ملغيات مسجلة بالخطأ (للتوثيق فقط): ' + totals.voids.toLocaleString('en-US') + ' ريال\\n' : '') +
        (totals.expenses !== 0 ? '(-) المصاريف النقدية: ' + totals.expenses.toLocaleString('en-US') + ' ريال\\\\n' : '') +
        (totals.hospitality !== 0 ? 'ضيافة الموظفين (للتوثيق فقط): ' + totals.hospitality.toLocaleString('en-US') + ' ريال\\\\n' : '') +
        '*صافي الكاش المتوقع بالدرج: ' + totals.expectedCash.toLocaleString('en-US') + ' ريال*\\\\n\\\\n' +
        '*ملخص التشغيل*\\\\n' +
        'الطلبات: ' + (Number(state.orders) || 0) + '\\\\n' +
        'الحضور: ' + present + ' حاضر / ' + absent + ' غائب\\\\n' +
        'الشكاوى: ' + state.complaints.length + '\\\\n' +
        'نواقص المخزون:\\\\n' + low + '\\\\n' +
        'ملاحظات المشرف: ' + (state.eodNotes || 'لا توجد');"""
source = source[:share_start] + new_share + source[share_end:]

path.write_text(source, encoding='utf-8')
print('EOD report layout updated: three financial groups, conditional zero deductions and vertical stock shortages.')
