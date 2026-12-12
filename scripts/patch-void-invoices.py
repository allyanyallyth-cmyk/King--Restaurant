from pathlib import Path
p=Path('www/index.html'); s=p.read_text(encoding='utf-8')
def once(a,b,n):
 global s
 if s.count(a)!=1: raise SystemExit(n+': expected one match, found '+str(s.count(a)))
 s=s.replace(a,b,1)
a="""      const returnCents = invoices.filter(x => x && x.type === 'return')
        .reduce((sum, x) => sum + minor(x.amount), 0);
      const hospitalityCents = invoices.filter(x => x && x.type === 'guest')
        .reduce((sum, x) => sum + minor(x.amount), 0);
      const grossCents = cashCents + cardCents;
      const netSalesCents = grossCents - returnCents;
      const expectedCashCents = cashCents - returnCents - expenseCents;
      const finalRevenueCents = netSalesCents - expenseCents - hospitalityCents;
      const money = cents => cents / 100;
      return {
        cashSales: money(cashCents), cardSales: money(cardCents),
        grossSales: money(grossCents), returns: money(returnCents),
        netSales: money(netSalesCents), expenses: money(expenseCents),
        hospitality: money(hospitalityCents), expectedCash: money(expectedCashCents),
        finalRevenue: money(finalRevenueCents), finalProfit: money(finalRevenueCents)
      };"""
b="""      const cashReturnsCents = invoices.filter(x => x && x.type === 'return').reduce((sum, x) => sum + minor(x.amount), 0);
      const voidsCents = invoices.filter(x => x && x.type === 'void').reduce((sum, x) => sum + minor(x.amount), 0);
      const totalDeductionsCents = cashReturnsCents + voidsCents;
      const hospitalityCents = invoices.filter(x => x && x.type === 'guest').reduce((sum, x) => sum + minor(x.amount), 0);
      const grossCents = cashCents + cardCents;
      const netSalesCents = grossCents - totalDeductionsCents;
      const expectedCashCents = cashCents - cashReturnsCents - voidsCents - expenseCents;
      const finalRevenueCents = netSalesCents - expenseCents - hospitalityCents;
      const money = cents => cents / 100;
      return {
        cashSales: money(cashCents), cardSales: money(cardCents),
        grossSales: money(grossCents), returns: money(cashReturnsCents),
        cashReturns: money(cashReturnsCents), voids: money(voidsCents), totalReturns: money(totalDeductionsCents),
        netSales: money(netSalesCents), expenses: money(expenseCents),
        hospitality: money(hospitalityCents), expectedCash: money(expectedCashCents),
        finalRevenue: money(finalRevenueCents), finalProfit: money(finalRevenueCents)
      };"""
once(a,b,'accounting helper')
once("""              <button type="button" id="inv-type-return" onclick="setInvoiceType('return')" class="px-4 py-2 text-xs sm:text-sm font-bold bg-rose-600 text-white transition">فاتورة مرتجع</button>
              <button type="button" id="inv-type-guest" onclick="setInvoiceType('guest')" class="px-4 py-2 text-xs sm:text-sm font-bold bg-white text-slate-600 hover:bg-slate-50 transition">ضيافة (ضيف موظف)</button>""",
"""              <button type="button" id="inv-type-return" onclick="setInvoiceType('return')" class="px-3 py-2 text-xs sm:text-sm font-bold bg-rose-600 text-white transition">مرتجعات نقدية</button>
              <button type="button" id="inv-type-void" onclick="setInvoiceType('void')" class="px-3 py-2 text-xs sm:text-sm font-bold bg-white text-slate-600 hover:bg-slate-50 transition">ملغيات مسجلة بالخطأ</button>
              <button type="button" id="inv-type-guest" onclick="setInvoiceType('guest')" class="px-3 py-2 text-xs sm:text-sm font-bold bg-white text-slate-600 hover:bg-slate-50 transition">ضيافة (ضيف موظف)</button>""",'invoice type buttons')
once("""          <div class="bg-indigo-50 border border-indigo-200 rounded-2xl p-4">
            <span class="block text-xs font-bold text-indigo-700">ضيافة ضيوف الموظفين</span>""",
"""          <div class="bg-amber-50 border border-amber-200 rounded-2xl p-4">
            <span class="block text-xs font-bold text-amber-800">ملغيات مسجلة بالخطأ</span>
            <div class="flex items-baseline gap-2 mt-1"><span id="inv-void-total" class="text-2xl font-extrabold text-amber-900">0</span><span class="text-xs font-bold text-amber-800">ريال</span></div>
            <span id="inv-void-count" class="text-xs text-amber-700">0 فاتورة</span>
          </div>
          <div class="bg-indigo-50 border border-indigo-200 rounded-2xl p-4">
            <span class="block text-xs font-bold text-indigo-700">ضيافة ضيوف الموظفين</span>""",'void summary card')
