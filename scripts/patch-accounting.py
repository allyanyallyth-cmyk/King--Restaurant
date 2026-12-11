from pathlib import Path
p = Path('www/index.html')
s = p.read_text(encoding='utf-8')

def replace_once(old, new, label):
    global s
    n = s.count(old)
    if n != 1:
        raise SystemExit(f'{label}: expected exactly one match, found {n}')
    s = s.replace(old, new, 1)

replace_once('''            <div class="bg-slate-50 rounded-2xl p-3 border border-slate-200 flex flex-col justify-center">
              <span class="text-xs font-bold text-slate-500">صافي الربح (تلقائي)</span>
              <div class="flex items-baseline gap-1.5 mt-1">
                <span id="eod-net-profit" class="text-xl font-extrabold text-teal-700">0</span>
                <span class="text-xs font-bold text-slate-600">ريال</span>
              </div>
            </div>
          </div>''', '''            <div class="bg-slate-50 rounded-2xl p-3 border border-slate-200 flex flex-col justify-center">
              <span class="text-xs font-bold text-slate-500">صافي الربح النهائي (تلقائي)</span>
              <div class="flex items-baseline gap-1.5 mt-1">
                <span id="eod-net-profit" class="text-xl font-extrabold text-teal-700">0</span>
                <span class="text-xs font-bold text-slate-600">ريال</span>
              </div>
            </div>
            <div class="bg-emerald-50 rounded-2xl p-3 border border-emerald-200 flex flex-col justify-center">
              <span class="text-xs font-bold text-emerald-800">صافي المبيعات بعد المرتجع</span>
              <div class="flex items-baseline gap-1.5 mt-1">
                <span id="eod-net-sales" class="text-xl font-extrabold text-emerald-800">0</span>
                <span class="text-xs font-bold text-emerald-700">ريال</span>
              </div>
            </div>
            <div class="bg-amber-50 rounded-2xl p-3 border border-amber-200 flex flex-col justify-center">
              <span class="text-xs font-bold text-amber-800">صافي الكاش المتوقع في الدرج</span>
              <div class="flex items-baseline gap-1.5 mt-1">
                <span id="eod-net-cash" class="text-xl font-extrabold text-amber-800">0</span>
                <span class="text-xs font-bold text-amber-700">ريال</span>
              </div>
            </div>
          </div>''', 'insert computed metrics')

replace_once("supervisorName: 'أحمد محمد'", "supervisorName: 'صلاح العلياني'", 'default supervisor name')
replace_once("""          const merged = { ...DEFAULT_STATE, ...parsed };
          if (parsed.cashSales === undefined""", """          const merged = { ...DEFAULT_STATE, ...parsed };
          // Migrate the old built-in default only; retain any name explicitly entered by the user.
          if (!parsed.supervisorName || parsed.supervisorName === 'أحمد محمد') {
            merged.supervisorName = 'صلاح العلياني';
          }
          if (parsed.cashSales === undefined""", 'migrate old default supervisor name')

replace_once('<span class="text-xs font-bold text-emerald-800">إجمالي المبيعات (تلقائي)</span>', '<span class="text-xs font-bold text-emerald-800">إجمالي المبيعات قبل المرتجع (تلقائي)</span>', 'gross sales label')

helper = '''
    // Central accounting rules used consistently by the EOD screen, official PDF and WhatsApp.
    function getAccountingTotals() {
      const cashSales = Number(state.cashSales) || 0;
      const cardSales = Number(state.cardSales) || 0;
      const grossSales = cashSales + cardSales;
      const expenses = Number(state.expenses) || 0;
      const invoices = Array.isArray(state.specialInvoices) ? state.specialInvoices : [];
      const returns = invoices.filter(x => x && x.type === 'return')
        .reduce((sum, x) => sum + (Number(x.amount) || 0), 0);
      const hospitality = invoices.filter(x => x && x.type === 'guest')
        .reduce((sum, x) => sum + (Number(x.amount) || 0), 0);
      const netSales = grossSales - returns;
      const expectedCash = cashSales - returns - expenses;
      const finalProfit = netSales - expenses - hospitality;
      return { cashSales, cardSales, grossSales, returns, netSales, expenses, hospitality, expectedCash, finalProfit };
    }

'''
replace_once('    function renderEod() {', helper + '    function renderEod() {', 'insert accounting helper')

