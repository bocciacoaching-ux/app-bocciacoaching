import re,sys,collections
errs=[l.rstrip('\n').split('|') for l in open(sys.argv[1])]
by=collections.defaultdict(set)
SKIP={'NON_CONSTANT_DEFAULT_VALUE'}
for e in errs:
  if e[2] in SKIP:continue
  by[e[3]].add((int(e[4]),int(e[5])))
st=collections.Counter()
for f,locs in by.items():
  t=open(f).read();starts=[0]
  for l in t.split('\n'): starts.append(starts[-1]+len(l)+1)
  targets=set()
  for ln,col in locs:
    off=starts[ln-1]+col-1
    if re.match(r'\s*(enum)\b',t[t.rfind('\n',0,off)+1:off]):continue
    # const más cercano antes del error
    ms=list(re.finditer(r'\bconst\b',t[max(0,off-4000):off]))
    if not ms: continue
    s=max(0,off-4000)+ms[-1].start()
    # no tocar constructores 'const Foo(this...)' de declaraciones de clase/enum
    line=t[t.rfind('\n',0,s)+1:t.find('\n',s)]
    if re.match(r'\s*const\s+\w+\(\s*(this|\{|\)|super)',line): continue
    targets.add(s)
  for s in sorted(targets,reverse=True):
    after=t[s:s+300]
    if re.match(r'const\s+(<[^>]*>\s*)?[\[{]',after):
      t=t[:s]+re.sub(r'^const\s+','',after,count=1)+t[s+300:];st['lit']+=1
    elif re.match(r'const\s+(\w+\??\s+)?\w+\s*=',after) or re.search(r'static\s+$',t[max(0,s-10):s]):
      t=t[:s]+'final'+t[s+5:];st['decl']+=1
    else:
      t=t[:s]+re.sub(r'^const\s+','',after,count=1)+t[s+300:];st['expr']+=1
  open(f,'w').write(t)
print(st)
