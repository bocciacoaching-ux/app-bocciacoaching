import re,os,collections
st=collections.Counter()
rx=re.compile(r'(ElevatedButton|FilledButton|OutlinedButton|TextButton)\.styleFrom\(|ButtonStyle\(')
for root,_,fs in os.walk('lib'):
    if 'core/theme' in root: continue
    for f in fs:
        if not f.endswith('.dart'): continue
        p=os.path.join(root,f); t=open(p).read(); o=t
        out=[];pos=0
        for m in rx.finditer(t):
            if m.start()<pos: continue
            i=m.end(); d=1
            while d:
                c=t[i]; d+= c=='('; d-= c==')'; i+=1
            blk=t[m.start():i]
            nb=re.sub(r'BorderRadius\.circular\((\d+(?:\.\d+)?)\)',lambda x:(st.__setitem__('r'+x.group(1),st['r'+x.group(1)]+1) or 'BorderRadius.circular(12)'),blk)
            nb2=re.sub(r'(const )?StadiumBorder\(\)', 'RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)))', nb)
            if nb2!=nb: st['stadium']+=nb.count('StadiumBorder()')
            out.append(t[pos:m.start()]+nb2); pos=i
        out.append(t[pos:]); t=''.join(out)
        if t!=o: open(p,'w').write(t); st['files']+=1
print(st)
