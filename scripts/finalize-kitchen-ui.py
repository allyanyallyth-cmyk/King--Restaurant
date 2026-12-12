from pathlib import Path
p=Path('www/index.html')
s=p.read_text(encoding='utf-8')
replacements = {
    'hover:bg-amber-400': '',
    'bg-sky-700': 'bg-teal-700',
    'hover:bg-sky-600': 'hover:bg-teal-800',
    'bg-slate-950/80': 'bg-slate-900/60',
    'z-[70]': 'z-50',
    'font-black': 'font-extrabold',
    'inline-block mt-1': 'inline-flex mt-1',
    'md:grid-cols-2': 'sm:grid-cols-2',
    'my-4': 'mt-3 mb-3',
    'text-3xl': 'text-2xl',
    'text-slate-950': 'text-slate-900',
    'sm:grid-cols-[1fr_auto]': 'sm:grid-cols-2',
}
for old,new in replacements.items():
    s=s.replace(old,new)
old="""      parsed.pathname = parsed.pathname.replace(/\\/+$/, '').replace(/\\.json$/i, '') + '/branches/' + encodeURIComponent(kitchenSyncConfig.branch) + '/kitchenMeals';
      return parsed.toString().replace(/\\/$/, '');"""
new="""      parsed.pathname = parsed.pathname.replace(/\\/+$/, '').replace(/\\.json$/i, '') + '/branches/' + encodeURIComponent(kitchenSyncConfig.branch) + '/kitchenMeals.json';
      return parsed.toString();"""
if s.count(old)!=1: raise SystemExit('Firebase URL path builder anchor mismatch')
s=s.replace(old,new,1)
s=s.replace("firebaseKitchenPath() + '.json'","firebaseKitchenPath()")
p.write_text(s,encoding='utf-8')
print('Kitchen styles and Firebase authenticated URL handling finalized.')
