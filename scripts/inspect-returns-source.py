from pathlib import Path
s=Path('www/index.html').read_text(encoding='utf-8')
terms=['specialInvoices','saveSpecialInvoice','type === \'return\'','value="return"','eod-return-total','مرتجعات','مرتجع']
for term in terms:
 print('\\n===== SEARCH:',term,'=====')
 pos=0; count=0
 while True:
  pos=s.find(term,pos)
  if pos<0 or count>=8: break
  print('--- offset',pos,'---')
  print(s[max(0,pos-450):min(len(s),pos+950)].replace('\\n',' '))
  pos+=len(term); count+=1
