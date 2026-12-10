import re,os,json,sys,collections
sys.path.insert(0,os.path.dirname(__file__))
from ctx import kind
S=os.path.dirname(__file__)
assign=json.load(open(S+'/tokens/assign.json'))
TOK={'brandDeep':'headerGradientTop','brandGradientEnd':'headerGradientBottom'}
rawmap=collections.defaultdict(dict)
for o in assign:
  if o['group']=='Ilustración':continue
  rawmap['lib/'+o['file']][o['hex']]=TOK.get(o['token'],o['token'])
stats=collections.Counter()
OSC=set(open(sys.argv[1]).read().split())
def relimport(path):
  d=os.path.dirname(path);return os.path.relpath('lib/core/theme/app_colors.dart',d)
for root,_,fs in os.walk('lib'):
  if 'lib/demo' in root or root.startswith('lib/core/theme'):continue
  for f in fs:
    if not f.endswith('.dart'):continue
    p=os.path.join(root,f)
    if p not in OSC: continue
    t=open(p).read();o=t
    # 1/2: contextos de fondo
    def rep(name,new):
      global t
      out=[];last=0
      for m in re.finditer(r'(?<![\w.])(AppColors|Colors)\.'+name+r'\b(?![.\w])',t):
        if m.group(1)=='Colors' and name!='white':continue
        k=kind(t,m)
        if k[0]=='bg':
          out.append(t[last:m.start()]+'AppColors.'+new);last=m.end();stats[name+'->'+new]+=1
      out.append(t[last:]);t=''.join(out)
    rep('white','surface')
    for n in('primary','error','success','warning'):rep(n,n+'Fill')
    t2=re.sub(r'AppColors\.black\.(withValues|withOpacity|withAlpha)',r'AppColors.shadow.\1',t);stats['black.shadow']+=t2!=t;t=t2
    # 4: colores sueltos
    for hx,tok in rawmap.get(p,{}).items():
      base=hx[1:7];al=hx[8:10] if '/' in hx else 'FF'
      pat=re.compile(r'(?:const\s+)?Color\(0x'+al+base+r'\)',re.I)
      new='AppColors.'+tok+('' if al.upper()=='FF' else f'.withAlpha(0x{al.upper()})')
      t,n=pat.subn(new,t);stats['raw']+=n
    if t!=o:
      if 'app_colors.dart' not in t:
        imp=f"import '{relimport(p)}';\n"
        m=list(re.finditer(r'^import .*;\n',t,re.M))
        t=t[:m[-1].end()]+imp+t[m[-1].end():] if m else imp+t
        stats['imports']+=1
      open(p,'w').write(t);stats['files']+=1
print(stats)
