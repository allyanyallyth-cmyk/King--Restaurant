from pathlib import Path

p = Path('www/index.html')
s = p.read_text(encoding='utf-8')

def once(old, new, label):
    global s
    count = s.count(old)
    if count != 1:
        raise SystemExit(f'{label}: expected exactly one match, found {count}')
    s = s.replace(old, new, 1)

# Manual drawer count is already the actual net cash retained by the cashier.
# Returns, voids and hospitality are documentation-only additions to gross sales.
once(
    'const grossCents = cashCents + cardCents;',
    'const grossCents = cashCents + cardCents + cashReturnsCents + voidsCents + hospitalityCents;',
    'gross sales formula'
)
once(
    'const netSalesCents = grossCents - totalDeductionsCents - hospitalityCents;',
    'const netSalesCents = cashCents + cardCents;',
    'net sales formula'
)
once(
    'const expectedCashCents = cashCents - cashReturnsCents - voidsCents - hospitalityCents - expenseCents;',
    'const expectedCashCents = cashCents - expenseCents;',
    'expected drawer cash formula'
)
once(
    'const finalRevenueCents = netSalesCents - expenseCents;',
    'const finalRevenueCents = netSalesCents - expenseCents;',
    'final revenue formula'
)

# The previous patch displayed hospitality as a deduction. Keep it visible,
# but explicitly mark it as documentation-only and show a positive amount.
pdf_old = """              ${totals.hospitality !== 0 ? `<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#eef2ff; color:#3730a3;">(-) ضيافة ضيوف الموظفين</th><td style="border:1px solid #cbd5e1; padding:8px; color:#3730a3;">-${totals.hospitality.toLocaleString('en-US')} ريال</td></tr>` : ''}
"""
pdf_new = """              ${totals.hospitality !== 0 ? `<tr><th style="border:1px solid #cbd5e1; padding:8px; background:#eef2ff; color:#3730a3;">ضيافة ضيوف الموظفين (للتوثيق فقط - لا تخصم من الكاش المعدود)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#3730a3;">${totals.hospitality.toLocaleString('en-US')} ريال</td></tr>` : ''}
"""
once(pdf_old, pdf_new, 'PDF hospitality documentation row')

wa_old = """        (totals.hospitality !== 0 ? '(-) ضيافة ضيوف الموظفين: ' + totals.hospitality.toLocaleString('en-US') + ' ريال\\n' : '') +
"""
wa_new = """        (totals.hospitality !== 0 ? '• ضيافة ضيوف الموظفين (للتوثيق فقط - لا تخصم من الكاش المعدود): ' + totals.hospitality.toLocaleString('en-US') + ' ريال\\n' : '') +
"""
once(wa_old, wa_new, 'WhatsApp hospitality documentation row')

# Label the two cash/card inputs as the actual counted/settled values where
# those labels are present, without changing layout or stored fields.
s = s.replace('صافي المبيعات بعد المرتجع', 'صافي المبيعات الفعلي (الكاش المعدود + الشبكة)', 1)
s = s.replace('صافي الكاش المتوقع في الدرج', 'الكاش المتوقع في الدرج بعد المصروفات', 1)


# Rewrite report breakdown rows so invoice records are documentation only.
replacements = [
    ('(-) المرتجعات النقدية</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">-${totals.cashReturns.toLocaleString(\'en-US\')} ريال',
     'المرتجعات النقدية (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px;">${totals.cashReturns.toLocaleString(\'en-US\')} ريال'),
    ('(-) ملغيات مسجلة بالخطأ</th><td style="border:1px solid #cbd5e1; padding:8px; color:#92400e;">-${totals.voids.toLocaleString(\'en-US\')} ريال',
     'ملغيات مسجلة بالخطأ (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px;">${totals.voids.toLocaleString(\'en-US\')} ريال'),
    ('(-) ضيافة الموظفين</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">-${totals.hospitality.toLocaleString(\'en-US\')} ريال',
     'ضيافة الموظفين (للتوثيق فقط)</th><td style="border:1px solid #cbd5e1; padding:8px;">${totals.hospitality.toLocaleString(\'en-US\')} ريال'),
]
for old, new in replacements:
    s = s.replace(old, new)

# WhatsApp report: remove any presentation that suggests invoices are drawer deductions.
s = s.replace('(-) المرتجعات النقدية:', 'المرتجعات النقدية (للتوثيق فقط):')
s = s.replace('(-) ملغيات مسجلة بالخطأ:', 'الملغيات المسجلة بالخطأ (للتوثيق فقط):')
s = s.replace('(-) ضيافة الموظفين:', 'الضيافة (للتوثيق فقط):')
s = s.replace('ضيافة ضيوف الموظفين (للتوثيق فقط - لا تخصم من الكاش المعدود)', 'ضيافة ضيوف الموظفين (للتوثيق فقط - لا تخصم من الكاش المعدود)')

p.write_text(s, encoding='utf-8')
print('Manual-count accounting formulas applied: gross includes documented invoices; net sales equals counted cash plus card; drawer cash subtracts expenses only; hospitality remains documentation-only.')
