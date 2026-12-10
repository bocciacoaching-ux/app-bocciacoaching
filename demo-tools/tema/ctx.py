import re,os,sys,collections
BG={'BoxDecoration','ShapeDecoration','Container','AnimatedContainer','Card','Material','ColoredBox','Ink','Scaffold'}
def encl(t,pos):
  d=0;i=pos
  while i>0:
    i-=1;c=t[i]
    if c in ')]}':d+=1
    elif c in '([{':
      if d==0:
        if c!='(':return None
        m=re.search(r'([A-Za-z_][A-Za-z0-9_]*)\s*$',t[:i]);return m.group(1) if m else None
      d-=1
  return None
def kind(t,m):
  prop=re.search(r'(\w+)\s*:\s*(?:const\s+)?$',t[:m.start()])
  p=prop.group(1) if prop else None
  e=encl(t,m.start())
  if p in('backgroundColor','fillColor','scaffoldBackgroundColor') : return 'bg',p,e
  if p=='color' and e in BG: return 'bg',p,e
  return 'fg',p,e
if __name__=='__main__':
  name=sys.argv[1];c=collections.Counter()
  for root,_,fs in os.walk('lib'):
    if 'lib/demo' in root:continue
    for f in fs:
      if f.endswith('.dart'):
        t=open(os.path.join(root,f)).read()
        for m in re.finditer(r'AppColors\.'+name+r'\b(?![.\w])',t): c[kind(t,m)[0]]+=1
  print(name,c)
