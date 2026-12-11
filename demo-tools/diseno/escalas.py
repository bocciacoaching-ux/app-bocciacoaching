"""Lleva fontSize y espaciados sueltos a las escalas de lib/core/theme/app_dimens.dart.

Uso, desde la raíz del repo:  python3 demo-tools/diseno/escalas.py [archivos...]
Sin archivos recorre lib/ (menos lib/demo y los PDF). Es idempotente.
Redondea al paso más cercano y, en empate, al de abajo: así ningún layout
crece y nada se desborda. Solo los textos de menos de 11 suben a 11 (mínimo
legible).
"""
import re, os, sys, collections

TYPE = [(11,'caption'),(12,'label'),(13,'bodySm'),(14,'body'),(16,'bodyLg'),(18,'titleSm'),
        (20,'title'),(24,'headline'),(28,'headlineLg'),(32,'display')]
SPACE = [2,4,6,8,12,16,20,24,32,40,48,64]

def near(v, steps, up=True):
    best=None
    for s in steps:
        d=abs(s-v)
        if best is None or d<best[0] or (d==best[0] and (s>best[1] if up else s<best[1])): best=(d,s)
    return best[1]

def type_tok(v):
    if v>32: return None                       # cifras gigantes: se dejan
    s=near(v,[t for t,_ in TYPE],up=False); return 'AppType.'+dict(TYPE)[s]

def space_tok(v):
    if v<1.5 or v>68: return None             # 0, 1 (líneas) y medidas de layout grandes
    return 'AppSpace.s%d'%near(v,SPACE,up=False)

NUM=r'(?<![\w.])(\d+(?:\.\d+)?)(?![\w.])'
st=collections.Counter()

def sub_nums(text, fn, kind):
    def r(m):
        v=float(m.group(1)); t=fn(v)
        if t is None: return m.group(0)
        st[kind]+=1; return t
    return re.sub(NUM, r, text)

def balanced(s, i):
    d=0; j=i
    while j<len(s):
        c=s[j]
        if c=='(': d+=1
        elif c==')':
            d-=1
            if d==0: return j
        j+=1
    return -1

def process(s):
    s=re.sub(r'fontSize:\s*'+NUM, lambda m: 'fontSize: '+(type_tok(float(m.group(1))) or m.group(1)) if type_tok(float(m.group(1))) and st.update(['type']) is None else m.group(0), s)
    out=[];i=0
    pat=re.compile(r'EdgeInsets(?:Directional)?\.(?:all|symmetric|only|fromLTRB|fromSTEB)\(|SizedBox\((?=\s*(?:height|width):\s*\d+(?:\.\d+)?\s*\))|\b(?:spacing|runSpacing|mainAxisSpacing|crossAxisSpacing):\s*(?=\d)')
    while True:
        m=pat.search(s,i)
        if not m: out.append(s[i:]); break
        out.append(s[i:m.end()])
        if m.group(0).endswith('('):
            e=balanced(s,m.end()-1)
            out.append(sub_nums(s[m.end():e],space_tok,'space')); i=e
        else:
            n=re.match(NUM,s[m.end():])
            out.append(sub_nums(n.group(0),space_tok,'space')); i=m.end()+n.end()
    return ''.join(out)

def add_import(s, path):
    if 'app_dimens.dart' in s or ('AppType.' not in s and 'AppSpace.' not in s): return s
    m=re.search(r"^import '([^']*)app_colors\.dart';\n", s, re.M)
    line=f"import '{m.group(1)}app_dimens.dart';\n" if m else "import 'package:boccia_coaching_app/core/theme/app_dimens.dart';\n"
    imps=list(re.finditer(r'^import [^\n]*;\n', s, re.M))
    if not imps: return line+s
    k=imps[-1].end(); return s[:k]+line+s[k:]

files=sys.argv[1:] or [os.path.join(r,f) for r,_,fs in os.walk('lib') for f in fs if f.endswith('.dart')]
for p in files:
    if '/demo/' in p or '/reports/' in p or p.endswith('app_dimens.dart'): continue
    s=open(p).read()
    if 'package:pdf' in s or 'package:excel' in s or 'excel' in os.path.basename(p): continue   # PDF/Excel usan otras unidades
    t=add_import(process(s),p)
    if t!=s: open(p,'w').write(t); st['files']+=1
print(dict(st))
