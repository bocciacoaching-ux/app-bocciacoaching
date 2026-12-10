import re,os,sys,collections,json
sys.path.insert(0,sys.argv[1]); from ctx import encl
# rol por contexto: texto, icono, fondo, borde, otro
def role(t,m):
    prop=re.search(r'(\w+)\s*:\s*(?:const\s+)?$',t[:m.start()])
    p=prop.group(1) if prop else None
    e=encl(t,m.start())
    if p in('backgroundColor','fillColor','scaffoldBackgroundColor'): return 'fondo'
    if p=='color' and e in {'BoxDecoration','ShapeDecoration','Container','AnimatedContainer','Card','Material','ColoredBox','Ink','Scaffold','CircleAvatar'}: return 'fondo'
    if e in ('TextStyle','DefaultTextStyle') or p in ('foregroundColor',): return 'texto'
    if e in ('Icon',) or p=='iconColor': return 'icono'
    if e in ('BorderSide','Border') or (e and 'Border' in e) or p in ('borderColor',): return 'borde'
    if e=='Divider' or e=='VerticalDivider': return 'divisor'
    if e=='BoxShadow': return 'sombra'
    return 'otro'
res=collections.defaultdict(collections.Counter)
for root,_,fs in os.walk('lib'):
    if 'lib/demo' in root or 'core/theme' in root: continue
    for f in fs:
        if not f.endswith('.dart'): continue
        t=open(os.path.join(root,f)).read()
        for m in re.finditer(r'AppColors\.(\w+)',t):
            res[m.group(1)][role(t,m)]+=1
json.dump({k:dict(v) for k,v in res.items()},open(sys.argv[1]+'/review/roles.json','w'))
for k in ['neutral1','neutral2','neutral3','neutral4','neutral5','neutral6','neutral7','neutral8','neutral9','black','white','primary','primaryFill','secondary','border','borderStrong','textDisabled','inputBorder','headerGradientTop']:
    print(k,dict(res.get(k,{})))
