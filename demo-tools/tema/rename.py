import re,os,sys,collections
sys.path.insert(0,sys.argv[1])
src=open(sys.argv[1]+'/review/roles.py').read().split('res=collections')[0].replace('sys.path.insert(0,sys.argv[1]); ','')
exec(src)
SIMPLE={'black':'textStrong','neutral1':'textPrimary','neutral2':'textPrimary','neutral3':'textSecondary','neutral9':'background',
 'accent1':'onColorMuted','accent2':'chart5','accent3':'chart6','accent4':'chart4','accent5':'chart2','accent6':'chart3',
 'accent2x10':'chart5Bg','accent3x23':'chart6Bg','accent4x10':'chart4Bg','accent5x25':'chart2Bg','accent6x15':'chart3Bg',
 'actionPrimaryDefault':'primaryFill','actionPrimaryInverted':'onColor','actionSecondaryDefault':'secondary','actionSecondaryInverted':'onSecondary','inputBorder':'borderStrong'}
def byrole(name,r,line):
    border=r in('borde','divisor') or re.search(r'Border|FlLine|shadowColor|BorderSide|side:',line)
    if name=='neutral8': return 'border' if border else 'surfaceVariant'
    if name=='neutral7': return 'surfaceVariant' if r=='fondo' else 'border'
    if name=='neutral5': return 'textSecondary' if r=='texto' else ('borderStrong' if border else 'iconMuted')
    if name=='neutral6': return 'textDisabled' if r=='texto' else ('borderStrong' if border else 'iconMuted')
    if name=='neutral4': return 'textSecondary' if r=='texto' else ('borderStrong' if border else 'iconMuted')
st=collections.Counter()
for root,_,fs in os.walk('lib'):
    if 'core/theme' in root: continue
    for f in fs:
        if not f.endswith('.dart'): continue
        p=os.path.join(root,f); t=open(p).read(); o=t
        out=[];pos=0
        for m in re.finditer(r'AppColors\.(\w+)\b',t):
            n=m.group(1); new=None
            if n in SIMPLE: new=SIMPLE[n]
            elif n in ('neutral4','neutral5','neutral6','neutral7','neutral8'):
                ls=t.rfind('\n',0,m.start())+1; line=t[ls:t.find('\n',m.start())]
                new=byrole(n,role(t,m),line)
            elif n=='white':
                after=t[m.end():m.end()+30]
                mm=re.match(r'\.withValues\(alpha: 0\.(14|16|18|2)\)',after)
                if mm and role(t,m)=='fondo':
                    out.append(t[pos:m.start()]+'AppColors.onColorOverlay'); pos=m.end()+mm.end(); st['overlay']+=1; continue
            if new:
                out.append(t[pos:m.start()]+'AppColors.'+new); pos=m.end(); st[n+'→'+new]+=1
        out.append(t[pos:]); t=''.join(out)
        if t!=o: open(p,'w').write(t)
for k,v in sorted(st.items()): print(v,k)