replace_once('''      document.getElementById('eod-sales-total').textContent = Number(state.sales || 0).toLocaleString('en-US');
      document.getElementById('eod-expenses').value = state.expenses || 0;

      const net = (Number(state.sales) || 0) - (Number(state.expenses) || 0);
      const netEl = document.getElementById('eod-net-profit');
      netEl.textContent = net.toLocaleString('en-US');
      netEl.className = `text-2xl font-extrabold ${net >= 0 ? 'text-teal-700' : 'text-red-600'}`;''', '''      const totals = getAccountingTotals();
      document.getElementById('eod-sales-total').textContent = totals.grossSales.toLocaleString('en-US');
      document.getElementById('eod-expenses').value = totals.expenses;

      const netEl = document.getElementById('eod-net-profit');
      netEl.textContent = totals.finalProfit.toLocaleString('en-US');
      netEl.className = `text-2xl font-extrabold ${totals.finalProfit >= 0 ? 'text-teal-700' : 'text-red-600'}`;
      document.getElementById('eod-net-sales').textContent = totals.netSales.toLocaleString('en-US');
      document.getElementById('eod-net-cash').textContent = totals.expectedCash.toLocaleString('en-US');''', 'EOD totals')

replace_once('''      const retTotal = (state.specialInvoices || []).filter(x => x.type === 'return').reduce((acc, x) => acc + (Number(x.amount) || 0), 0);
      const guestTotal = (state.specialInvoices || []).filter(x => x.type === 'guest').reduce((acc, x) => acc + (Number(x.amount) || 0), 0);
      document.getElementById('eod-return-total').textContent = retTotal.toLocaleString('en-US') + ' ريال';
      document.getElementById('eod-guest-total').textContent = guestTotal.toLocaleString('en-US') + ' ريال';''', '''      document.getElementById('eod-return-total').textContent = totals.returns.toLocaleString('en-US') + ' ريال';
      document.getElementById('eod-guest-total').textContent = totals.hospitality.toLocaleString('en-US') + ' ريال';''', 'EOD invoice summaries')

replace_once("""        const net = (Number(state.sales) || 0) - (Number(state.expenses) || 0);
        const compText = document.getElementById('eod-complaints-summary').value || 'لا توجد شكاوى.';""", """        const totals = getAccountingTotals();
        const compText = document.getElementById('eod-complaints-summary').value || 'لا توجد شكاوى.';""", 'PDF accounting calculation')

old_rows = '''              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">مبيعات الكاش</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${Number(state.cashSales || 0).toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">مبيعات الشبكة</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${Number(state.cardSales || 0).toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">إجمالي المبيعات</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${Number(state.sales).toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">إجمالي المصاريف</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${Number(state.expenses).toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">صافي الربح</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:800; color:${net >= 0 ? '#0f766e' : '#b91c1c'};">${net.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">فواتير المرتجع</th><td style="border:1px solid #cbd5e1; padding:8px;">${(state.specialInvoices || []).filter(x => x.type === 'return').reduce((a, b) => a + (Number(b.amount) || 0), 0).toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">ضيافة ضيوف الموظفين</th><td style="border:1px solid #cbd5e1; padding:8px;">${(state.specialInvoices || []).filter(x => x.type === 'guest').reduce((a, b) => a + (Number(b.amount) || 0), 0).toLocaleString('en-US')} ريال</td></tr>'''
new_rows = '''              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">1. إجمالي المبيعات (قبل المرتجع)</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${totals.grossSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">2. (-) يخصم: فواتير المرتجع (نقداً من الدرج)</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">-${totals.returns.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">3. (=) صافي المبيعات</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:800;">${totals.netSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">4. تفاصيل التحصيل - الكاش الإجمالي</th><td style="border:1px solid #cbd5e1; padding:8px;">${totals.cashSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">صافي الكاش المتوقع في الدرج (بعد المرتجع والمصاريف)</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:bold;">${totals.expectedCash.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">الشبكة (دون خصم المرتجع)</th><td style="border:1px solid #cbd5e1; padding:8px;">${totals.cardSales.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">5. (-) يخصم: إجمالي المصاريف</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">-${totals.expenses.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">6. (-) يخصم: ضيافة ضيوف الموظفين</th><td style="border:1px solid #cbd5e1; padding:8px; color:#b91c1c;">-${totals.hospitality.toLocaleString('en-US')} ريال</td></tr>
              <tr><th style="border:1px solid #cbd5e1; padding:8px; background:#f1f5f9;">7. (=) صافي الربح النهائي</th><td style="border:1px solid #cbd5e1; padding:8px; font-weight:800; color:${totals.finalProfit >= 0 ? '#0f766e' : '#b91c1c'};">${totals.finalProfit.toLocaleString('en-US')} ريال</td></tr>'''
