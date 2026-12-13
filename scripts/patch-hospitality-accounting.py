from pathlib import Path

p = Path('www/index.html')
s = p.read_text(encoding='utf-8')

def once(old, new, label):
    global s
    count = s.count(old)
    if count != 1:
        raise SystemExit(f'{label}: expected exactly one match, found {count}')
    s = s.replace(old, new, 1)

once(
    'const netSalesCents = grossCents - totalDeductionsCents;',
    'const netSalesCents = grossCents - totalDeductionsCents - hospitalityCents;',
    'net sales formula'
)
once(
    'const expectedCashCents = cashCents - cashReturnsCents - voidsCents - expenseCents;',
    'const expectedCashCents = cashCents - cashReturnsCents - voidsCents - hospitalityCents - expenseCents;',
    'expected cash formula'
)
once(
    'const finalRevenueCents = netSalesCents - expenseCents - hospitalityCents;',
    'const finalRevenueCents = netSalesCents - expenseCents;',
    'final revenue formula without duplicate hospitality deduction'
)

pdf_void = """              \${totals.voids !== 0 ? \`<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#fffbeb; color:#92400e;">(-) ملغيات مسجلة بالخطأ</th><td style="border:1px solid #cbd5e1; padding:8px; color:#92400e;">-\${totals.voids.toLocaleString('en-US')} ريال</td></tr>\` : ''}
"""
pdf_hospitality = pdf_void + """              \${totals.hospitality !== 0 ? \`<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#eef2ff; color:#3730a3;">(-) ضيافة ضيوف الموظفين</th><td style="border:1px solid #cbd5e1; padding:8px; color:#3730a3;">-\${totals.hospitality.toLocaleString('en-US')} ريال</td></tr>\` : ''}
"""
once(pdf_void, pdf_hospitality, 'PDF net-sales hospitality deduction row')

wa_void = """        (totals.voids !== 0 ? '(-) ملغيات مسجلة بالخطأ: ' + totals.voids.toLocaleString('en-US') + ' ريال\\n' : '') +
"""
wa_hospitality = wa_void + """        (totals.hospitality !== 0 ? '(-) ضيافة ضيوف الموظفين: ' + totals.hospitality.toLocaleString('en-US') + ' ريال\\n' : '') +
"""
once(wa_void, wa_hospitality, 'WhatsApp net-sales hospitality deduction row')

p.write_text(s, encoding='utf-8')
print('Hospitality now reduces net sales and expected drawer cash; final revenue avoids double deduction.')
