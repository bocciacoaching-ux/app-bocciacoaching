#!/usr/bin/env python3
"""Pasa los íconos de Material Icons (Icons.x) a Material Symbols Rounded
(Symbols.x_rounded). Uso: python3 demo-tools/diseno/simbolos.py [archivos...]
Sin archivos, recorre lib/. Los íconos que antes eran rellenos y marcan un
estado (check_circle, star, circle…) quedan con fill: 1 cuando van directo en
Icon(...); los que se pasan como dato se listan para revisarlos a mano.
Si algún nombre no existe en Symbols, lo avisa y no lo cambia."""
import json,re,os,sys
cfg=json.load(open('.dart_tool/package_config.json'))
uri=[p['rootUri'] for p in cfg['packages'] if p['name']=='material_symbols_icons'][0]
root=uri.replace('file://','') if uri.startswith('file://') else os.path.normpath(os.path.join('.dart_tool',uri))
sym=set(m[:-8] for m in re.findall(r'static const IconData ([a-z0-9_]+_rounded)\b',open(os.path.join(root,'lib/symbols.dart')).read()))
def parse(n):
    outlined=bool(re.search(r'_(outlined|outline)(_rounded)?$',n)) or n.endswith('_border') or n in('notifications_none','radio_button_off','check_box_outline_blank')
    b=re.sub(r'_(rounded|outlined|sharp)$','',n)
    filledorig = not outlined
    fillname = b in FILL
    b=RENAME.get(b,b)
    return b, filledorig and fillname
missing=set(); indirect=[]; files=0
targets=sys.argv[1:] or [os.path.join(r,f) for r,_,fs in os.walk('lib') for f in fs if f.endswith('.dart')]
for _ in [0]:
    for p in targets:
        if not os.path.exists(p): continue
        s=open(p).read()
        if not re.search(r'\bIcons\.[a-z]',s): continue
        # direct Icon( with filled icon -> add fill: 1
        def direct(m):
            b,fill=parse(m.group(2))
            if b not in sym: missing.add(m.group(2))
            return f"{m.group(1)}Symbols.{b}_rounded" + (", fill: 1" if fill and not m.group(3).startswith(',') and False else "") + m.group(3) if not fill else f"{m.group(1)}Symbols.{b}_rounded, fill: 1{m.group(3)}" if m.group(3)==')' else f"{m.group(1)}Symbols.{b}_rounded{m.group(3)} fill: 1,"
        s=re.sub(r'(\bIcon\(\s*)Icons\.([a-z0-9_]+)\b(\)|,)',direct,s)
        def other(m):
            b,fill=parse(m.group(1))
            if b not in sym:
                missing.add(m.group(1)); return m.group(0)
            if fill: indirect.append(f"{p}: {m.group(1)}")
            return f"Symbols.{b}_rounded"
        s=re.sub(r'\bIcons\.([a-z0-9_]+)\b',other,s)
        if "package:material_symbols_icons/symbols.dart" not in s:
            s=re.sub(r"(import 'package:flutter/material.dart';\n)", r"\1import 'package:material_symbols_icons/symbols.dart';\n", s,count=1)
            if "material_symbols_icons/symbols.dart" not in s:
                s="import 'package:material_symbols_icons/symbols.dart';\n"+s
        open(p,'w').write(s); files+=1
print('files',files); print('missing',missing); print('indirect-fill',len(indirect)); print('\n'.join(indirect))