replace_once(old_rows, new_rows, 'PDF ordered accounting rows')

replace_once("""      const net = (Number(state.sales) || 0) - (Number(state.expenses) || 0);
      const low = state.inventory.filter(i => i.endQty < 5).map(i => `${i.name} (${i.endQty})`).join('، ') || 'لا توجد نواقص';
      return header +
        `\\n📊 *تقرير نهاية اليوم*\\n` +
        `• مبيعات الكاش: ${Number(state.cashSales || 0).toLocaleString('en-US')} ريال\\n` +
        `• مبيعات الشبكة: ${Number(state.cardSales || 0).toLocaleString('en-US')} ريال\\n` +
        `• إجمالي المبيعات: ${Number(state.sales).toLocaleString('en-US')} ريال\\n` +
        `• الطلبات: ${state.orders} طلب\\n` +
        `• المصاريف: ${Number(state.expenses).toLocaleString('en-US')} ريال\\n` +
        `• صافي الربح: ${net.toLocaleString('en-US')} ريال\\n` +
        `• الحضور: ${present} حاضر / ${absent} غائب\\n` +
        `• الشكاوى: ${state.complaints.length}\\n` +
        `• فواتير المرتجع: ${(state.specialInvoices || []).filter(x => x.type === 'return').reduce((a, b) => a + (Number(b.amount) || 0), 0).toLocaleString('en-US')} ريال\\n` +
        `• ضيافة الموظفين: ${(state.specialInvoices || []).filter(x => x.type === 'guest').reduce((a, b) => a + (Number(b.amount) || 0), 0).toLocaleString('en-US')} ريال\\n` +
        `• نواقص المخزون: ${low}\\n` +
        `• ملاحظات المشرف: ${state.eodNotes || 'لا توجد'}`;""", """      const totals = getAccountingTotals();
      const low = state.inventory.filter(i => i.endQty < 5).map(i => `${i.name} (${i.endQty})`).join('، ') || 'لا توجد نواقص';
      return header +
        `\\n📊 *تقرير نهاية اليوم*\\n` +
        `1) إجمالي المبيعات قبل المرتجع: ${totals.grossSales.toLocaleString('en-US')} ريال\\n` +
        `2) (-) فواتير المرتجع (كاش من الدرج): ${totals.returns.toLocaleString('en-US')} ريال\\n` +
        `3) (=) صافي المبيعات: ${totals.netSales.toLocaleString('en-US')} ريال\\n` +
        `4) تفاصيل التحصيل:\\n` +
        `   • الكاش الإجمالي: ${totals.cashSales.toLocaleString('en-US')} ريال\\n` +
        `   • صافي الكاش المتوقع في الدرج بعد المرتجع والمصاريف: ${totals.expectedCash.toLocaleString('en-US')} ريال\\n` +
        `   • الشبكة (دون خصم المرتجع): ${totals.cardSales.toLocaleString('en-US')} ريال\\n` +
        `5) (-) إجمالي المصاريف: ${totals.expenses.toLocaleString('en-US')} ريال\\n` +
        `6) (-) ضيافة ضيوف الموظفين: ${totals.hospitality.toLocaleString('en-US')} ريال\\n` +
        `7) (=) *صافي الربح النهائي: ${totals.finalProfit.toLocaleString('en-US')} ريال*\\n` +
        `• الطلبات: ${Number(state.orders) || 0} طلب\\n` +
        `• الحضور: ${present} حاضر / ${absent} غائب\\n` +
        `• الشكاوى: ${state.complaints.length}\\n` +
        `• نواقص المخزون: ${low}\\n` +
        `• ملاحظات المشرف: ${state.eodNotes || 'لا توجد'}`;""", 'WhatsApp ordered accounting summary')

p.write_text(s, encoding='utf-8')
print('Accounting patch applied successfully.')