start=s.index('    function setInvoiceType(type) {'); end=s.index('    function handleInvoicePhotoChange(e) {',start)
s=s[:start]+"""    function setInvoiceType(type) {
      currentInvoiceType = type;
      const buttons = { return: document.getElementById('inv-type-return'), void: document.getElementById('inv-type-void'), guest: document.getElementById('inv-type-guest') };
      const styles = { return: 'px-3 py-2 text-xs sm:text-sm font-bold bg-rose-600 text-white transition', void: 'px-3 py-2 text-xs sm:text-sm font-bold bg-amber-500 text-white transition', guest: 'px-3 py-2 text-xs sm:text-sm font-bold bg-indigo-600 text-white transition' };
      Object.keys(buttons).forEach(key => { if (buttons[key]) buttons[key].className = key === type ? styles[key] : 'px-3 py-2 text-xs sm:text-sm font-bold bg-white text-slate-600 hover:bg-slate-50 transition'; });
      const label = document.getElementById('spec-inv-person-label'), input = document.getElementById('spec-inv-person');
      if (type === 'guest') { label.textContent = 'اسم الموظف المستضيف والضيف'; input.placeholder = 'مثال: ضيف الموظف طارق الشمري'; }
      else if (type === 'void') { label.textContent = 'اسم الزبون / الطاولة أو الكاشير'; input.placeholder = 'مثال: طاولة 5 - فاتورة طبعت قبل الدفع'; }
      else { label.textContent = 'اسم الزبون / الطاولة'; input.placeholder = 'مثال: طاولة 5 - خالد'; }
    }

""" + s[end:]
once("""      const list = state.specialInvoices || [];
      const returns = list.filter(x => x.type === 'return');
      const guests = list.filter(x => x.type === 'guest');
      const retTotal = returns.reduce((a, b) => a + (Number(b.amount) || 0), 0);
      const guestTotal = guests.reduce((a, b) => a + (Number(b.amount) || 0), 0);

      document.getElementById('inv-return-total').textContent = retTotal.toLocaleString('en-US');
      document.getElementById('inv-return-count').textContent = `${returns.length} فاتورة`;
      document.getElementById('inv-guest-total').textContent = guestTotal.toLocaleString('en-US');""",
"""      const list = state.specialInvoices || [];
      const returns = list.filter(x => x.type === 'return'), voids = list.filter(x => x.type === 'void'), guests = list.filter(x => x.type === 'guest');
      const retTotal = returns.reduce((a, b) => a + (Number(b.amount) || 0), 0);
      const voidTotal = voids.reduce((a, b) => a + (Number(b.amount) || 0), 0);
      const guestTotal = guests.reduce((a, b) => a + (Number(b.amount) || 0), 0);
      document.getElementById('inv-return-total').textContent = retTotal.toLocaleString('en-US');
      document.getElementById('inv-return-count').textContent = `${returns.length} فاتورة`;
      document.getElementById('inv-void-total').textContent = voidTotal.toLocaleString('en-US');
      document.getElementById('inv-void-count').textContent = `${voids.length} فاتورة`;
      document.getElementById('inv-guest-total').textContent = guestTotal.toLocaleString('en-US');""",'render invoice totals')
once("        const isRet = inv.type === 'return';","        const isRet = inv.type === 'return';\n        const isVoid = inv.type === 'void';",'invoice void flag')
once("${isRet ? 'bg-rose-100 text-rose-800' : 'bg-indigo-100 text-indigo-800'}","${isRet ? 'bg-rose-100 text-rose-800' : isVoid ? 'bg-amber-100 text-amber-800' : 'bg-indigo-100 text-indigo-800'}",'invoice badge style')
once("${isRet ? 'فاتورة مرتجع' : 'ضيافة (ضيف موظف)'}","${isRet ? 'مرتجع نقدي' : isVoid ? 'ملغي مسجل بالخطأ' : 'ضيافة (ضيف موظف)'}",'invoice badge label')
once("${isRet ? 'text-rose-700' : 'text-indigo-700'}","${isRet ? 'text-rose-700' : isVoid ? 'text-amber-800' : 'text-indigo-700'}",'invoice amount color')
once('<span class="text-xs font-bold text-slate-600">إجمالي المرتجعات:</span>','<span class="text-xs font-bold text-slate-600">إجمالي المرتجعات والملغيات:</span>','EOD total label')
once("document.getElementById('eod-return-total').textContent = totals.returns.toLocaleString('en-US') + ' ريال';","document.getElementById('eod-return-total').textContent = totals.totalReturns.toLocaleString('en-US') + ' ريال';",'EOD total')
old_pdf_type = "${inv.type === 'return' ? 'مرتجع' : 'ضيافة موظف'}"
new_pdf_type = "${inv.type === 'return' ? 'مرتجع نقدي' : inv.type === 'void' ? 'ملغي مسجل بالخطأ' : 'ضيافة موظف'}"
if s.count(old_pdf_type) < 1: raise SystemExit('PDF invoice type label not found')
s = s.replace(old_pdf_type, new_pdf_type)
once(".filter(inv => inv && inv.type === 'return' && (inv.photo || inv.image || inv.attachment || inv.imageData || inv.receiptImage))",".filter(inv => inv && (inv.type === 'return' || inv.type === 'void') && (inv.photo || inv.image || inv.attachment || inv.imageData || inv.receiptImage))",'PDF invoice images')
once("فاتورة مرتجع ${escapeHtml(inv.invoiceNum || inv.number || '—')}","${inv.type === 'void' ? 'فاتورة ملغاة بالخطأ' : 'فاتورة مرتجع نقدي'} ${escapeHtml(inv.invoiceNum || inv.number || '—')}",'PDF photo caption')
p.write_text(s,encoding='utf-8')
print('Separate cash returns and erroneous pre-payment void invoices patched successfully.')
